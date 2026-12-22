use super::*;
use crate::config::internet_peer;
use std::{fs, net::TcpListener};
use tokio::time::sleep;

fn fresh() -> Result<Config> {
    let mut c = Config::init(false)?;
    let ports: [TcpListener; 3] = [
        TcpListener::bind("127.0.0.1:0")?,
        TcpListener::bind("127.0.0.1:0")?,
        TcpListener::bind("127.0.0.1:0")?,
    ];
    c.port = ports[0].local_addr()?.port();
    c.api_port = ports[1].local_addr()?.port();
    c.tls_port = ports[2].local_addr()?.port();
    c.min_port = 37000;
    c.max_port = 39500;
    c.tls_name = None;
    c.cert = None;
    c.key = None;
    c.site_dir = None;
    c.subject_limit = 1;
    Ok(c)
}
#[test]
fn config_boundaries() -> Result<()> {
    let mut c = fresh()?;
    c.production = true;
    assert!(c.validate().is_err());
    c.production = false;
    c.issuer_token = c.observer_token.clone();
    assert!(c.validate().is_err());
    for ip in [
        "0.0.0.0",
        "127.0.0.1",
        "10.0.1.1",
        "100.64.0.1",
        "169.254.169.254",
        "192.168.0.1",
        "172.31.0.1",
        "224.0.0.2",
        "::",
        "::1",
        "fc00::a",
        "fe80::1",
        "::ffff:10.0.0.1",
        "ff00::1",
        "2001:db8::1",
    ] {
        assert!(!internet_peer(ip.parse()?), "{ip}");
    }
    Ok(())
}
async fn exercise(c: &Config) -> Result<()> {
    for _ in 0..100 {
        if api(c, "status", None).await.is_ok() {
            break;
        }
        sleep(Duration::from_millis(15)).await;
    }
    let mut observer = c.clone();
    observer.admin_token = c.observer_token.clone();
    let mut issuer = c.clone();
    issuer.admin_token = c.issuer_token.clone();
    assert!(api(&issuer, "status", None).await.is_err());
    assert!(api(&observer, "drain", Some(json!({}))).await.is_err());
    assert_eq!(api(&observer, "status", None).await?["role"], "observer");
    let direct = json!({"tenant":"a","session":"b","subject":"c","policy":"direct"});
    assert!(api(&observer, "ice", Some(direct.clone())).await.is_err());
    assert_eq!(
        api(&issuer, "ice", Some(direct)).await?["iceServers"],
        json!([])
    );
    assert!(api(
        c,
        "ice",
        Some(json!({"tenant":"a","subject":"b","session":"c","provider":"coturn"}))
    )
    .await
    .is_err());
    for m in ["udp", "tcp", "tls"] {
        check(c, m, 8, false).await?
    }
    let mut a = Peer::open(c, "udp", "one", "a", false).await?;
    let alien = Peer::open(c, "udp", "two", "c", false).await?;
    let mut b = Peer::open(c, "udp", "one", "b", false).await?;
    assert!(a.allow(alien.addr, false).await.is_err());
    assert!(a.allow(c.api(), false).await.is_err());
    assert!(Peer::open(c, "udp", "one", "a", false).await.is_err());
    a.allow(b.addr, true).await?;
    b.allow(a.addr, true).await?;
    api(c, "rotate", Some(json!({}))).await?;
    a.refresh(60).await?;
    api(c, "drain", Some(json!({}))).await?;
    assert!(Peer::open(c, "udp", "blocked", "a", false).await.is_err());
    a.link.send(channel(0x4001, b"live")).await?;
    assert_eq!(unpack(&b.link.read().await?).unwrap().1, b"live");
    let closed = api(c, "revoke", Some(json!({"tenant":"other","session":"one"}))).await?;
    assert_eq!(closed["closed"], 0);
    let closed = api(c, "revoke", Some(json!({"tenant":"probe","session":"one"}))).await?;
    assert_eq!(closed["closed"], 2);
    assert!(a.refresh(60).await.is_err());
    a.link.send(channel(0x4001, b"blocked")).await?;
    assert!(timeout(Duration::from_millis(150), b.link.read())
        .await
        .is_err());
    api(c, "resume", Some(json!({}))).await?;
    api(c, "revoke", Some(json!({"tenant":"probe","session":"two"}))).await?;
    let mut exp = Peer::open(c, "udp", "expire", "a", false).await?;
    exp.refresh(1).await?;
    sleep(Duration::from_millis(2100)).await;
    let result = api(c, "status", None).await?;
    assert_eq!(result["active"], 0);
    assert_eq!(result["stats"]["expired"], 1);
    assert_eq!(result["stats"]["quota_denied"], 1);
    assert_eq!(result["stats"]["denied_peers"], 2);
    assert_eq!(result["stats"]["revoked"], 3);
    check(c, "udp", 4, false).await?;
    Ok(())
}
#[tokio::test]
async fn transfer_limits_revocation_recovery_and_expiry() -> Result<()> {
    let mut cfg = fresh()?;
    let dir = std::env::temp_dir().join(token());
    let builder = &mut fs::DirBuilder::new();
    #[cfg(unix)]
    {
        use std::os::unix::fs::DirBuilderExt;
        builder.mode(0o700);
    }
    builder.create(&dir)?;
    let pair = rcgen::generate_simple_self_signed(vec!["relay.example.test".into()])?;
    cfg.tls_name = Some("relay.example.test".into());
    let cert = dir.join("test.pem");
    let key = dir.join("test.key");
    fs::write(&cert, pair.cert.pem())?;
    fs::write(&key, pair.signing_key.serialize_pem())?;
    cfg.cert = Some(cert.clone());
    cfg.key = Some(key.clone());
    assert!(cfg.urls("tls")?[0].starts_with("turns:relay.example.test:"));
    cfg.validate()?;
    let node = tokio::spawn(crate::server::serve(cfg.clone()));
    let ret = timeout(Duration::from_secs(20), exercise(&cfg)).await;
    node.abort();
    let _ = node.await;
    fs::remove_file(cert)?;
    fs::remove_file(key)?;
    fs::remove_dir(dir)?;
    ret?
}
#[test]
fn credential_scope_and_expiry() -> Result<()> {
    let mut state = crate::state::Core::new(fresh()?);
    let issue = || serde_json::from_value(json!({"tenant":"team","subject":"box","session":"s"}));
    let a = state.issue(issue()?)?;
    let b = state.issue(issue()?)?;
    assert_ne!(
        a["iceServers"][0]["username"],
        b["iceServers"][0]["username"]
    );
    state.expire(b["expires"].as_u64().unwrap());
    assert!(state.grants.is_empty());
    Ok(())
}

