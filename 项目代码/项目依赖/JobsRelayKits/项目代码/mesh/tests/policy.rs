use anyhow::Result;
use jobs_mesh::{
    authority::{LEASE, Registry},
    device::Keys,
    headscale,
    paths::{Path, Sample, Selector},
};
use serde_json::json;
use std::{
    sync::{Arc, Barrier},
    thread,
};

fn route(c: &mut Registry, id: &str, t: i64) -> Result<()> {
    for op in ["publish", "approve-route", "install"] {
        c.route(id, op, &[], t)?;
    }
    Ok(())
}
fn member(c: &mut Registry, id: &str, t: i64) -> Result<Keys> {
    let k = Keys::new()?;
    let token = c.invite(7, id, t)?;
    c.enroll(&k.enroll(id, &token)?, t)?;
    c.approve(id, t)?;
    route(c, id, t)?;
    Ok(k)
}

#[test]
fn enrollment_and_lease_tombstones() -> Result<()> {
    let mut db = Registry::memory()?;
    let k = Keys::new()?;
    let token = db.invite(7, "pending", 1)?;
    let mut proof = k.enroll("pending", &token)?;
    proof.wireguard = Keys::new()?.public();
    assert!(db.enroll(&proof, 2).is_err());
    assert!(db.enroll(&k.enroll("pending", &token)?, 301).is_err());
    let challenge = db.invite(7, "pending", 301)?;
    let p = k.enroll("pending", &challenge)?;
    db.enroll(&p, 302)?;
    assert!(db.enroll(&p, 302).is_err());
    assert!(db.node("pending", 302).is_err());
    let ip = db.approve("pending", 302)?;
    assert!(db.route("pending", "install", &[], 302).is_err());
    db.route("pending", "publish", &[], 302)?;
    db.route("pending", "approve-route", &[], 302)?;
    assert!(
        db.route("pending", "install", &["10.90.7.0/24".parse()?], 302)
            .is_err()
    );
    db.route("pending", "install", &[], 302)?;
    assert_eq!(db.node("pending", 302)?.ip, ip);
    assert!(db.node("pending", 302 + LEASE).is_err());
    db.renew("pending", 602)?;
    assert_eq!(db.node("pending", 602)?.ip, ip);
    db.revoke("pending", 603)?;
    assert!(db.renew("pending", 604).is_err());
    assert!(db.native(7, "other", &k.public(), 604).is_err());
    member(&mut db, "other", 604)?;
    assert_ne!(db.node("other", 604)?.ip, ip);
    member(&mut db, "later", 1203)?;
    assert_eq!(db.node("later", 1203)?.ip, ip);
    Ok(())
}

#[test]
fn race_commit_and_external_revocation() -> Result<()> {
    let dir = tempfile::tempdir()?;
    let dbfile = dir.path().join("authority.sqlite");
    let mut db = Registry::open(&dbfile)?;
    let keys = Keys::new()?;
    let proof = Arc::new(keys.enroll("race", &db.invite(7, "race", 1)?)?);
    let barrier = Arc::new(Barrier::new(4));
    let tasks: Vec<_> = (0..4)
        .map(|_| {
            let p = proof.clone();
            let b = barrier.clone();
            let file = dbfile.clone();
            thread::spawn(move || {
                b.wait();
                let mut c = Registry::open(&file).unwrap();
                c.enroll(&p, 2).is_ok()
            })
        })
        .collect();
    assert_eq!(
        tasks
            .into_iter()
            .map(|t| t.join().unwrap() as usize)
            .sum::<usize>(),
        1
    );
    let first = db.approve("race", 3)?;
    route(&mut db, "race", 3)?;
    member(&mut db, "friend", 3)?;
    db.policy("race", "friend", 53, true, 4)?;
    let flow = db.permit("race", "friend", 53, 5)?;
    assert!(db.permit("friend", "race", 53, 5).is_err());
    let mut operator = Registry::open(&dbfile)?;
    operator.route("friend", "withdraw", &[], 6)?;
    assert!(db.check(&flow, 6).is_err());
    route(&mut operator, "friend", 7)?;
    assert!(db.permit("race", "friend", 53, 7).is_err());
    operator.policy("race", "friend", 53, true, 8)?;
    assert!(db.check(&flow, 8).is_err());
    let flow = db.permit("race", "friend", 53, 8)?;
    operator.rotate("race", &Keys::new()?.public(), 9)?;
    assert!(db.check(&flow, 9).is_err());
    assert!(operator.rotate("race", &keys.public(), 9).is_err());
    route(&mut operator, "race", 10)?;
    assert_eq!(db.node("race", 10)?.ip, first);
    operator.policy("race", "friend", 53, true, 10)?;
    let flow = db.permit("race", "friend", 53, 11)?;
    operator.revoke("race", 12)?;
    operator.revoke("race", 12)?;
    assert!(db.check(&flow, 12).is_err());
    drop(db);
    drop(operator);
    assert!(Registry::open(&dbfile)?.node("race", 12).is_err());
    Ok(())
}

