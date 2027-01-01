use anyhow::Result;
use base64::{Engine, engine::general_purpose::URL_SAFE_NO_PAD};
use jobs_mesh::{
    authority::Registry,
    device::Keys,
    snapshot::{Issuer, Store},
    transport::{Endpoint, now},
};
use serde_json::Value;
use std::{
    fs,
    io::{BufRead, BufReader, Write},
    path::Path,
    process::{Command, Stdio},
};

fn member(db: &mut Registry, id: &str, network: u8, t: i64) -> Result<Keys> {
    let k = Keys::new()?;
    let invite = db.invite(network, id, t)?;
    db.enroll(&k.enroll(id, &invite)?, t)?;
    db.approve(id, t)?;
    for op in ["publish", "approve-route", "install"] {
        db.route(id, op, &[], t)?;
    }
    Ok(k)
}

#[test]
fn minimal_grants_signature_and_binding() -> Result<()> {
    let dir = tempfile::tempdir()?;
    let p = dir.path();
    let issuer = Issuer::create(&p.join("sign.key"))?;
    let other = Issuer::create(&p.join("other.key"))?;
    let mut db = Registry::memory()?;
    let a = member(&mut db, "alice", 7, 100)?;
    let b = member(&mut db, "bob", 7, 100)?;
    let unrelated = member(&mut db, "secret_device", 7, 100)?;
    member(&mut db, "unrelated_tenant", 9, 100)?;
    db.policy("alice", "bob", 80, true, 101)?;
    db.policy("bob", "secret_device", 9000, true, 101)?;
    let token = issuer.export(&mut db, "alice", 60, 110)?;
    let claims = String::from_utf8(URL_SAFE_NO_PAD.decode(token.split('.').nth(1).unwrap())?)?;
    for private in [
        "secret_device",
        "unrelated_tenant",
        &unrelated.public(),
        "identity",
        "invite",
        "digest",
        "events",
    ] {
        assert!(!claims.contains(private));
    }
    let path = p.join("agent.sqlite");
    let mut agent = Store::trust(&path, &a, "alice", 7, &issuer.public())?;
    assert!(agent.active(&a, 110).is_err());
    assert!(Store::trust(&path, &a, "alice", 7, &other.public()).is_err());
    assert!(agent.apply(&b, &token, 110).is_err());
    assert!(agent.apply(&a, &token, 109).is_err());
    assert!(agent.apply(&a, &token, 170).is_err());
    let mut wrong = Store::trust(&p.join("other.sqlite"), &a, "alice", 7, &other.public())?;
    assert!(wrong.apply(&a, &token, 110).is_err());
    let mut wrong_net = Store::trust(&p.join("net.sqlite"), &a, "alice", 8, &issuer.public())?;
    assert!(wrong_net.apply(&a, &token, 110).is_err());
    let mut wrong_name = Store::trust(&p.join("name.sqlite"), &a, "bob", 7, &issuer.public())?;
    assert!(wrong_name.apply(&a, &token, 110).is_err());
    let summary = agent.apply(&a, &token, 110)?;
    assert_eq!((summary.seq, summary.grants, summary.expires), (1, 1, 170));
    assert!(other.export(&mut db, "alice", 60, 111).is_err());
    assert!(issuer.export(&mut db, "alice", 301, 111).is_err());
    assert!(issuer.export(&mut db, "alice", 60, 109).is_err());
    let next = issuer.export(&mut db, "alice", 60, 111)?;
    let mut parts = next.split('.').map(String::from).collect::<Vec<_>>();
    parts[1] = URL_SAFE_NO_PAD.encode(claims.replace("\"port\":80", "\"port\":443"));
    assert!(agent.apply(&a, &parts.join("."), 111).is_err());
    assert!(
        agent
            .apply(&a, &issuer.export(&mut db, "bob", 60, 111)?, 111)
            .is_err()
    );
    let session = agent.active(&a, 111)?;
    assert_eq!(session.summary(111).seq, 1);
    assert!(session.permit("alice", "bob", 80, 111).is_ok());
    assert!(session.permit("alice", "bob", 443, 111).is_err());
    assert!(session.permit("bob", "alice", 80, 111).is_err());
    assert!(session.permit("alice", "bob", 80, 170).is_err());
    assert!(agent.active(&a, 170).is_err());
    Ok(())
}

