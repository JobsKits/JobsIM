//! Per-device, short-lived signed grants. The device database never contains controller tables.
use crate::{
    authority::{LEASE, Permit, Registry, validate_id, validate_key},
    device::{Keys, decode_key, encode},
    transport::Authorization,
};
use anyhow::{Context, Result, ensure};
use base64::{Engine, engine::general_purpose::URL_SAFE_NO_PAD as B64};
use ring::{
    rand::SystemRandom,
    signature::{self, Ed25519KeyPair, KeyPair},
};
use rusqlite::{Connection, OpenFlags, OptionalExtension, TransactionBehavior, params};
use serde::{Deserialize, Serialize};
use std::{
    cell::Cell,
    collections::{BTreeMap, BTreeSet},
    fs::{File, OpenOptions},
    io::{Read, Write},
    path::Path,
    time::{Duration, Instant},
};

// Single JWS profile. No caller-specified keys, algorithms, URL lookups or extensions.
const HEADER: &[u8] = br#"{"alg":"Ed25519","typ":"jobs-mesh-grants-v1+jws"}"#;
const MAX_GRANTS: usize = 512;
pub(crate) const MAX_JWS: usize = 512 * 1024;
const SCHEMA: &str = "
CREATE TABLE trust(
  singleton INTEGER PRIMARY KEY CHECK(singleton=1),
  signer TEXT NOT NULL, device TEXT NOT NULL, network INTEGER NOT NULL, wireguard TEXT NOT NULL,
  seq INTEGER NOT NULL DEFAULT 0, issued INTEGER NOT NULL DEFAULT 0, current_jws TEXT,
  observed INTEGER NOT NULL DEFAULT 0, continuity INTEGER NOT NULL DEFAULT 0
);";

pub(crate) fn create_private(path: &Path) -> Result<File> {
    let mut opts = OpenOptions::new();
    opts.create_new(true).read(true).write(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        opts.mode(0o600);
    }
    Ok(opts.open(path)?)
}

pub struct Issuer(Ed25519KeyPair);
impl Issuer {
    pub fn create(path: &Path) -> Result<Self> {
        let doc = Ed25519KeyPair::generate_pkcs8(&SystemRandom::new())
            .map_err(|_| anyhow::anyhow!("OS entropy unavailable"))?;
        let mut file = create_private(path)?;
        file.write_all(doc.as_ref())?;
        file.sync_all()?;
        Self::load(path)
    }

