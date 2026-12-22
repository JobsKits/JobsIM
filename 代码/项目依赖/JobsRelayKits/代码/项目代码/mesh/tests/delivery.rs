use anyhow::{Context, Result, ensure};
use jobs_mesh::{
    authority::{LEASE, Registry},
    delivery::{Publisher, pull},
    device::Keys,
    snapshot::{Issuer, Store},
    transport::{Authorization, now},
};
use serde_json::Value;
use std::{
    fs,
    io::{BufRead, BufReader, Read},
    path::{Path, PathBuf},
    process::{Child, Command, Stdio},
    thread,
    time::{Duration, Instant},
};

fn make_dir(parent: &Path, name: &str) -> Result<PathBuf> {
    let dir = parent.join(name);
    fs::create_dir(&dir)?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(&dir, fs::Permissions::from_mode(0o700))?;
    }
    Ok(dir)
}

fn register(db: &mut Registry, name: &str, keys: &Keys, t: i64) -> Result<()> {
    let token = db.invite(7, name, t)?;
    db.enroll(&keys.enroll(name, &token)?, t)?;
    db.approve(name, t)?;
    for op in ["publish", "approve-route", "install"] {
        db.route(name, op, &[], t)?;
    }
    Ok(())
}

struct Fixture {
    _dir: tempfile::TempDir,
    source: Registry,
    agent: Store,
    keys: Keys,
    channel: PathBuf,
    state: PathBuf,
    signing: PathBuf,
}

impl Fixture {
    fn make() -> Result<Self> {
        let dir = tempfile::tempdir()?;
        let channel = make_dir(dir.path(), "alice")?;
        let signing = dir.path().join("sign.key");
        let state = dir.path().join("agent.sqlite");
        let issuer = Issuer::create(&signing)?;
        let keys = Keys::new()?;
        let agent = Store::trust(&state, &keys, "alice", 7, &issuer.public())?;
        let mut source = Registry::memory()?;
        register(&mut source, "alice", &keys, 100)?;
        register(&mut source, "bob", &Keys::new()?, 100)?;
        source.policy("alice", "bob", 8123, true, 100)?;
        Ok(Self {
            _dir: dir,
            source,
            agent,
            keys,
            channel,
            state,
            signing,
        })
    }
    fn publisher(&self) -> Result<Publisher> {
        Publisher::open(&self.channel, "alice", Issuer::load(&self.signing)?, 10)
    }
    fn import(&mut self, t: i64) -> Result<Option<i64>> {
        Ok(pull(&self.channel, &mut self.agent, &self.keys, t)?.map(|r| r.seq))
    }
}

#[test]
fn selective_updates_and_transparent_refresh() -> Result<()> {
    let mut f = Fixture::make()?;
    let mut publisher = f.publisher()?;
    assert!(f.publisher().is_err());
    publisher.step(&mut f.source, 100)?;
    assert_eq!(f.import(100)?, Some(1));
    let reader = Store::open(&f.state)?;
    let session = reader.active(&f.keys, 100)?;
    let permit = session.permit("alice", "bob", 8123, 100)?;
    register(&mut f.source, "elsewhere", &Keys::new()?, 101)?;
    assert!(publisher.step(&mut f.source, 101)?.is_none());
    assert!(f.import(101)?.is_none());
    assert_eq!(publisher.step(&mut f.source, 105)?.unwrap().seq, 2);
    assert_eq!(f.import(105)?, Some(2));
    session.check(&permit, 111)?;
    assert_eq!(session.summary(111).expires, 115);
    // Revoking and regranting between scans invalidates the old session.
    f.source.policy("alice", "bob", 8123, false, 111)?;
    f.source.policy("alice", "bob", 8123, true, 111)?;
    publisher.step(&mut f.source, 111)?;
    assert_eq!(f.import(111)?, Some(3));
    assert!(session.check(&permit, 111).is_err());
    assert!(
        f.agent
            .active(&f.keys, 111)?
            .permit("alice", "bob", 8123, 111)
            .is_ok()
    );
    drop(publisher);
    assert!(Publisher::open(&f.channel, "bob", Issuer::load(&f.signing)?, 10).is_err());
    Ok(())
}