#[tokio::test]
#[ignore = "wall-clock 30 second credential expiry"]
async fn credential_deadline_stops_existing_flow() -> Result<()> {
    let mut cfg = fresh()?;
    cfg.ttl = 30;
    let node = tokio::spawn(crate::server::serve(cfg.clone()));
    for _ in 0..100 {
        if api(&cfg, "status", None).await.is_ok() {
            break;
        }
        sleep(Duration::from_millis(15)).await;
    }
    let mut pair = LoopbackPair::open(&cfg).await?;
    pair.pass(0, b"allowed").await?;
    sleep(Duration::from_secs(32)).await;
    let state = api(&cfg, "status", None).await?;
    assert_eq!(state["grants"], 0);
    assert_eq!(state["active"], 0);
    assert_eq!(state["stats"]["expired"], 2);
    assert!(timeout(Duration::from_millis(250), pair.pass(0, b"stale"))
        .await
        .is_err());
    assert!(timeout(Duration::from_secs(1), pair.peers[0].refresh(60))
        .await?
        .is_err());
    node.abort();
    let _ = node.await;
    Ok(())
}

#[tokio::test]
async fn ipv6_allocation() -> Result<()> {
    let mut cfg = fresh()?;
    cfg.relay_ip = "::1".parse()?;
    cfg.public_ip = cfg.relay_ip;
    cfg.validate()?;
    assert!(cfg.urls("udp")?[0].starts_with("turn:[::1]:"));
    let node = tokio::spawn(crate::server::serve(cfg.clone()));
    for _ in 0..100 {
        if api(&cfg, "status", None).await.is_ok() {
            break;
        }
        sleep(Duration::from_millis(15)).await;
    }
    for mode in ["udp", "tcp"] {
        check(&cfg, mode, 5, false).await?
    }
    node.abort();
    Ok(())
}