    pub fn load(path: &Path) -> Result<Self> {
        let file = File::open(path)?;
        let metadata = file.metadata()?;
        ensure!(
            metadata.is_file() && metadata.len() <= 1024,
            "invalid signing file"
        );
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            ensure!(
                metadata.permissions().mode() & 0o077 == 0,
                "signing key must be owner-only"
            );
        }
        let mut encoded = Vec::new();
        file.take(1024).read_to_end(&mut encoded)?;
        let key = Ed25519KeyPair::from_pkcs8(&encoded)
            .map_err(|_| anyhow::anyhow!("invalid signing key"))?;
        Ok(Self(key))
    }
    pub fn public(&self) -> String {
        encode(self.0.public_key().as_ref())
    }

    fn sign(&self, scope: &Scope) -> Result<String> {
        let signed = format!(
            "{}.{}",
            B64.encode(HEADER),
            B64.encode(serde_json::to_vec(scope)?)
        );
        let signature = self.0.sign(signed.as_bytes());
        let jws = format!("{signed}.{}", B64.encode(signature.as_ref()));
        ensure!(jws.len() <= MAX_JWS, "grant set too large");
        Ok(jws)
    }

    /// Always export a full replacement. A removed route or a revoked device yields no grants.
    pub fn export(&self, db: &mut Registry, id: &str, ttl: i64, at: i64) -> Result<String> {
        Ok(self
            .issue(db, id, ttl, at, None)?
            .context("missing snapshot")?
            .0)
    }

    // A repeated publisher only issues on a changed effective policy, a missing
    // or replaced envelope, or when half the configured lifetime has elapsed.
    pub(crate) fn issue(
        &self,
        db: &mut Registry,
        id: &str,
        ttl: i64,
        at: i64,
        previous: Option<i64>,
    ) -> Result<Option<(String, Summary)>> {
        validate_id(id)?;
        ensure!((1..=LEASE).contains(&ttl) && at > 0, "invalid lifetime");
        let expiry = at.checked_add(ttl).context("time overflow")?;
        let tx =
            db.0.transaction_with_behavior(TransactionBehavior::Immediate)?;
        let (network, wireguard): (u8, String) = tx
            .query_row("SELECT net,pubkey FROM devices WHERE id=?", [id], |r| {
                Ok((r.get(0)?, r.get(1)?))
            })
            .context("unknown target device")?;
        let mut permits = Vec::new();
        {
            let mut select = tx.prepare(
                "SELECT g.src,g.dst,g.port,g.revision FROM grants g
                 JOIN devices s ON s.id=g.src JOIN devices d ON d.id=g.dst
                 WHERE (g.src=?1 OR g.dst=?1) AND s.net=?2 AND d.net=?2
                 AND s.state='active' AND d.state='active' AND s.route=3 AND d.route=3
                 AND s.until_ts>?3 AND d.until_ts>?3 ORDER BY g.src,g.dst,g.port LIMIT ?4",
            )?;
            let mut rows = select.query(params![id, network, at, MAX_GRANTS as i64 + 1])?;
            while let Some(row) = rows.next()? {
                ensure!(
                    permits.len() < MAX_GRANTS,
                    "grant limit exceeded; refusing partial snapshot"
                );
                let src = Registry::node_at(&tx, &row.get::<_, String>(0)?, at, true)?;
                let dst = Registry::node_at(&tx, &row.get::<_, String>(1)?, at, true)?;
                permits.push(Permit {
                    src,
                    dst,
                    port: row.get(2)?,
                    revision: row.get(3)?,
                });
            }
        }
        // Hash the authority-side revisions too: a revoke/regrant between polls
        // must invalidate the old flow even if the final rules look identical.
        // Keep both fingerprints in the existing opaque controller field.
        // Only the full one changes when an operator extends a live lease.
        let fingerprint = |rules: &[Permit]| -> Result<_> {
            let encoded = serde_json::to_vec(&(network, &wireguard, rules))?;
            Ok(ring::digest::digest(&ring::digest::SHA256, &encoded))
        };
        let full = fingerprint(&permits)?;
        let mut identity = permits.clone();
        for p in &mut identity {
            p.src.until = 0;
            p.dst.until = 0;
        }
        let policy = fingerprint(&identity)?;
        let digest = [full.as_ref(), policy.as_ref()].concat();
        let last = tx
            .query_row(
                "SELECT v.signer,v.seq,v.issued,d.epoch,d.expires,d.observed,d.digest
             FROM snapshot_versions v JOIN snapshot_delivery d ON v.device=d.device
             WHERE v.device=?",
                [id],
                |r| {
                    Ok((
                        r.get::<_, String>(0)?,
                        r.get::<_, i64>(1)?,
                        r.get::<_, i64>(2)?,
                        r.get::<_, i64>(3)?,
                        r.get::<_, i64>(4)?,
                        r.get::<_, i64>(5)?,
                        r.get::<_, Vec<u8>>(6)?,
                    ))
                },
            )
            .optional()?;
        let mut continued = None;
        if let Some((signer, prior, issued, epoch, until, seen, prior_hash)) = last {
            ensure!(
                signer == self.public() && seen <= at && issued <= at,
                "signer changed or controller clock regressed"
            );
            // Legacy rows contain only the full fingerprint. An ambiguous
            // renewal across the upgrade must establish a new epoch.
            let identical = prior_hash == digest || prior_hash == full.as_ref();
            let same_policy = prior_hash.get(full.as_ref().len()..) == Some(policy.as_ref());
            if (identical || same_policy) && at < until {
                continued = Some(epoch);
                if identical
                    && previous == Some(prior)
                    && until - issued == ttl
                    && until - at > ttl / 2
                {
                    if seen < at {
                        tx.execute(
                            "UPDATE snapshot_delivery SET observed=? WHERE device=?",
                            params![at, id],
                        )?;
                    }
                    tx.commit()?;
                    return Ok(None);
                }
            }
        }
        let seq: i64 = tx
            .query_row(
                "INSERT INTO snapshot_versions(device,signer,seq,issued) VALUES(?1,?2,1,?3)
             ON CONFLICT(device) DO UPDATE SET seq=seq+1,issued=excluded.issued
             WHERE signer=excluded.signer AND issued<=excluded.issued RETURNING seq",
                params![id, self.public(), at],
                |r| r.get(0),
            )
            .context("signer changed or controller time regressed")?;
        let epoch = continued.unwrap_or(seq);
        for p in &mut permits {
            p.revision = epoch;
        }
        tx.execute(
            "INSERT INTO snapshot_delivery(device,digest,epoch,expires,observed) VALUES(?,?,?,?,?)
             ON CONFLICT(device) DO UPDATE SET digest=excluded.digest,epoch=excluded.epoch,
             expires=excluded.expires,observed=excluded.observed",
            params![id, digest, epoch, expiry, at],
        )?;
        let scope = Scope {
            version: 1,
            device: id.to_owned(),
            network,
            wireguard,
            seq,
            issued: at,
            expires: expiry,
            udp: permits,
        };
        let jws = self.sign(&scope)?;
        tx.execute(
            "INSERT INTO events(kind,subject,ts) VALUES('snapshot',?,?)",
            params![id, at],
        )?;
        tx.commit()?;
        Ok(Some((jws, scope.summary(at))))
    }
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Scope {
    version: u8,
    device: String,
    network: u8,
    wireguard: String,
    seq: i64,
    issued: i64,
    expires: i64,
    udp: Vec<Permit>,
}