#[test]
fn timely_renewal_only_bridges_continuous_signed_grants() -> Result<()> {
    let mut f = Fixture::make()?;
    let mut writer = f.publisher()?;
    writer.step(&mut f.source, 393)?;
    f.import(393)?;
    let reader = Store::open(&f.state)?;
    let session = reader.active(&f.keys, 393)?;
    let grant = session.permit("alice", "bob", 8123, 393)?;
    assert_eq!(grant.src.until.min(grant.dst.until), 400);
    // Publish both changes immediately, long before the normal refresh.
    for (id, at) in [("alice", 394), ("bob", 395)] {
        f.source.renew(id, at)?;
        assert!(writer.step(&mut f.source, at)?.is_some());
        assert!(f.import(at)?.is_some());
    }
    assert!(f.source.renew("alice", 390).is_err());
    session.check(&grant, 401)?;
    assert_eq!(session.summary(401).grants, 1);
    let mut forged = grant.clone();
    forged.src.until += 1;
    assert!(session.check(&forged, 401).is_err());
    // A missed withdraw-and-reinstall still invalidates old keys and sessions.
    for op in ["withdraw", "publish", "approve-route", "install"] {
        f.source.route("bob", op, &[], 402)?;
    }
    f.source.policy("alice", "bob", 8123, true, 402)?;
    writer.step(&mut f.source, 402)?;
    f.import(402)?;
    assert!(session.check(&grant, 402).is_err());
    let fresh = reader.active(&f.keys, 402)?;
    let grant = fresh.permit("alice", "bob", 8123, 402)?;
    f.source.rotate("bob", &Keys::new()?.public(), 403)?;
    for op in ["publish", "approve-route", "install"] {
        f.source.route("bob", op, &[], 403)?;
    }
    f.source.policy("alice", "bob", 8123, true, 403)?;
    writer.step(&mut f.source, 403)?;
    f.import(403)?;
    assert!(fresh.check(&grant, 403).is_err());
    Ok(())
}

#[test]
fn renewed_snapshot_after_local_gap_requires_a_fresh_permit() -> Result<()> {
    let mut f = Fixture::make()?;
    let mut publisher = f.publisher()?;
    publisher.step(&mut f.source, 100)?;
    f.import(100)?;
    let reader = Store::open(&f.state)?;
    let old = reader.active(&f.keys, 100)?;
    let pinned = old.permit("alice", "bob", 8123, 100)?;
    // Controller refreshes the exact same rule on time. The device cannot
    // fetch it until the old local snapshot has already expired.
    publisher.step(&mut f.source, 105)?;
    assert!(old.check(&pinned, 110).is_err());
    f.import(111)?;
    let recovered = reader.active(&f.keys, 111)?;
    let fresh = recovered.permit("alice", "bob", 8123, 111)?;
    assert!(old.check(&pinned, 111).is_err());
    assert!(recovered.check(&pinned, 111).is_err());
    recovered.check(&fresh, 111)?;
    Ok(())
}

#[test]
fn delayed_renewal_never_revives_an_expired_session() -> Result<()> {
    for (start, late) in [(393, 400), (380, 390)] {
        let mut f = Fixture::make()?;
        let mut writer = f.publisher()?;
        writer.step(&mut f.source, start)?;
        f.import(start)?;
        let reader = Store::open(&f.state)?;
        let session = reader.active(&f.keys, start)?;
        let grant = session.permit("alice", "bob", 8123, start)?;
        for id in ["alice", "bob"] {
            f.source.renew(id, start + 1)?;
        }
        writer.step(&mut f.source, start + 1)?;
        // Local activation is delayed past either the original lease or snapshot.
        assert!(session.check(&grant, late).is_err());
        f.import(late)?;
        assert!(session.check(&grant, late).is_err());
        assert!(
            reader
                .active(&f.keys, late)?
                .permit("alice", "bob", 8123, late)
                .is_ok()
        );
        f.source.revoke("alice", late)?;
        assert!(f.source.renew("alice", late + 1).is_err());
        assert!(
            f.source
                .policy("alice", "bob", 8123, true, late + 1)
                .is_err()
        );
        writer.step(&mut f.source, late + 1)?;
        f.import(late + 1)?;
        assert_eq!(
            reader.active(&f.keys, late + 1)?.summary(late + 1).grants,
            0
        );
    }
    Ok(())
}

