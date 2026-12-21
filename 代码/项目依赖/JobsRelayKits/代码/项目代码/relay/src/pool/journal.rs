//! The journal never stores ICE credentials. A restart retires all previous assignments.
use super::*;
use rusqlite::{params, Connection, OpenFlags};
use std::sync::Mutex;

pub struct Journal {
    connection: Mutex<Connection>,
    pub(super) denied: quota::Denied,
}

#[derive(Clone)]
pub struct Pending {
    pub node: String,
    pub tenant: String,
    pub lease: String,
}

impl Journal {
    pub(super) fn db(&self) -> Result<std::sync::MutexGuard<'_, Connection>> {
        self.connection
            .lock()
            .map_err(|_| anyhow::anyhow!("pool journal unavailable"))
    }

    pub fn open(file: &Path, identity: &str) -> Result<Self> {
        if !file.try_exists()? {
            let mut options = fs::OpenOptions::new();
            options.write(true).create_new(true);
            #[cfg(unix)]
            {
                use std::os::unix::fs::OpenOptionsExt;
                options.mode(0o600);
            }
            options.open(file)?;
        }
        private_file(file)?;
        // macOS /tmp and /var point at their physical directories. Never resolve a leaf symlink.
        let parent = file
            .parent()
            .filter(|p| !p.as_os_str().is_empty())
            .unwrap_or(Path::new("."));
        let physical = parent
            .canonicalize()?
            .join(file.file_name().context("invalid journal path")?);
        let db = Connection::open_with_flags(
            &physical,
            OpenFlags::SQLITE_OPEN_READ_WRITE
                | OpenFlags::SQLITE_OPEN_NO_MUTEX
                | OpenFlags::SQLITE_OPEN_NOFOLLOW,
        )?;
        db.busy_timeout(Duration::from_millis(300))?;
        db.execute_batch("PRAGMA synchronous=FULL;
            PRAGMA locking_mode=EXCLUSIVE;
            BEGIN EXCLUSIVE;
            CREATE TABLE IF NOT EXISTS identity (id INTEGER PRIMARY KEY CHECK(id=1), cluster TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS used (id TEXT PRIMARY KEY, until_at INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS assignments (
                lease TEXT PRIMARY KEY, id TEXT NOT NULL, node TEXT NOT NULL, tenant TEXT NOT NULL,
                until_at INTEGER NOT NULL, retry_at INTEGER, attempts INTEGER NOT NULL DEFAULT 0
            );
            CREATE INDEX IF NOT EXISTS retry ON assignments(retry_at);
            CREATE INDEX IF NOT EXISTS by_session ON assignments(id);")?;
        db.execute(
            "INSERT OR IGNORE INTO identity(id,cluster) VALUES(1,?)",
            [identity],
        )?;
        ensure!(db.query_row("SELECT cluster FROM identity WHERE id=1",[],|r|r.get::<_,String>(0))?==identity,
            "node order or pool identity changed; retain the original registry to close pending assignments");
        quota::migrate(&db)?;
        db.execute_batch("UPDATE assignments SET retry_at=0; COMMIT;")?;
        Ok(Self {
            connection: Mutex::new(db),
            denied: Default::default(),
        })
    }

    pub fn used(&self, id: &str) -> Result<bool> {
        Ok(self
            .db()?
            .query_row("SELECT EXISTS(SELECT 1 FROM used WHERE id=?)", [id], |r| {
                r.get(0)
            })?)
    }
    pub fn claim(&self, id: &str, deadline: u64) -> Result<bool> {
        Ok(self.db()?.execute(
            "INSERT OR IGNORE INTO used(id,until_at) VALUES(?,?)",
            params![id, i64::try_from(deadline)? + 300],
        )? == 1)
    }
    pub fn activate(&self, id: &str, lease: &str, expires: u64) -> Result<()> {
        let mut db = self.db()?;
        let tx = db.transaction()?;
        tx.execute(
            "UPDATE assignments SET retry_at=0 WHERE id=? AND retry_at IS NULL",
            [id],
        )?;
        let clock = i64::try_from(now())?;
        ensure!(
            tx.execute(
                "UPDATE assignments SET retry_at=NULL, until_at=min(until_at,?1)
                 WHERE id=?2 AND lease=?3 AND attempts=0 AND retry_at>?4 AND min(until_at,?1)>?4",
                params![i64::try_from(expires)?, id, lease, clock],
            )? == 1,
            "lease expired during acquisition"
        );
        tx.commit()?;
        Ok(())
    }
    pub fn retire_all(&self) -> Result<()> {
        self.db()?
            .execute("UPDATE assignments SET retry_at=0", [])?;
        Ok(())
    }
    pub fn retire(&self, id: &str) -> Result<()> {
        self.db()?.execute(
            "UPDATE assignments SET retry_at=0 WHERE id=? AND (retry_at IS NULL OR attempts=0)",
            [id],
        )?;
        Ok(())
    }
    pub fn completed(&self, lease: &str) -> Result<bool> {
        let mut db = self.db()?;
        let tx = db.transaction()?;
        tx.execute(
            "INSERT INTO outcomes(id, acknowledged)
             SELECT id,1 FROM assignments WHERE lease=? AND retry_at IS NOT NULL
             ON CONFLICT(id) DO UPDATE SET acknowledged=acknowledged+1",
            [lease],
        )?;
        let removed = tx.execute(
            "DELETE FROM assignments WHERE lease=? AND retry_at IS NOT NULL",
            [lease],
        )?;
        tx.commit()?;
        Ok(removed == 1)
    }
    pub fn count(&self, id: Option<&str>) -> Result<usize> {
        Ok(self.db()?.query_row(
            "SELECT count(*) FROM assignments WHERE retry_at IS NOT NULL AND (?1 IS NULL OR id=?1)",
            [id],
            |r| r.get::<_, i64>(0),
        )?.try_into()?)
    }
    pub fn sweep(&self, at: u64) -> Result<()> {
        let at = i64::try_from(at)?;
        let mut db = self.db()?;
        let tx = db.transaction()?;
        // Expiry frees seats, but is never evidence that the node acknowledged a cancellation.
        tx.execute(
            "INSERT INTO outcomes(id, expired)
             SELECT id,count(*) FROM assignments WHERE until_at<=? GROUP BY id
             ON CONFLICT(id) DO UPDATE SET expired=expired+excluded.expired",
            [at],
        )?;
        tx.execute("DELETE FROM assignments WHERE until_at<=?", [at])?;
        tx.execute("DELETE FROM used WHERE until_at<=?", [at])?;
        tx.commit()?;
        Ok(())
    }
    pub fn due(&self, id: Option<&str>, at: u64) -> Result<Vec<Pending>> {
        let at = i64::try_from(at)?;
        let mut db = self.db()?;
        let tx = db.transaction()?;
        let mut statement = tx.prepare(
            "SELECT lease,node,tenant FROM assignments WHERE retry_at<=?1 AND
             (?2 IS NULL OR id=?2) ORDER BY retry_at LIMIT 32",
        )?;
        let due = statement
            .query_map(params![at, id], |row| {
                Ok(Pending {
                    lease: row.get(0)?,
                    node: row.get(1)?,
                    tenant: row.get(2)?,
                })
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        drop(statement);
        for item in &due {
            tx.execute("UPDATE assignments SET retry_at=?+min(30,2 << min(attempts,4)),attempts=attempts+1 WHERE lease=?",params![at,item.lease])?;
        }
        tx.commit()?;
        Ok(due)
    }
    pub fn waiting(&self) -> Result<bool> {
        Ok(self.db()?.query_row(
            "SELECT EXISTS(SELECT 1 FROM assignments WHERE retry_at=0)",
            [],
            |r| r.get(0),
        )?)
    }
    pub fn reset_retries(&self, lease: &str) -> Result<()> {
        self.db()?.execute(
            "UPDATE assignments SET retry_at=0 WHERE lease=? AND retry_at IS NOT NULL",
            [lease],
        )?;
        Ok(())
    }
}