struct Trust {
    signer: String,
    device: String,
    network: u8,
    wireguard: String,
    seq: i64,
    issued: i64,
}

impl Trust {
    fn read(db: &Connection, keys: &Keys) -> Result<Self> {
        let trust = db.query_row(
            "SELECT signer,device,network,wireguard,seq,issued FROM trust WHERE singleton=1",
            [],
            |r| {
                Ok(Self {
                    signer: r.get(0)?,
                    device: r.get(1)?,
                    network: r.get(2)?,
                    wireguard: r.get(3)?,
                    seq: r.get(4)?,
                    issued: r.get(5)?,
                })
            },
        )?;
        ensure!(trust.wireguard == keys.public(), "wrong local key");
        Ok(trust)
    }

    fn current(&self, db: &Connection, at: i64) -> Result<Scope> {
        let stored: String = db
            .query_row("SELECT current_jws FROM trust WHERE singleton=1", [], |r| {
                r.get(0)
            })
            .context("no applied snapshot")?;
        self.verify(&stored, at)
    }

    fn verify(&self, jws: &str, at: i64) -> Result<Scope> {
        ensure!(jws.len() <= MAX_JWS, "snapshot too large");
        let (signed, sig) = jws.rsplit_once('.').context("missing signature")?;
        let (header, payload) = signed.split_once('.').context("missing payload")?;
        ensure!(
            header == B64.encode(HEADER),
            "unsupported signature profile"
        );
        let signature = B64.decode(sig).context("bad signature encoding")?;
        signature::UnparsedPublicKey::new(&signature::ED25519, decode_key(&self.signer)?)
            .verify(signed.as_bytes(), &signature)
            .map_err(|_| anyhow::anyhow!("invalid administrator signature"))?;
        let scope: Scope = serde_json::from_slice(&B64.decode(payload)?)?;
        ensure!(
            scope.version == 1
                && scope.seq > 0
                && scope.device == self.device
                && scope.network == self.network
                && scope.wireguard == self.wireguard,
            "wrong snapshot scope"
        );
        ensure!(
            scope.issued > 0
                && scope.issued <= at
                && at < scope.expires
                && scope.expires - scope.issued <= LEASE,
            "snapshot expired or not yet valid"
        );
        ensure!(scope.udp.len() <= MAX_GRANTS, "too many grants");
        let mut identities = BTreeMap::new();
        let mut owners = BTreeMap::new();
        let mut key_owners = BTreeMap::new();
        let mut unique = BTreeSet::new();
        for grant in &scope.udp {
            let (a, b) = (&grant.src, &grant.dst);
            ensure!(
                a.id != b.id
                    && (a.id == scope.device || b.id == scope.device)
                    && grant.port > 0
                    && grant.revision > 0
                    && unique.insert((&a.id, &b.id, grant.port)),
                "unexpected or duplicate permission"
            );
            for node in [a, b] {
                if let Some(old) = identities.insert(&node.id, node) {
                    ensure!(old == node, "inconsistent device");
                    continue;
                }
                validate_id(&node.id)?;
                validate_key(&node.key)?;
                ensure!(
                    node.network == scope.network
                        && node.ip.octets()[..3] == [10, 90, scope.network]
                        && (1..=254).contains(&node.ip.octets()[3])
                        && node.generation > 0
                        && node.until > scope.issued
                        && (node.id != scope.device || node.key == scope.wireguard)
                        && owners.insert(node.ip, &node.id).is_none()
                        && key_owners.insert(&node.key, &node.id).is_none(),
                    "invalid route or key binding"
                );
            }
        }
        Ok(scope)
    }
}