#[test]
fn disconnect_clock_rollback_and_lapsed_lease() -> Result<()> {
    let mut f = Fixture::make()?;
    let mut publisher = f.publisher()?;
    publisher.step(&mut f.source, 100)?;
    f.import(100)?;
    fs::remove_file(f.channel.join("snapshot.json"))?;
    assert!(f.import(110).is_err());
    assert!(f.agent.active(&f.keys, 110).is_err());
    let reopened = Store::open(&f.state)?;
    assert!(reopened.active(&f.keys, 108).is_err());
    publisher.step(&mut f.source, 112)?;
    assert!(publisher.step(&mut f.source, 111).is_err());
    f.import(112)?;
    assert_eq!(reopened.active(&f.keys, 112)?.summary(112).grants, 1);
    publisher.step(&mut f.source, 400)?;
    f.import(400)?;
    assert!(f.source.node("alice", 400).is_err());
    assert_eq!(reopened.active(&f.keys, 400)?.summary(400).grants, 0);
    f.source.renew("alice", 401)?;
    f.source.renew("bob", 401)?;
    assert!(f.source.permit("alice", "bob", 8123, 401).is_err());
    f.source.policy("alice", "bob", 8123, true, 401)?;
    publisher.step(&mut f.source, 401)?;
    f.import(401)?;
    assert_eq!(reopened.active(&f.keys, 401)?.summary(401).grants, 1);
    Ok(())
}

#[test]
fn damaged_replayed_or_misdirected_files_do_not_overwrite_state() -> Result<()> {
    let mut f = Fixture::make()?;
    let mut publisher = f.publisher()?;
    let file = f.channel.join("snapshot.json");
    publisher.step(&mut f.source, 100)?;
    let old = fs::read(&file)?;
    f.import(100)?;
    fs::write(&file, b"{\"jws\":")?;
    assert!(f.import(101).is_err());
    publisher.step(&mut f.source, 101)?;
    assert_eq!(f.import(101)?, Some(2));
    f.source.revoke("bob", 102)?;
    publisher.step(&mut f.source, 102)?;
    assert_eq!(f.import(102)?, Some(3));
    fs::write(&file, old)?;
    assert!(f.import(103).is_err());
    let wrong = Issuer::load(&f.signing)?.export(&mut f.source, "bob", 10, 103)?;
    fs::write(
        &file,
        serde_json::to_vec(&serde_json::json!({"jws":wrong}))?,
    )?;
    assert!(f.import(103).is_err());
    let status = f.agent.active(&f.keys, 103)?.summary(103);
    assert_eq!((status.seq, status.grants), (3, 0));
    Ok(())
}

#[cfg(unix)]
#[test]
fn rejects_public_directories_and_link_substitution() -> Result<()> {
    use std::os::unix::fs::{PermissionsExt, symlink};
    let mut f = Fixture::make()?;
    fs::set_permissions(&f.channel, fs::Permissions::from_mode(0o755))?;
    assert!(f.publisher().is_err());
    fs::set_permissions(&f.channel, fs::Permissions::from_mode(0o700))?;
    let mut writer = f.publisher()?;
    writer.step(&mut f.source, 100)?;
    let file = f.channel.join("snapshot.json");
    assert_eq!(fs::metadata(&file)?.permissions().mode() & 0o777, 0o600);
    let original = fs::read(&f.signing)?;
    fs::remove_file(&file)?;
    symlink(&f.signing, &file)?;
    assert!(writer.step(&mut f.source, 101).is_err());
    assert!(f.import(101).is_err());
    assert_eq!(fs::read(&f.signing)?, original);
    Ok(())
}

fn cmd(root: &Path, args: &[&str]) -> Command {
    let mut c = Command::new(env!("CARGO_BIN_EXE_jobs-mesh"));
    c.current_dir(root).args(args);
    c
}

