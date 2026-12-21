//! Operator-provisioned, private, one-device file channel. No network listeners.
use crate::{
    authority::{LEASE, Registry, validate_id},
    device::{Keys, encode, random},
    snapshot::{Issuer, MAX_JWS, Store, Summary, create_private},
    transport::now,
};
use anyhow::{Context, Result, bail, ensure};
use serde::{Deserialize, Serialize};
use std::{
    fs::{self, File, Metadata, OpenOptions},
    io::{ErrorKind, Read, Seek, Write},
    path::{Path, PathBuf},
    thread,
    time::{Duration, Instant},
};

const NAME: &str = "snapshot.json";
const LOCK: &str = "publisher.lock";

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Envelope {
    jws: String,
}

fn private(metadata: &Metadata, directory: bool) -> Result<()> {
    ensure!(
        if directory {
            metadata.is_dir()
        } else {
            metadata.is_file()
        },
        "expected regular private path"
    );
    #[cfg(unix)]
    {
        use std::os::unix::fs::MetadataExt;
        ensure!(
            metadata.mode() & 0o077 == 0 && (directory || metadata.nlink() == 1),
            "channel must be owner-only without linked files"
        );
    }
    Ok(())
}

fn folder(path: &Path) -> Result<()> {
    let meta = fs::symlink_metadata(path)?;
    private(&meta, true)?;
    Ok(())
}

fn read_private(path: &Path, limit: usize) -> Result<Vec<u8>> {
    private(&fs::symlink_metadata(path)?, false)?;
    let file = File::open(path)?;
    private(&file.metadata()?, false)?;
    let mut data = Vec::new();
    file.take((limit + 1) as u64).read_to_end(&mut data)?;
    ensure!(data.len() <= limit, "oversized delivery");
    Ok(data)
}

fn install(path: &Path, data: &[u8]) -> Result<()> {
    let tmp = path.join(format!(".pending-{}", encode(random()?).replace('/', "_")));
    let mut file = create_private(&tmp)?;
    let result = (|| -> Result<()> {
        file.write_all(data)?;
        file.sync_all()?;
        drop(file);
        fs::rename(&tmp, path.join(NAME))?;
        #[cfg(unix)]
        File::open(path)?.sync_all()?;
        Ok(())
    })();
    if result.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    result
}

/// A writer holds an exclusive per-channel lock and pins its device and issuer.
pub struct Publisher {
    dir: PathBuf,
    lock: File,
    recipient: String,
    issuer: Issuer,
    ttl: i64,
    last: Option<(i64, Vec<u8>)>,
}

impl Publisher {
    pub fn open(dir: &Path, id: &str, issuer: Issuer, ttl: i64) -> Result<Self> {
        validate_id(id)?;
        ensure!(
            (2..=LEASE).contains(&ttl),
            "publisher lifetime must be 2..300 seconds"
        );
        folder(dir)?;
        let dir = dir.canonicalize()?;
        for item in fs::read_dir(&dir)? {
            let entry = item?;
            let name = entry.file_name();
            ensure!(
                name == LOCK || name == NAME || name.to_string_lossy().starts_with(".pending-"),
                "use a dedicated delivery directory"
            );
            private(&fs::symlink_metadata(entry.path())?, false)?;
        }
        let marker = dir.join(LOCK);
        let mut lock = match fs::symlink_metadata(&marker) {
            Ok(meta) => {
                private(&meta, false)?;
                OpenOptions::new().read(true).write(true).open(&marker)?
            }
            Err(e) if e.kind() == ErrorKind::NotFound => {
                ensure!(
                    !dir.join(NAME).try_exists()?,
                    "refusing unowned delivery file"
                );
                create_private(&marker)?
            }
            Err(e) => return Err(e.into()),
        };
        lock.try_lock().context("channel already in use")?;
        let ident = ring::digest::digest(
            &ring::digest::SHA256,
            &serde_json::to_vec(&(issuer.public(), id))?,
        );
        if lock.metadata()?.len() == 0 {
            ensure!(
                !dir.join(NAME).try_exists()?,
                "refusing unowned delivery file"
            );
            lock.write_all(ident.as_ref())?;
            lock.sync_all()?;
        }
        lock.rewind()?;
        let mut identifier = Vec::new();
        (&mut lock).take(33).read_to_end(&mut identifier)?;
        ensure!(
            identifier == ident.as_ref(),
            "channel belongs to a different recipient or issuer"
        );
        Ok(Self {
            dir,
            lock,
            recipient: id.to_owned(),
            issuer,
            ttl,
            last: None,
        })
    }