#[tokio::test]
async fn renewals_do_not_consume_new_connection_budget() -> Result<()> {
    let mut cfg = fresh()?;
    cfg.subject_limit = 4;
    let node = tokio::spawn(crate::server::serve(cfg.clone()));
    for _ in 0..100 {
        if api(&cfg, "status", None).await.is_ok() {
            break;
        }
        sleep(Duration::from_millis(15)).await;
    }
    let mut peers = Vec::new();
    for i in 0..24 {
        peers.push(Peer::open(&cfg, "tcp", &i.to_string(), "a", false).await?);
    }
    timeout(Duration::from_secs(20), async {
        for p in &mut peers {
            for _ in 0..45 {
                p.refresh(60).await?;
            }
        }
        let mut extra = Peer::open(&cfg, "udp", "new", "a", false).await?;
        extra.refresh(0).await?;
        for p in &mut peers {
            p.refresh(0).await?
        }
        anyhow::Ok(())
    })
    .await??;
    let state = api(&cfg, "status", None).await?;
    assert_eq!(state["stats"]["refreshes"], 1080);
    assert_eq!(state["stats"]["admission_limited"], 0);
    assert_eq!(state["active"], 0);
    node.abort();
    Ok(())
}

#[tokio::test]
async fn diagnostic_pair_is_one_use_scoped_and_revocable() -> Result<()> {
    let cfg = fresh()?;
    let node = tokio::spawn(crate::server::serve(cfg.clone()));
    for _ in 0..100 {
        if api(&cfg, "status", None).await.is_ok() {
            break;
        }
        sleep(Duration::from_millis(15)).await;
    }
    let req = json!({"transport":"tcp"});
    let mut issuer = cfg.clone();
    issuer.admin_token = cfg.issuer_token.clone();
    assert!(api(&issuer, "tickets", Some(req.clone())).await.is_err());
    assert!(api(
        &issuer,
        "ice",
        Some(json!({"tenant":"jr-diagnostic","subject":"A","session":"user"}))
    )
    .await
    .is_err());
    let pair = api(&cfg, "tickets", Some(req.clone())).await?;
    assert_eq!(api(&cfg, "status", None).await?["reserved"], 2);
    let ticket: crate::diagnostic::Ticket = serde_json::from_value(pair["tickets"][0].clone())?;
    let accept = async |mode: &'static str| {
        Peer::authenticate(
            Link::open(&cfg, mode).await?,
            cfg.listen(),
            ticket.username.clone(),
            ticket.credential.clone(),
        )
        .await
    };
    assert!(accept("udp").await.is_err());
    let mut endpoint = accept("tcp").await?;
    assert_eq!(endpoint.addr.port(), ticket.local_port);
    assert!(endpoint.allow(endpoint.addr, true).await.is_err());
    let other = Peer::open(&cfg, "tcp", "different", "b", false).await?;
    assert!(endpoint.allow(other.addr, true).await.is_err());
    endpoint.refresh(0).await?;
    assert!(accept("tcp").await.is_err());
    let finish = json!({"session":pair["session"]});
    assert!(api(&issuer, "finish", Some(finish.clone())).await.is_err());
    assert_eq!(
        api(&cfg, "finish", Some(finish.clone())).await?["bothDirectionsObserved"],
        false
    );
    assert!(api(&cfg, "finish", Some(finish)).await.is_err());
    let p = api(&cfg, "tickets", Some(req.clone())).await?;
    let t: crate::diagnostic::Ticket = serde_json::from_value(p["tickets"][0].clone())?;
    let mut peer = Peer::authenticate(
        Link::open(&cfg, "tcp").await?,
        cfg.listen(),
        t.username,
        t.credential,
    )
    .await?;
    assert_eq!(
        api(&cfg, "finish", Some(json!({"session":p["session"]}))).await?["closedAllocations"],
        1
    );
    assert!(peer.refresh(30).await.is_err());
    assert_eq!(api(&cfg, "status", None).await?["reserved"], 0);
    api(&cfg, "drain", Some(json!({}))).await?;
    assert!(api(&cfg, "tickets", Some(req)).await.is_err());
    node.abort();
    Ok(())
}