struct Worker(Child);
impl Drop for Worker {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

fn daemon(mut c: Command) -> Result<Worker> {
    Ok(Worker(
        c.stdout(Stdio::null()).stderr(Stdio::null()).spawn()?,
    ))
}

fn wait(mut pred: impl FnMut() -> bool, seconds: u64) -> Result<()> {
    let t = Instant::now();
    while !pred() {
        ensure!(
            t.elapsed() < Duration::from_secs(seconds),
            "timed out waiting for state"
        );
        thread::sleep(Duration::from_millis(35));
    }
    Ok(())
}

fn listener(bob: &Path) -> Result<(Worker, String)> {
    let mut worker = Worker(
        cmd(
            bob,
            &[
                "device",
                "state",
                "local.key",
                "echo",
                "alice",
                "bob",
                "8123",
                "127.0.0.1",
                "127.0.0.1",
                "0",
            ],
        )
        .stderr(Stdio::piped())
        .stdout(Stdio::null())
        .spawn()?,
    );
    let mut line = String::new();
    BufReader::new(worker.0.stderr.as_mut().unwrap()).read_line(&mut line)?;
    let port = line
        .trim()
        .strip_prefix("listening 127.0.0.1:")
        .expect("listener ready")
        .to_owned();
    Ok((worker, port))
}

type Agent = (PathBuf, Keys, Store, PathBuf);

fn start_pair(
    t: &tempfile::TempDir,
    registered: i64,
) -> Result<(Registry, Vec<Worker>, Vec<Agent>)> {
    let admin = make_dir(t.path(), "admin")?;
    let mut db = Registry::open(&admin.join("db"))?;
    let issuer = Issuer::create(&admin.join("admin.key"))?;
    let mut workers = vec![];
    let mut agents = vec![];
    for name in ["alice", "bob"] {
        let folder = make_dir(t.path(), name)?;
        let channel = make_dir(t.path(), &format!("{name}-channel"))?;
        let keys = Keys::create(&folder.join("local.key"))?;
        register(&mut db, name, &keys, registered)?;
        let store = Store::trust(&folder.join("state"), &keys, name, 7, &issuer.public())?;
        workers.push(daemon(cmd(
            &admin,
            &[
                "db",
                "db",
                "publish",
                "admin.key",
                name,
                channel.to_str().unwrap(),
                "3",
                "100",
                "0",
            ],
        ))?);
        workers.push(daemon(cmd(
            &folder,
            &[
                "device",
                "state",
                "local.key",
                "pull",
                channel.to_str().unwrap(),
                "100",
                "0",
            ],
        ))?);
        agents.push((folder, keys, store, channel));
    }
    Ok((db, workers, agents))
}

#[test]
fn processes_automatically_stop_recover_and_revoke() -> Result<()> {
    let t = tempfile::tempdir()?;
    let (mut db, mut workers, agents) = start_pair(&t, now())?;
    let all_have = |n| {
        agents.iter().all(|(_, k, store, _)| {
            store
                .active(k, now())
                .is_ok_and(|s| s.summary(now()).grants == n)
        })
    };
    wait(|| all_have(0), 5)?;
    db.policy("alice", "bob", 8123, true, now())?;
    wait(|| all_have(1), 5)?;
    let (alice, k, store, channel) = &agents[0];
    let bob = &agents[1].0;
    let send = |port: &str| {
        cmd(
            alice,
            &[
                "device",
                "state",
                "local.key",
                "ping",
                "alice",
                "bob",
                "8123",
                "127.0.0.1",
                "127.0.0.1",
                port,
            ],
        )
        .output()
    };
    let verified = || -> Result<()> {
        let (mut receiver, port) = listener(bob)?;
        let ping = send(&port)?;
        assert!(ping.status.success());
        assert_eq!(
            serde_json::from_slice::<Value>(&ping.stdout)?["payload_bytes"],
            32
        );
        assert!(receiver.0.wait()?.success());
        Ok(())
    };
    verified()?;
    let old = store.active(k, now())?;
    let grant = old.permit("alice", "bob", 8123, now())?;
    let away = t.path().join("interrupted");
    fs::rename(channel, &away)?;
    wait(|| store.active(k, now()).is_err(), 7)?;
    assert!(old.check(&grant, now()).is_err());
    assert!(!send("48123")?.status.success());
    fs::rename(&away, channel)?;
    wait(|| all_have(1), 5)?;
    assert!(old.check(&grant, now()).is_err());
    verified()?;
    let current = store.active(k, now())?;
    let grant = current.permit("alice", "bob", 8123, now())?;
    let (mut idle, port) = listener(bob)?;
    let started = Instant::now();
    db.revoke("alice", now())?;
    wait(|| all_have(0), 5)?;
    wait(|| idle.0.try_wait().unwrap().is_some(), 3)?;
    assert!(!idle.0.wait()?.success());
    assert!(current.check(&grant, now()).is_err());
    assert!(!send(&port)?.status.success());
    eprintln!(
        "local revocation to both devices and idle listener stop: {} ms",
        started.elapsed().as_millis()
    );
    assert!(
        workers
            .iter_mut()
            .all(|c| c.0.try_wait().unwrap().is_none())
    );
    drop(workers);
    Ok(())
}

#[test]
fn sustained_encrypted_flows_renew_lose_recover_and_stop() -> Result<()> {
    let t = tempfile::tempdir()?;
    // Backdate enrollment only. Publication, renewal, exchange and expiry
    // all run against real clocks and independent processes on loopback.
    let first_deadline = now() + 5;
    let (mut db, mut workers, agents) = start_pair(&t, first_deadline - LEASE)?;
    db.policy("alice", "bob", 8123, true, now())?;
    let both = |n| {
        agents.iter().all(|(_, k, s, _)| {
            s.active(k, now())
                .is_ok_and(|a| a.summary(now()).grants == n)
        })
    };
    wait(|| both(1), 4)?;
    let start = |rounds, delay| Flow::start(&agents[0].0, &agents[1].0, rounds, delay);
    let mut first = start(300, 20)?;
    ensure!(now() < first_deadline, "startup exceeded lease headroom");
    for name in ["alice", "bob"] {
        db.renew(name, now())?;
    }
    first.finish()?;
    assert!(now() > first_deadline);
    eprintln!("on-time operator renewal: 300/300 exchanges across both original lease deadlines");

    let mut broken = start(2000, 10)?;
    let mut interrupted = vec![];
    for (name, _, _, channel) in &agents {
        let hidden = name.join("interrupted");
        fs::rename(channel, &hidden)?;
        interrupted.push((hidden, channel));
    }
    let counts = broken.stopped()?;
    assert!(
        agents
            .iter()
            .all(|(_, k, s, _)| s.active(k, now()).is_err())
    );
    eprintln!("delivery outage stopped both active endpoints after {counts:?} exchanges");
    for (hidden, channel) in interrupted {
        fs::rename(hidden, channel)?;
    }
    wait(|| both(1), 5)?;

    let begun = Instant::now();
    for _ in 0..3 {
        let mut flows = (0..4).map(|_| start(120, 4)).collect::<Result<Vec<_>>>()?;
        for f in &mut flows {
            assert!(f.client.0.try_wait()?.is_none() && f.server.0.try_wait()?.is_none());
        }
        for f in &mut flows {
            f.finish()?;
        }
    }
    eprintln!(
        "restored: 3 x 4 concurrent pairs x 120 = 1440 verified round trips in {} ms",
        begun.elapsed().as_millis()
    );

    let mut active = (0..3)
        .map(|_| start(2000, 10))
        .collect::<Result<Vec<_>>>()?;
    let rejected = Instant::now();
    db.revoke("bob", now())?;
    assert!(db.renew("bob", now()).is_err());
    wait(|| both(0), 4)?;
    for f in &mut active {
        f.stopped()?;
    }
    eprintln!(
        "revocation to both empty grant sets and all six flow exits: {} ms",
        rejected.elapsed().as_millis()
    );
    for (agent, role) in agents.iter().zip(["ping", "echo"]) {
        let result = probe(&agent.0, role, "48123", 2, 0).output()?;
        assert!(!result.status.success());
        assert!(String::from_utf8_lossy(&result.stderr).contains("service not in device grants"));
    }
    assert!(
        workers
            .iter_mut()
            .all(|c| c.0.try_wait().unwrap().is_none())
    );
    Ok(())
}

fn probe(root: &Path, role: &str, port: &str, rounds: u64, pause: u64) -> Command {
    let mut c = cmd(
        root,
        &[
            "device",
            "state",
            "local.key",
            role,
            "alice",
            "bob",
            "8123",
            "127.0.0.1",
            "127.0.0.1",
            port,
            &rounds.to_string(),
        ],
    );
    if role == "ping" {
        c.arg(pause.to_string());
    }
    c.stderr(Stdio::piped()).stdout(Stdio::piped());
    c
}

struct Flow {
    server: Worker,
    client: Worker,
    rounds: u64,
    scheduled_seconds: u64,
}

impl Worker {
    fn line(&mut self) -> Result<String> {
        let mut line = String::new();
        BufReader::new(self.0.stderr.as_mut().unwrap()).read_line(&mut line)?;
        Ok(line.trim().to_owned())
    }