    pub fn step(&mut self, db: &mut Registry, at: i64) -> Result<Option<Summary>> {
        folder(&self.dir)?;
        let marker = fs::symlink_metadata(self.dir.join(LOCK))?;
        private(&marker, false)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::MetadataExt;
            let held = self.lock.metadata()?;
            ensure!(
                held.dev() == marker.dev() && held.ino() == marker.ino(),
                "channel lock changed"
            );
        }
        #[cfg(not(unix))]
        private(&self.lock.metadata()?, false)?;
        let current = self.dir.join(NAME);
        let previous = match fs::symlink_metadata(&current) {
            Ok(meta) => {
                private(&meta, false)?;
                match &self.last {
                    Some((seq, data))
                        if meta.len() == data.len() as u64
                            && read_private(&current, MAX_JWS + 64)? == *data =>
                    {
                        Some(*seq)
                    }
                    _ => None,
                }
            }
            Err(e) if e.kind() == ErrorKind::NotFound => None,
            Err(e) => return Err(e.into()),
        };
        if let Some((jws, report)) =
            self.issuer
                .issue(db, &self.recipient, self.ttl, at, previous)?
        {
            let data = serde_json::to_vec(&Envelope { jws })?;
            install(&self.dir, &data)?;
            self.last = Some((report.seq, data));
            return Ok(Some(report));
        }
        Ok(None)
    }
}

pub fn pull(dir: &Path, store: &mut Store, keys: &Keys, at: i64) -> Result<Option<Summary>> {
    store.observe(at)?;
    folder(dir)?;
    let data = read_private(&dir.join(NAME), MAX_JWS + 64)?;
    let message: Envelope = serde_json::from_slice(&data)?;
    if store.same(keys, &message.jws, at)?.is_some() {
        return Ok(None);
    }
    Ok(Some(store.apply(keys, &message.jws, at)?))
}

/// Polling uses sleep/Instant. The signed deadlines still use wall time.
/// Zero rounds means run in the foreground until the operator stops it.
pub fn run(
    label: &str,
    interval: u64,
    rounds: u64,
    mut tick: impl FnMut(i64) -> Result<Option<Summary>>,
) -> Result<serde_json::Value> {
    ensure!(
        (50..=60_000).contains(&interval),
        "interval must be 50..60000 ms"
    );
    let mut processed = 0u64;
    let mut attempts = 0u64;
    let mut errors = 0u64;
    let mut outage = false;
    let (wall, start) = (now(), Instant::now());
    let mut last = wall;
    loop {
        attempts += 1;
        let at = now();
        let steady = wall.saturating_add(start.elapsed().as_secs() as i64);
        let result = if at < last || at < steady {
            Err(anyhow::anyhow!("wall clock regressed"))
        } else {
            last = at;
            tick(at)
        };
        match result {
            Ok(update) => {
                if let Some(status) = update {
                    processed += 1;
                    println!("{}", serde_json::json!({"event":label,"snapshot":status}));
                } else if outage || attempts == 1 {
                    println!("{}", serde_json::json!({"event":"current"}));
                }
                outage = false;
            }
            Err(e) => {
                errors += 1;
                // Never print the signed document, full file path, device ID or keys.
                if !outage {
                    eprintln!(
                        "{}",
                        serde_json::json!({"event":"delivery_failed","operation":label})
                    );
                }
                outage = true;
                if rounds == 1 {
                    return Err(e);
                }
            }
        }
        if rounds != 0 && attempts >= rounds {
            break;
        }
        thread::sleep(Duration::from_millis(interval));
    }
    if outage {
        bail!("delivery unavailable or rejected on last poll")
    }
    Ok(serde_json::json!({"ok":true,"attempts":attempts,"updates":processed,"failures":errors}))
}