#[tokio::test]
async fn two_independent_witnesses_verify_both_directions() -> Result<()> {
    let cfg = fresh()?;
    let node = tokio::spawn(crate::server::serve(cfg.clone()));
    for _ in 0..100 {
        if api(&cfg, "status", None).await.is_ok() {
            break;
        }
        sleep(Duration::from_millis(15)).await;
    }
    for mode in ["tcp", "udp"] {
        let dir = std::env::temp_dir().join(token());
        witness::issue(&cfg, &dir, mode).await?;
        let a = dir.join("A.ticket");
        let b = dir.join("B.ticket");
        assert!(witness::execute(&a, None, true).await.is_err());
        assert!(witness::issue(&cfg, &dir, mode).await.is_err());
        for path in [&a, &b] {
            let data = fs::read_to_string(path)?;
            for key in [
                &cfg.admin_token,
                &cfg.observer_token,
                &cfg.issuer_token,
                &cfg.secret,
            ] {
                assert!(!data.contains(key));
            }
        }
        let (x, y) = timeout(Duration::from_secs(10), async {
            tokio::try_join!(
                witness::execute(&a, None, false),
                witness::execute(&b, None, false)
            )
        })
        .await??;
        assert_eq!(x["echoVerified"], true);
        assert_eq!(y["echoVerified"], true);
        let done = witness::finish(&cfg, &dir).await?;
        assert_eq!(done["bothDirectionsObserved"], true);
        assert_eq!(done["distinctSourceAddresses"], false);
        for (name, content) in [("A.json", &x), ("B.json", &y), ("finish.json", &done)] {
            fs::write(dir.join(name), serde_json::to_vec(content)?)?;
        }
        assert_eq!(witness::reconcile(&dir, false)?["receiptsMatch"], true);
        assert!(witness::reconcile(&dir, true).is_err());
        let mut wrong = x.clone();
        wrong["runId"] = json!("0".repeat(32));
        fs::write(dir.join("A.json"), serde_json::to_vec(&wrong)?)?;
        assert!(witness::reconcile(&dir, false).is_err());
        fs::remove_file(dir.join("B.json"))?;
        assert!(witness::reconcile(&dir, false).is_err());
        for path in [
            a,
            b,
            dir.join("controller.json"),
            dir.join("A.json"),
            dir.join("finish.json"),
        ] {
            fs::remove_file(path)?;
        }
        fs::remove_dir(dir)?;
    }
    let result = api(&cfg, "status", None).await?;
    for key in ["active", "reserved", "grants"] {
        assert_eq!(result[key], 0);
    }
    assert_eq!(result["stats"]["released"], 4);
    assert_eq!(result["stats"]["drops"], 0);
    node.abort();
    Ok(())
}

#[tokio::test]
async fn unused_reservations_expire_and_do_not_overbook() -> Result<()> {
    let mut cfg = fresh()?;
    cfg.capacity = 2;
    let mut state = crate::state::Core::new(cfg);
    let pair = state.create_pair("udp")?;
    assert_eq!(state.reserved(), 2);
    assert!(state.create_pair("udp").is_err());
    state.expire(pair["tickets"][0]["expires"].as_u64().unwrap());
    assert!(state.diagnostics.is_empty() && state.grants.is_empty());
    assert!(state.create_pair("udp").is_ok());
    Ok(())
}

#[test]
fn a_direct_session_requires_both_current_grants() -> Result<()> {
    let mut state = crate::state::Core::new(fresh()?);
    let request = |side: &str| {
        serde_json::from_value(
            json!({"tenant":"lab","session":"call","subject":side,"policy":"direct"}),
        )
    };
    let first = state.issue(request("A")?)?;
    assert!(!state.session_active("lab", "call", now()));
    state.issue(request("B")?)?;
    assert!(state.session_active("lab", "call", now()));
    assert!(!state.session_active("lab", "call", first["expires"].as_u64().unwrap()));
    assert!(!state.session_active("other", "call", now()));
    state.revoke("lab", "call");
    assert!(!state.session_active("lab", "call", now()));
    Ok(())
}

#[tokio::test]
async fn advertised_and_bound_addresses_can_differ_without_hairpin() -> Result<()> {
    // Simulate the forwarding branch exclusively on loopback. Configuration validation
    // must still reject this fixture for any real production deployment.
    let mut cfg = fresh()?;
    cfg.production = true;
    cfg.public_ip = "127.0.0.2".parse()?;
    assert!(cfg.validate().is_err());
    let node = tokio::spawn(crate::server::serve(cfg.clone()));
    for _ in 0..100 {
        if api(&cfg, "status", None).await.is_ok() {
            break;
        }
        sleep(Duration::from_millis(15)).await;
    }
    for mode in ["udp", "tcp"] {
        check(&cfg, mode, 2, false).await?;
    }
    let status = api(&cfg, "status", None).await?;
    assert_eq!(status["stats"]["allocated"], 4);
    assert_eq!(status["stats"]["released"], 4);
    assert_eq!(status["stats"]["drops"], 0);
    assert!(status["stats"]["from_peer"].as_u64().unwrap() > 0);
    assert_eq!(status["stats"]["from_peer"], status["stats"]["to_peer"]);
    node.abort();
    Ok(())
}