    fn outcome(&mut self, success: bool, timeout: u64) -> Result<String> {
        wait(|| self.0.try_wait().unwrap().is_some(), timeout).with_context(|| {
            format!("flow process still running after {timeout}s, expected success={success}")
        })?;
        let status = self.0.wait()?;
        let mut error = String::new();
        self.0.stderr.as_mut().unwrap().read_to_string(&mut error)?;
        ensure!(
            status.success() == success,
            "unexpected flow exit {status}: {error}"
        );
        if !success {
            return Ok(error);
        }
        let mut output = String::new();
        self.0
            .stdout
            .as_mut()
            .unwrap()
            .read_to_string(&mut output)?;
        Ok(output)
    }
}

impl Flow {
    fn start(alice: &Path, bob: &Path, rounds: u64, pause: u64) -> Result<Self> {
        let mut server = Worker(probe(bob, "echo", "0", rounds, 0).spawn()?);
        let line = server.line()?;
        let port = line
            .strip_prefix("listening 127.0.0.1:")
            .context("listener unavailable")?;
        let mut client = Worker(probe(alice, "ping", port, rounds, pause).spawn()?);
        for worker in [&mut client, &mut server] {
            let first = worker.line()?;
            ensure!(
                first == "first exchange verified",
                "no confirmed exchange: {first}"
            );
        }
        Ok(Self {
            server,
            client,
            rounds,
            // A completed flow deliberately sleeps between exchanges. An interrupted
            // flow must still stop within the original deadline, regardless of pacing.
            scheduled_seconds: (rounds.saturating_sub(1) * pause).div_ceil(1000),
        })
    }