/// Local, per-device storage. Trust bootstrap is deliberately separate from importing data.
pub struct Store(Connection);
impl Store {
    pub fn trust(path: &Path, keys: &Keys, id: &str, network: u8, signer: &str) -> Result<Self> {
        validate_id(id)?;
        ensure!(decode_key(signer)? != [0; 32], "invalid signer");
        drop(create_private(path)?);
        let mut db = Self::open(path)?;
        let tx = db.0.transaction()?;
        tx.execute_batch(SCHEMA)?;
        tx.execute(
            "INSERT INTO trust(singleton,signer,device,network,wireguard) VALUES(1,?,?,?,?)",
            params![signer, id, network, keys.public()],
        )?;
        tx.commit()?;
        Ok(db)
    }

    pub fn open(path: &Path) -> Result<Self> {
        let metadata = std::fs::symlink_metadata(path)?;
        ensure!(metadata.is_file(), "device state must be a regular file");
        #[cfg(unix)]
        {
            use std::os::unix::fs::MetadataExt;
            ensure!(
                metadata.mode() & 0o077 == 0 && metadata.nlink() == 1,
                "device state must be owner-only without links"
            );
        }
        let mut db = Connection::open_with_flags(path, OpenFlags::SQLITE_OPEN_READ_WRITE)?;
        db.busy_timeout(Duration::from_secs(3))?;
        if db.table_exists(None, "trust")? {
            let tx = db.transaction_with_behavior(TransactionBehavior::Immediate)?;
            let legacy: bool = tx.query_row(
                "SELECT NOT EXISTS(SELECT 1 FROM pragma_table_info('trust') WHERE name='observed')",
                [],
                |r| r.get(0),
            )?;
            if legacy {
                tx.execute_batch(
                    "ALTER TABLE trust ADD COLUMN observed INTEGER NOT NULL DEFAULT 0;
                    ALTER TABLE trust ADD COLUMN continuity INTEGER NOT NULL DEFAULT 0;
                    UPDATE trust SET observed=issued,continuity=seq;",
                )?;
            }
            tx.commit()?;
        }
        Ok(Self(db))
    }