#[test]
fn replacing_snapshot_stops_existing_tunnel_and_survives_restart() -> Result<()> {
    let p = tempfile::tempdir()?;
    let path = p.path().join("agent.sqlite");
    let issuer = Issuer::create(&p.path().join("sign.key"))?;
    let mut db = Registry::memory()?;
    let t = now();
    let a = member(&mut db, "a", 2, t)?;
    member(&mut db, "b", 2, t)?;
    db.policy("a", "b", 80, true, t)?;
    let first = issuer.export(&mut db, "a", 90, t)?;
    let mut agent = Store::trust(&path, &a, "a", 2, &issuer.public())?;
    agent.apply(&a, &first, t)?;
    let session = agent.active(&a, t)?;
    let permit = session.permit("a", "b", 80, t)?;
    let mut endpoint = Endpoint::new(&a, &permit, true)?;
    assert!(!endpoint.request(&session, 50000, b"initial")?.is_empty());
    // The transport samples wall time. Reusing a timestamp from before a real send can simulate rollback.
    db.policy("a", "b", 80, false, now())?;
    let second = issuer.export(&mut db, "a", 90, now())?;
    let mut updater = Store::open(&path)?;
    assert_eq!(updater.apply(&a, &second, now())?.grants, 0);
    assert!(endpoint.request(&session, 50000, b"late").is_err());
    assert!(session.permit("a", "b", 80, now()).is_err());
    drop(updater);
    let mut reopened = Store::open(&path)?;
    assert!(reopened.apply(&a, &first, now()).is_err());
    assert!(reopened.apply(&a, &second, now()).is_err());
    assert_eq!(reopened.active(&a, now())?.summary(now()).grants, 0);
    db.policy("a", "b", 80, true, now())?;
    let renewed = issuer.export(&mut db, "a", 90, now())?;
    assert_eq!(reopened.apply(&a, &renewed, now())?.grants, 1);
    assert!(
        endpoint
            .request(&reopened.active(&a, now())?, 50000, b"stale")
            .is_err()
    );
    db.revoke("a", now())?;
    let tombstone = issuer.export(&mut db, "a", 90, now())?;
    assert_eq!(reopened.apply(&a, &tombstone, now())?.grants, 0);
    assert!(reopened.apply(&a, &renewed, now()).is_err());
    Ok(())
}

#[test]
fn lease_precedes_snapshot_expiry() -> Result<()> {
    let dir = tempfile::tempdir()?;
    let issuer = Issuer::create(&dir.path().join("sign.key"))?;
    let mut db = Registry::memory()?;
    let a = member(&mut db, "a", 2, 100)?;
    member(&mut db, "b", 2, 150)?;
    db.policy("a", "b", 9000, true, 160)?;
    let mut agent = Store::trust(&dir.path().join("state"), &a, "a", 2, &issuer.public())?;
    let token = issuer.export(&mut db, "a", 120, 390)?;
    agent.apply(&a, &token, 390)?;
    let session = agent.active(&a, 390)?;
    assert!(session.permit("a", "b", 9000, 399).is_ok());
    assert!(session.permit("a", "b", 9000, 400).is_err());
    assert_eq!(session.summary(400).grants, 0);
    Ok(())
}

fn cli(dir: &Path, args: &[&str]) -> Command {
    let mut child = Command::new(env!("CARGO_BIN_EXE_jobs-mesh"));
    child.current_dir(dir).args(args);
    child
}