    fn finish(&mut self) -> Result<()> {
        for worker in [&mut self.client, &mut self.server] {
            let report: Value =
                serde_json::from_str(&worker.outcome(true, 12 + self.scheduled_seconds)?)?;
            assert_eq!(report["rounds"], self.rounds);
            assert_eq!(report["payload_bytes"], 32 * self.rounds);
        }
        Ok(())
    }

    fn stopped(&mut self) -> Result<Vec<u64>> {
        let mut counts = vec![];
        for worker in [&mut self.client, &mut self.server] {
            let error = worker.outcome(false, 12)?;
            ensure!(
                error.contains("snapshot replaced")
                    || error.contains("expired snapshot")
                    || error.contains("snapshot expired"),
                "unexpected stop: {error}"
            );
            let total = error
                .split_whitespace()
                .find_map(|s| s.parse::<u64>().ok())
                .context("missing exchange count")?;
            ensure!((1..self.rounds).contains(&total), "incomplete test");
            counts.push(total);
        }
        Ok(counts)
    }
}

#[test]
fn legacy_device_state_migrates_without_resetting_sequence() -> Result<()> {
    let mut f = Fixture::make()?;
    let mut writer = f.publisher()?;
    writer.step(&mut f.source, 100)?;
    f.import(100)?;
    let old = fs::read(f.channel.join("snapshot.json"))?;
    let db = rusqlite::Connection::open(&f.state)?;
    db.execute_batch(
        "ALTER TABLE trust DROP COLUMN observed; ALTER TABLE trust DROP COLUMN continuity;",
    )?;
    drop(db);
    let mut reopened = Store::open(&f.state)?;
    let active = reopened.active(&f.keys, 101)?;
    assert_eq!(active.summary(101).seq, 1);
    assert!(active.permit("alice", "bob", 8123, 101).is_ok());
    drop(active);
    let file: Value = serde_json::from_slice(&old)?;
    assert!(
        reopened
            .apply(&f.keys, file["jws"].as_str().unwrap(), 101)
            .is_err()
    );
    fs::write(f.channel.join("snapshot.json"), vec![0u8; 600_000])?;
    assert!(pull(&f.channel, &mut reopened, &f.keys, 102).is_err());
    writer.step(&mut f.source, 102)?;
    assert_eq!(
        pull(&f.channel, &mut reopened, &f.keys, 102)?.unwrap().seq,
        2
    );
    Ok(())
}
