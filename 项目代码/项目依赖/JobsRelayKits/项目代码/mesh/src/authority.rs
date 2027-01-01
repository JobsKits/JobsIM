use crate::device::{Enrollment, decode_key, digest_invite, encode, random};
use anyhow::{Context, Result, ensure};
use boringtun::x25519::{PublicKey, StaticSecret};
use ipnet::Ipv4Net;
use rusqlite::{Connection, OptionalExtension, TransactionBehavior, params};
use serde::{Deserialize, Serialize};
use std::{net::Ipv4Addr, path::Path, time::Duration};

const QUARANTINE: i64 = 600;
pub const LEASE: i64 = 300;
pub struct Registry(pub(crate) Connection);

#[derive(Clone, Debug, Serialize, Deserialize, Eq, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Node {
    pub id: String,
    pub network: u8,
    pub ip: Ipv4Addr,
    pub key: String,
    pub generation: i64,
    pub until: i64,
}

#[derive(Clone, Debug, Serialize, Deserialize, Eq, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Permit {
    pub src: Node,
    pub dst: Node,
    pub port: u16,
    pub revision: i64,
}

pub(crate) fn validate_id(id: &str) -> Result<()> {
    ensure!(
        !id.is_empty()
            && id.len() <= 64
            && id
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"-_".contains(&b)),
        "invalid device id"
    );
    Ok(())
}

pub(crate) fn validate_key(key: &str) -> Result<()> {
    let bytes = decode_key(key)?;
    ensure!(
        bytes[31] & 128 == 0 && PublicKey::from(bytes).to_bytes() == bytes,
        "invalid public key"
    );
    let test = StaticSecret::from(random()?);
    ensure!(
        test.diffie_hellman(&PublicKey::from(bytes))
            .was_contributory(),
        "invalid peer key"
    );
    Ok(())
}

impl Registry {
    pub fn memory() -> Result<Self> {
        Self::init(Connection::open_in_memory()?)
    }
    pub fn open(path: &Path) -> Result<Self> {
        Self::init(Connection::open(path)?)
    }
    fn init(c: Connection) -> Result<Self> {
        c.busy_timeout(Duration::from_secs(5))?;
        ensure!(
            !c.table_exists(None, "trust")?,
            "device state cannot be used as a controller database"
        );
        c.execute_batch(include_str!("registry.sql"))?;
        Ok(Self(c))
    }

    // BEGIN IMMEDIATE serializes address selection and invitation consumption.
    fn change<T>(
        &mut self,
        kind: &str,
        id: &str,
        at: i64,
        f: impl FnOnce(&Connection) -> Result<T>,
    ) -> Result<T> {
        validate_id(id)?;
        let tx = self
            .0
            .transaction_with_behavior(TransactionBehavior::Immediate)?;
        let result = f(&tx)?;
        tx.execute(
            "INSERT INTO events(kind,subject,ts) VALUES(?,?,?)",
            params![kind, id, at],
        )?;
        tx.commit()?;
        Ok(result)
    }

    pub fn invite(&mut self, net: u8, id: &str, at: i64) -> Result<String> {
        self.change("invite", id, at, |c| {
            let token = encode(random()?);
            c.execute(
                "DELETE FROM invites WHERE expiry<=? OR id=?",
                params![at, id],
            )?;
            c.execute(
                "INSERT INTO invites VALUES(?,?,?,?)",
                params![digest_invite(&token), net, id, at + 300],
            )?;
            Ok(token)
        })
    }

    pub fn enroll(&mut self, r: &Enrollment, at: i64) -> Result<()> {
        r.verify()?;
        validate_key(&r.wireguard)?;
        self.change("enroll", &r.device, at, |c| {
            let net: u8 = c
                .query_row(
                    "DELETE FROM invites WHERE digest=? AND id=? AND expiry>? RETURNING net",
                    params![digest_invite(&r.invite), r.device, at],
                    |row| row.get(0),
                )
                .context("invalid, used or expired invitation")?;
            Self::insert(c, net, &r.device, &r.wireguard, Some(&r.identity))
        })
    }

    // An operator must verify a native peer's public key out of band.
    pub fn native(&mut self, net: u8, id: &str, key: &str, at: i64) -> Result<()> {
        validate_key(key)?;
        self.change("native", id, at, |c| Self::insert(c, net, id, key, None))
    }

