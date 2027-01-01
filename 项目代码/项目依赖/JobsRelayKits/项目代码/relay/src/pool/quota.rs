//! Admission and retirement use the same SQLite transaction boundary as assignment tracking.
//! A logical session owns one pair of seats, even while several nodes owe us a cancellation.
use super::{journal::Journal, now, Route, Spec};
use anyhow::{ensure, Result};
use rusqlite::{params, Connection, OptionalExtension};
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};

#[derive(Debug, PartialEq, Eq)]
pub(super) enum Admission {
    Allowed,
    Duplicate,
    PoolFull,
    Tenant,
    Subject,
}

#[derive(Default)]
pub(super) struct Denied {
    tenant: AtomicU64,
    subject: AtomicU64,
}

// Legacy journals have no subject bindings. Each unresolved legacy pair counts
// once against every subject in that tenant until cancellation or expiry.
pub(super) fn migrate(db: &Connection) -> Result<()> {
    db.execute_batch(
        "CREATE TABLE IF NOT EXISTS charges (
            id TEXT PRIMARY KEY, tenant TEXT NOT NULL, a BLOB, b BLOB,
            CHECK((a IS NULL) = (b IS NULL))
        );
        CREATE INDEX IF NOT EXISTS by_tenant ON charges(tenant);
        INSERT OR IGNORE INTO charges(id,tenant) SELECT id,tenant FROM assignments;
        DELETE FROM charges WHERE NOT EXISTS(SELECT 1 FROM assignments WHERE id=charges.id);
        CREATE TRIGGER IF NOT EXISTS release_last AFTER DELETE ON assignments
        WHEN NOT EXISTS(SELECT 1 FROM assignments WHERE id=OLD.id)
        BEGIN DELETE FROM charges WHERE id=OLD.id; END;
        CREATE TABLE IF NOT EXISTS outcomes (
            id TEXT PRIMARY KEY, acknowledged INTEGER NOT NULL DEFAULT 0,
            expired INTEGER NOT NULL DEFAULT 0
        );
        CREATE TRIGGER IF NOT EXISTS forget_outcome AFTER DELETE ON used
        BEGIN DELETE FROM outcomes WHERE id=OLD.id; END;
        CREATE INDEX IF NOT EXISTS by_expiry ON assignments(until_at);
        CREATE INDEX IF NOT EXISTS by_retention ON used(until_at);",
    )?;
    Ok(())
}

fn binding(scope: &str, tenant: &str, subject: &str) -> [u8; 32] {
    let mut hash = Sha256::new();
    hash.update(scope);
    hash.update([0]);
    hash.update(tenant);
    hash.update([0]);
    hash.update(subject);
    hash.finalize().into()
}

impl Journal {
    // A rejected admission rolls the replay fence back. Once a node might
    // have received the request, both the fence and cleanup record are durable.
    pub(super) fn stage(
        &self,
        id: &str,
        route: &Route,
        first: bool,
        spec: &Spec,
    ) -> Result<Admission> {
        let tenant = &route.tenant;
        let a = binding(&spec.id, tenant, &route.subjects[0]);
        let b = binding(&spec.id, tenant, &route.subjects[1]);
        ensure!(a != b, "pair requires two different subjects");
        let until = i64::try_from(route.expires)?;
        let mut db = self.db()?;
        let tx = db.transaction()?;
        if first {
            if tx.execute(
                "INSERT OR IGNORE INTO used(id,until_at) VALUES(?,?)",
                params![id, until + 300],
            )? == 0
            {
                return Ok(Admission::Duplicate);
            }
        } else {
            ensure!(
                tx.query_row("SELECT EXISTS(SELECT 1 FROM used WHERE id=?)", [id], |r| {
                    r.get::<_, bool>(0)
                })?,
                "missing session fence"
            );
        }
        let existing = tx
            .query_row(
                "SELECT tenant=?2 AND a=?3 AND b=?4 FROM charges WHERE id=?1",
                params![id, tenant, &a[..], &b[..]],
                |r| r.get::<_, bool>(0),
            )
            .optional()?;
        if let Some(matches) = existing {
            ensure!(matches, "attempted to change the charged pair");
        } else {
            if tx.query_row("SELECT count(*) FROM charges", [], |r| r.get::<_, i64>(0))? >= 4096 {
                return Ok(Admission::PoolFull);
            }
            let (sessions, left, right): (i64, i64, i64) = tx.query_row(
                "SELECT count(*),
                    count(CASE WHEN a IS NULL OR ?2 IN (a,b) THEN 1 END),
                    count(CASE WHEN a IS NULL OR ?3 IN (a,b) THEN 1 END)
                 FROM charges WHERE tenant=?1",
                params![tenant, &a[..], &b[..]],
                |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)),
            )?;
            if usize::try_from(sessions)? >= spec.tenant_limit / 2 {
                self.denied.tenant.fetch_add(1, Relaxed);
                return Ok(Admission::Tenant);
            }
            if usize::try_from(left.max(right))? >= spec.subject_limit {
                self.denied.subject.fetch_add(1, Relaxed);
                return Ok(Admission::Subject);
            }
            tx.execute(
                "INSERT INTO charges(id,tenant,a,b) VALUES(?,?,?,?)",
                params![id, tenant, &a[..], &b[..]],
            )?;
        }
        tx.execute(
            "INSERT INTO assignments(lease,id,node,tenant,until_at,retry_at) VALUES(?,?,?,?,?,?)",
            params![
                route.lease,
                id,
                route.node,
                tenant,
                until,
                i64::try_from(now())? + 8
            ],
        )?;
        tx.commit()?;
        Ok(Admission::Allowed)
    }

    pub(super) fn quota_status(&self, spec: &Spec) -> Result<Value> {
        let (charged, unsettled, legacy, expired): (i64, i64, i64, i64) = self.db()?.query_row(
            "SELECT count(*), count(CASE WHEN NOT EXISTS(
                 SELECT 1 FROM assignments WHERE id=charges.id AND retry_at IS NULL
             ) THEN 1 END),
             count(CASE WHEN a IS NULL THEN 1 END),
             (SELECT coalesce(sum(expired),0) FROM outcomes)
             FROM charges",
            [],
            |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?)),
        )?;
        Ok(json!({
            "tenantLimit":spec.tenant_limit, "subjectLimit":spec.subject_limit,
            "chargedSessions":charged, "chargedSeats":charged*2,
            "unsettledSessions":unsettled, "legacySessions":legacy,
            "tenantDenied":self.denied.tenant.load(Relaxed),
            "subjectDenied":self.denied.subject.load(Relaxed),
            "expiredWithoutAck":expired
        }))
    }

    pub(super) fn revocation(&self, id: &str, closed: u64) -> Result<Value> {
        let (pending, acknowledged, expired): (i64, i64, i64) = self.db()?.query_row(
            "SELECT (SELECT count(*) FROM assignments WHERE id=?1),
             coalesce((SELECT acknowledged FROM outcomes WHERE id=?1),0),
             coalesce((SELECT expired FROM outcomes WHERE id=?1),0)",
            [id],
            |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)),
        )?;
        let state = if pending != 0 {
            "pending"
        } else if expired != 0 {
            "expired"
        } else if acknowledged != 0 {
            "confirmed"
        } else {
            "blocked"
        };
        Ok(json!({
            "closed":closed, "pending":pending, "acknowledged":acknowledged,
            "expiredWithoutAck":expired, "state":state, "confirmed":state=="confirmed"
        }))
    }
}