    /// Observe even when the delivery channel has disappeared. An expired
    /// snapshot must not come back to life when a machine clock is reset.
    pub(crate) fn observe(&self, at: i64) -> Result<()> {
        observe(&self.0, at)
    }

    pub fn apply(&mut self, keys: &Keys, jws: &str, at: i64) -> Result<Summary> {
        let tx = self
            .0
            .transaction_with_behavior(TransactionBehavior::Immediate)?;
        let trust = Trust::read(&tx, keys)?;
        let scope = trust.verify(jws, at)?;
        ensure!(
            scope.seq > trust.seq && scope.issued >= trust.issued,
            "replayed or older snapshot"
        );
        let (seen, epoch): (i64, i64) = tx.query_row(
            "SELECT observed,continuity FROM trust WHERE singleton=1",
            [],
            |r| Ok((r.get(0)?, r.get(1)?)),
        )?;
        ensure!(at >= seen, "device clock regressed");
        // No lapse in either the signed snapshot or any participating lease.
        let same = trust.seq > 0
            && trust.current(&tx, at).is_ok_and(|s| {
                s.seq == trust.seq
                    && s.issued == trust.issued
                    && scope.continues(&s)
                    && s.udp.iter().all(|p| at < p.src.until.min(p.dst.until))
            });
        let continuity = if same { epoch } else { scope.seq };
        tx.execute(
            "UPDATE trust SET seq=?,issued=?,current_jws=?,observed=?,continuity=? WHERE singleton=1",
            params![scope.seq, scope.issued, jws, at, continuity],
        )?;
        tx.commit()?;
        Ok(scope.summary(at))
    }

    pub(crate) fn same(&self, keys: &Keys, jws: &str, at: i64) -> Result<Option<Summary>> {
        let tx = self.0.unchecked_transaction()?;
        let trust = Trust::read(&tx, keys)?;
        let exists: bool = tx.query_row(
            "SELECT current_jws IS ? FROM trust WHERE singleton=1",
            [jws],
            |r| r.get(0),
        )?;
        if !exists {
            return Ok(None);
        }
        let scope = trust.verify(jws, at)?;
        ensure!(
            scope.seq == trust.seq && scope.issued == trust.issued,
            "invalid local sequence"
        );
        Ok(Some(scope.summary(at)))
    }

    pub fn active(&self, keys: &Keys, at: i64) -> Result<Session<'_>> {
        self.observe(at)?;
        let tx = self.0.unchecked_transaction()?;
        let trust = Trust::read(&tx, keys)?;
        let scope = trust.current(&tx, at)?;
        ensure!(
            scope.seq == trust.seq && scope.issued == trust.issued,
            "invalid local sequence"
        );
        let continuity =
            tx.query_row("SELECT continuity FROM trust WHERE singleton=1", [], |r| {
                r.get(0)
            })?;
        ensure!(
            continuity > 0 && continuity <= scope.seq,
            "invalid local continuity"
        );
        tx.commit()?;
        let deadlines = scope
            .udp
            .iter()
            .map(|p| Cell::new(p.src.until.min(p.dst.until)))
            .collect();
        Ok(Session {
            db: &self.0,
            seq: Cell::new(scope.seq),
            expires: Cell::new(scope.expires),
            deadlines,
            scope,
            trust,
            continuity,
            baseline: (at, Instant::now()),
        })
    }
}

fn observe(db: &Connection, at: i64) -> Result<()> {
    let last: i64 = db.query_row("SELECT observed FROM trust WHERE singleton=1", [], |r| {
        r.get(0)
    })?;
    ensure!(at >= last && at > 0, "device clock regressed");
    if last < at {
        ensure!(
            db.execute(
                "UPDATE trust SET observed=?1 WHERE singleton=1 AND observed<=?1",
                [at]
            )? == 1,
            "device clock regressed"
        );
    }
    Ok(())
}

#[derive(Serialize)]
pub struct Summary {
    pub seq: i64,
    pub expires: i64,
    pub grants: usize,
}