    fn insert(c: &Connection, net: u8, id: &str, key: &str, identity: Option<&str>) -> Result<()> {
        c.execute("INSERT INTO used_keys VALUES(?)", [key])?;
        c.execute(
            "INSERT INTO devices(id,net,pubkey,identity) VALUES(?,?,?,?)",
            params![id, net, key, identity],
        )?;
        Ok(())
    }

    pub fn approve(&mut self, id: &str, at: i64) -> Result<Ipv4Addr> {
        self.change("approve",id,at,|c|{
            let net:u8=c.query_row("SELECT net FROM devices WHERE id=? AND state='pending'",[id],|r|r.get(0))?;
            c.execute("DELETE FROM quarantine WHERE until_ts<=?",[at])?;
            let slot:u8=c.query_row("WITH RECURSIVE pool(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM pool WHERE i<254)
               SELECT i FROM pool WHERE NOT EXISTS(SELECT 1 FROM devices WHERE net=?1 AND host=i)
               AND NOT EXISTS(SELECT 1 FROM quarantine WHERE net=?1 AND host=i) ORDER BY i LIMIT 1",[net],|r|r.get(0)).context("address pool exhausted")?;
            c.execute("UPDATE devices SET host=?,state='active',until_ts=? WHERE id=?",params![slot,at+LEASE,id])?;
            Ok(Ipv4Addr::new(10,90,net,slot))
        })
    }

    pub fn route(&mut self, id: &str, op: &str, conflicts: &[Ipv4Net], at: i64) -> Result<()> {
        self.change(op,id,at,|c|{
            let (old,new)=match op{
                "publish"=>(0,1),"approve-route"=>(1,2),"install"=>(2,3),"withdraw"=>(-1,0),
                _=>anyhow::bail!("unknown route operation"),
            };
            if new!=0 {
                let ip=Self::node_at(c,id,at,false)?.ip;
                ensure!(!conflicts.iter().any(|net|net.contains(&ip)),"conflicting host route");
            }
            let n=c.execute("UPDATE devices SET route=?1,generation=generation+1 WHERE id=?2 AND (route=?3 OR ?3=-1)",params![new,id,old])?;
            ensure!(n==1,"route out of order");
            if new==0 { Self::clear(c,id)?; }
            Ok(())
        })
    }

    fn clear(c: &Connection, id: &str) -> Result<()> {
        c.execute("DELETE FROM grants WHERE src=?1 OR dst=?1", [id])?;
        c.execute("DELETE FROM invites WHERE id=?", [id])?;
        Ok(())
    }

    pub fn revoke(&mut self, id: &str, at: i64) -> Result<()> {
        self.change("revoke",id,at,|c|{
            Self::clear(c,id)?;
            c.execute("INSERT INTO quarantine SELECT net,host,? FROM devices WHERE id=? AND host IS NOT NULL",params![at+QUARANTINE,id])?;
            ensure!(c.execute("UPDATE devices SET state='revoked',route=0,until_ts=0,host=NULL,generation=generation+1 WHERE id=?",[id])?==1,"unknown device");
            Ok(())
        })
    }

    pub fn rotate(&mut self, id: &str, key: &str, at: i64) -> Result<()> {
        validate_key(key)?;
        self.change("rotate",id,at,|c|{
            Self::clear(c,id)?;
            c.execute("INSERT INTO used_keys VALUES(?)",[key])?;
            ensure!(c.execute("UPDATE devices SET pubkey=?,route=0,generation=generation+1 WHERE id=? AND state='active'",params![key,id])?==1,"inactive device");
            Ok(())
        })
    }

    // Renewal is an explicit controller approval. A stale client cannot renew itself.
    pub fn renew(&mut self, id: &str, at: i64) -> Result<()> {
        self.change("renew", id, at, |c| {
            // Renewing a lapsed device lease cannot revive old service permissions.
            c.execute(
                "DELETE FROM grants WHERE (src=?1 OR dst=?1) AND EXISTS(
                SELECT 1 FROM devices WHERE id=?1 AND until_ts<=?2)",
                params![id, at],
            )?;
            // An on-time extension preserves the current identity. A lapse is
            // a hard boundary even if an operator later reapproves the service.
            let until = at.checked_add(LEASE).context("lease overflow")?;
            ensure!(
                c.execute(
                    "UPDATE devices SET until_ts=?1,
                generation=generation+CASE WHEN until_ts<=?2 THEN 1 ELSE 0 END
                WHERE id=?3 AND state='active' AND until_ts<=?1",
                    params![until, at, id]
                )? == 1,
                "inactive device or lease clock regressed"
            );
            Ok(())
        })
    }