fn run(dir: &Path, args: &[&str], stdin: &[u8]) -> Result<Vec<u8>> {
    let mut child = cli(dir, args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()?;
    child.stdin.take().unwrap().write_all(stdin)?;
    let result = child.wait_with_output()?;
    assert!(result.status.success(), "command failed: {}", args[0]);
    Ok(result.stdout)
}

#[test]
fn three_directories_without_controller_access() -> Result<()> {
    let control = tempfile::tempdir()?;
    let alice = tempfile::tempdir()?;
    let bob = tempfile::tempdir()?;
    let admin = control.path();
    let devices = [("alice", alice.path()), ("bob", bob.path())];
    let signer: Value = serde_json::from_slice(&run(admin, &["issuer-keygen", "admin.key"], &[])?)?;
    for (name, folder) in devices {
        run(folder, &["keygen", "self.key"], &[])?;
        run(
            folder,
            &[
                "trust",
                "state.sqlite",
                "self.key",
                "7",
                name,
                signer["signer"].as_str().unwrap(),
            ],
            &[],
        )?;
        let invite = run(admin, &["db", "control.sqlite", "invite", "7", name], &[])?;
        let proof = run(folder, &["prove", "self.key", name], &invite)?;
        run(admin, &["db", "control.sqlite", "enroll"], &proof)?;
        run(admin, &["db", "control.sqlite", "approve", name], &[])?;
        for op in ["publish", "approve-route", "install"] {
            run(admin, &["db", "control.sqlite", "route", name, op], &[])?;
        }
    }
    run(
        admin,
        &["db", "control.sqlite", "grant", "alice", "bob", "8123"],
        &[],
    )?;
    let export = |id: &str| {
        run(
            admin,
            &["db", "control.sqlite", "export", "admin.key", id, "120"],
            &[],
        )
    };
    let apply = ["device", "state.sqlite", "self.key", "apply"];
    for (name, folder) in devices {
        run(folder, &apply, &export(name)?)?;
        assert_eq!(fs::read_dir(folder)?.count(), 2);
        let db = rusqlite::Connection::open(folder.join("state.sqlite"))?;
        let count: i64 = db.query_row(
            "SELECT count(*) FROM sqlite_schema WHERE type='table' AND name!='trust'",
            [],
            |r| r.get(0),
        )?;
        assert_eq!(count, 0);
    }
    // Physically close and remove the temporary control directory before initiating the tunnel.
    run(admin, &["db", "control.sqlite", "revoke", "bob"], &[])?;
    let revoked = export("bob")?;
    let withdrawn = export("alice")?;
    control.close()?;
    let mut listener = cli(
        bob.path(),
        &[
            "device",
            "state.sqlite",
            "self.key",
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
    .stdout(Stdio::piped())
    .spawn()?;
    let mut ready = String::new();
    BufReader::new(listener.stderr.take().unwrap()).read_line(&mut ready)?;
    let port = ready.trim().strip_prefix("listening 127.0.0.1:").unwrap();
    let ping = [
        "device",
        "state.sqlite",
        "self.key",
        "ping",
        "alice",
        "bob",
        "8123",
        "127.0.0.1",
        "127.0.0.1",
        port,
    ];
    let reply = run(alice.path(), &ping, &[])?;
    let received = listener.wait_with_output()?;
    assert!(received.status.success());
    assert_eq!(reply, received.stdout);
    let result: Value = serde_json::from_slice(&reply)?;
    assert_eq!(
        result,
        serde_json::json!({"ok":true,"offline":true,"payload_bytes":32})
    );
    for (folder, replacement) in [(alice.path(), withdrawn), (bob.path(), revoked)] {
        let status: Value = serde_json::from_slice(&run(folder, &apply, &replacement)?)?;
        assert_eq!(status["grants"], 0);
        assert_eq!(status["seq"], 2);
    }
    assert!(!cli(alice.path(), &ping).output()?.status.success());
    Ok(())
}

#[test]
fn racing_imports_only_advance_the_device_counter() -> Result<()> {
    let dir = tempfile::tempdir()?;
    let path = dir.path().join("agent.sqlite");
    let keypath = dir.path().join("self.key");
    let issuer = Issuer::create(&dir.path().join("admin.key"))?;
    let mut db = Registry::memory()?;
    let keys = Keys::create(&keypath)?;
    db.native(2, "agent", &keys.public(), 100)?;
    db.approve("agent", 100)?;
    for op in ["publish", "approve-route", "install"] {
        db.route("agent", op, &[], 100)?;
    }
    member(&mut db, "peer", 2, 100)?;
    db.policy("agent", "peer", 9999, true, 100)?;
    let old = issuer.export(&mut db, "agent", 120, 100)?;
    db.revoke("peer", 100)?;
    let next = issuer.export(&mut db, "agent", 120, 100)?;
    Store::trust(&path, &keys, "agent", 2, &issuer.public())?;
    assert!(Registry::open(&path).is_err());
    let barrier = std::sync::Barrier::new(4);
    std::thread::scope(|s| {
        let mut jobs = vec![];
        for token in [&old, &next, &old, &next] {
            let gate = &barrier;
            let path = &path;
            let keypath = &keypath;
            jobs.push(s.spawn(move || {
                gate.wait();
                let mut store = Store::open(path).unwrap();
                let keys = Keys::load(keypath).unwrap();
                store.apply(&keys, token, 110).ok().map(|result| result.seq)
            }));
        }
        let values: Vec<_> = jobs.into_iter().filter_map(|j| j.join().unwrap()).collect();
        assert_eq!(values.iter().filter(|seq| **seq == 2).count(), 1);
        assert!(values.len() <= 2);
    });
    let store = Store::open(&path)?;
    let result = store.active(&keys, 111)?.summary(111);
    assert_eq!((result.seq, result.grants), (2, 0));
    Ok(())
}