impl Scope {
    fn continues(&self, old: &Self) -> bool {
        self.udp.len() == old.udp.len()
            && self.udp.iter().zip(&old.udp).all(|(next, prior)| {
                if next.src.until < prior.src.until || next.dst.until < prior.dst.until {
                    return false;
                }
                // Compare every other signed field, including the policy epoch.
                let mut normalized = next.clone();
                normalized.src.until = prior.src.until;
                normalized.dst.until = prior.dst.until;
                normalized == *prior
            })
    }

    fn summary(&self, at: i64) -> Summary {
        Summary {
            seq: self.seq,
            expires: self.expires,
            grants: self
                .udp
                .iter()
                .filter(|p| {
                    p.src.until.min(p.dst.until) > at && self.issued <= at && at < self.expires
                })
                .count(),
        }
    }
}

/// Readers keep the signed claims in memory, checking the live counter on each packet.
pub struct Session<'a> {
    db: &'a Connection,
    scope: Scope,
    trust: Trust,
    continuity: i64,
    seq: Cell<i64>,
    expires: Cell<i64>,
    // The original permit remains pinned to this session. Only its effective
    // deadline can move, after rechecking continuity and the new signature.
    deadlines: Vec<Cell<i64>>,
    baseline: (i64, Instant),
}
impl Session<'_> {
    pub fn summary(&self, at: i64) -> Summary {
        let live = self.refresh(at).is_ok();
        Summary {
            seq: self.seq.get(),
            expires: self.expires.get(),
            grants: if live {
                self.deadlines
                    .iter()
                    .filter(|until| until.get() > at)
                    .count()
            } else {
                0
            },
        }
    }
    fn refresh(&self, at: i64) -> Result<()> {
        ensure!(
            at >= self
                .baseline
                .0
                .saturating_add(self.baseline.1.elapsed().as_secs() as i64),
            "device clock regressed"
        );
        observe(self.db, at)?;
        let tx = self.db.unchecked_transaction()?;
        let (seq, continuity, observed): (i64, i64, i64) = tx.query_row(
            "SELECT seq,continuity,observed FROM trust WHERE singleton=1",
            [],
            |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)),
        )?;
        ensure!(
            continuity == self.continuity && seq >= self.seq.get() && at >= observed,
            "snapshot replaced"
        );
        if seq != self.seq.get() {
            let new = self.trust.current(&tx, at)?;
            ensure!(
                new.seq == seq && new.continues(&self.scope),
                "authorization changed"
            );
            for (limit, grant) in self.deadlines.iter().zip(&new.udp) {
                limit.set(grant.src.until.min(grant.dst.until));
            }
            self.seq.set(seq);
            self.expires.set(new.expires);
        }
        ensure!(
            at >= self.scope.issued && at < self.expires.get(),
            "expired snapshot"
        );
        Ok(())
    }

    pub fn permit(&self, src: &str, dst: &str, port: u16, at: i64) -> Result<Permit> {
        let mut grant = self
            .scope
            .udp
            .iter()
            .find(|p| p.src.id == src && p.dst.id == dst && p.port == port)
            .cloned()
            .context("service not in device grants")?;
        // The controller can refresh while this device is disconnected. Pin
        // the local continuity as well, so changing Session cannot revive a
        // pre-gap Endpoint even when the remote policy remained identical.
        grant.revision = self.continuity;
        self.check(&grant, at)?;
        Ok(grant)
    }
}
impl Authorization for Session<'_> {
    fn check(&self, permit: &Permit, at: i64) -> Result<()> {
        self.refresh(at)?;
        let Permit {
            src,
            dst,
            port,
            revision,
        } = permit;
        ensure!(*revision == self.continuity, "stale local permission");
        let index = self
            .scope
            .udp
            .iter()
            .position(|p| &p.src == src && &p.dst == dst && &p.port == port)
            .context("unapproved permission")?;
        ensure!(at < self.deadlines[index].get(), "expired lease");
        Ok(())
    }
}