    pub(crate) fn node_at(c: &Connection, id: &str, at: i64, routed: bool) -> Result<Node> {
        c.query_row("SELECT net,host,pubkey,generation,until_ts FROM devices WHERE id=? AND state='active' AND until_ts>? AND (route=3 OR ?=0)",
        params![id,at,routed],|r|{
            let network = r.get(0)?;
            Ok(Node{id:id.into(),network,ip:Ipv4Addr::new(10,90,network,r.get(1)?),key:r.get(2)?,generation:r.get(3)?,until:r.get(4)?})
        }).context("inactive, expired or missing route")
    }
    pub fn node(&self, id: &str, at: i64) -> Result<Node> {
        Self::node_at(&self.0, id, at, true)
    }

    pub fn policy(&mut self, src: &str, dst: &str, port: u16, allow: bool, at: i64) -> Result<()> {
        ensure!(src != dst && port != 0, "invalid service");
        self.change(if allow { "grant" } else { "deny" }, src, at, |c| {
            c.execute(
                "DELETE FROM grants WHERE src=? AND dst=? AND port=?",
                params![src, dst, port],
            )?;
            if allow {
                ensure!(
                    Self::node_at(c, src, at, true)?.network
                        == Self::node_at(c, dst, at, true)?.network,
                    "cross-network access denied"
                );
                c.execute(
                    "INSERT INTO grants(src,dst,port) VALUES(?,?,?)",
                    params![src, dst, port],
                )?;
            }
            Ok(())
        })
    }

    pub fn permit(&self, src: &str, dst: &str, port: u16, at: i64) -> Result<Permit> {
        let tx = self.0.unchecked_transaction()?;
        let src = Self::node_at(&tx, src, at, true)?;
        let dst = Self::node_at(&tx, dst, at, true)?;
        ensure!(src.network == dst.network, "cross-network access denied");
        let revision = tx
            .query_row(
                "SELECT revision FROM grants WHERE src=? AND dst=? AND port=?",
                params![src.id, dst.id, port],
                |r| r.get(0),
            )
            .context("access denied")?;
        tx.commit()?;
        Ok(Permit {
            src,
            dst,
            port,
            revision,
        })
    }

    pub fn check(&self, permit: &Permit, at: i64) -> Result<()> {
        for node in [&permit.src, &permit.dst] {
            ensure!(
                node.ip.octets()[..3] == [10, 90, node.network]
                    && node.network == permit.src.network,
                "network mismatch"
            );
        }
        ensure!(at < permit.src.until.min(permit.dst.until), "expired lease");
        // A single SQLite snapshot covers all three revocation points.
        let valid=self.0.prepare_cached("SELECT 1 FROM grants g JOIN devices s ON s.id=g.src JOIN devices d ON d.id=g.dst
        WHERE s.net=d.net AND s.state='active' AND d.state='active' AND s.route=3 AND d.route=3 AND s.until_ts>?1 AND d.until_ts>?1
          AND s.id=?2 AND d.id=?3 AND s.generation=?4 AND d.generation=?5 AND g.port=?6 AND g.revision=?7
          AND s.pubkey=?8 AND d.pubkey=?9 AND s.net=?10 AND s.host=?11 AND d.host=?12")?
            .query_row(params![at,permit.src.id,permit.dst.id,permit.src.generation,permit.dst.generation,permit.port,permit.revision,
            permit.src.key,permit.dst.key,permit.src.network,permit.src.ip.octets()[3],permit.dst.ip.octets()[3]],|r|r.get::<_,u8>(0)).optional()?;
        ensure!(valid == Some(1), "access revoked");
        Ok(())
    }

    pub fn status(&self, at: i64) -> Result<serde_json::Value> {
        let (revision, devices, active, routes, rules): (i64, i64, i64, i64, i64) =
            self.0.query_row(
                "SELECT
        (SELECT COALESCE(MAX(revision),0) FROM events),COUNT(*),
        COUNT(*) FILTER(WHERE state='active' AND until_ts>?1),
        COUNT(*) FILTER(WHERE state='active' AND route=3 AND until_ts>?1),
        (SELECT COUNT(*) FROM grants) FROM devices",
                [at],
                |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?)),
            )?;
        Ok(
            serde_json::json!({"revision":revision,"devices":devices,"leased":active,"routes":routes,"rules":rules,"sqlite":rusqlite::version()}),
        )
    }
}