#[test]
fn unique_address_exhaustion() -> Result<()> {
    let mut db = Registry::memory()?;
    for i in 1..=255 {
        let id = format!("node-{i}");
        db.native(2, &id, &Keys::new()?.public(), 1)?;
        let addr = db.approve(&id, 2);
        if i == 255 {
            assert!(addr.is_err())
        } else {
            assert_eq!(addr?.octets(), [10, 90, 2, i]);
        }
    }
    Ok(())
}

#[test]
fn unhealthy_or_disallowed_paths_never_win() {
    let mut select = Selector::default();
    let a = Sample {
        ms: 5,
        loss_per_mille: 0,
        jitter_ms: 0,
        age_ms: 0,
        allowed: true,
    };
    let b = Some(Sample { ms: 40, ..a });
    assert_eq!(select.update(0, None, b), Some(Path::Relay));
    for t in [0, 2000, 2100] {
        assert_eq!(select.update(t, Some(a), b), Some(Path::Relay));
    }
    assert_eq!(select.update(2200, Some(a), b), Some(Path::Direct));
    assert_eq!(
        select.update(
            2300,
            Some(Sample {
                allowed: false,
                ..a
            }),
            b
        ),
        Some(Path::Relay)
    );
    assert_eq!(
        select.update(2400, Some(Sample { age_ms: 3001, ..a }), None),
        None
    );
}

#[test]
fn headscale_inventory_is_not_permission() -> Result<()> {
    let key1 = format!("nodekey:{}", "1".repeat(64));
    let key2 = format!("nodekey:{}", "2".repeat(64));
    let mut state = json!({"captured":100,"nodes":[
       {"node_key":key1,"online":true,"ip_addresses":["100.64.0.1"]},
       {"nodeKey":key2,"online":true,"ipAddresses":["100.64.0.2"],"expiry":"2030-04-05T00:00:00Z"}
    ],"client":{"BackendState":"Running",
       "Self":{"PublicKey":key1,"Online":true,"TailscaleIPs":["100.64.0.1"]},
       "Peer":{"p":{"PublicKey":key2,"Online":true,"TailscaleIPs":["100.64.0.2"]}}
    }});
    let (local, remote) = ("100.64.0.1".parse()?, "100.64.0.2".parse()?);
    let pair = headscale::link(&state, local, remote, 101)?;
    assert_eq!(pair.peer, remote);
    assert!(headscale::link(&state, local, remote, 115).is_err());
    state["client"]["Peer"]["p"]["Expired"] = json!(true);
    assert!(headscale::link(&state, local, remote, 101).is_err());
    state["client"]["Peer"]["p"]["Expired"] = json!(false);
    state["nodes"][1]["online"] = json!(false);
    assert!(headscale::link(&state, local, remote, 101).is_err());
    state["nodes"][1]["online"] = json!(true);
    state["nodes"][1]["nodeKey"] = json!(key1);
    assert!(headscale::link(&state, local, remote, 101).is_err());
    Ok(())
}
#[test]
fn loopback_mesh() -> Result<()> {
    let v = jobs_mesh::example::run(100)?;
    assert_eq!(v["ok"], true);
    assert_eq!(v["echoes"], 100);
    Ok(())
}
