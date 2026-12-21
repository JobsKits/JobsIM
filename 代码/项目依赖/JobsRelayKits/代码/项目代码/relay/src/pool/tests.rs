use super::quota::Admission;
use super::*;
use crate::{probe::api, server};
use tokio::task::JoinHandle;
use tokio::time::sleep;

fn limits(tenant_limit: usize, subject_limit: usize) -> Spec {
    Spec {
        id: token(),
        port: 7180,
        production: false,
        service_token: token(),
        observer_token: token(),
        nodes: Vec::new(),
        ttl: 300,
        tenant_limit,
        subject_limit,
    }
}

struct Scratch(PathBuf);
impl Scratch {
    fn new() -> Result<Self> {
        let dir = std::env::temp_dir().join(token());
        fs::create_dir(&dir)?;
        Ok(Self(dir))
    }
}
impl Drop for Scratch {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn lease(name: &str) -> Route {
    Route {
        tenant: "tenant".into(),
        generation: 1,
        subjects: ["one".into(), "two".into()],
        lease: token(),
        node: name.into(),
        instance: token(),
        transport: "udp".into(),
        expires: now() + 60,
        deadline: Instant::now() + Duration::from_secs(60),
    }
}

#[test]
fn durable_switch_claims_and_retry_backoff() -> Result<()> {
    let dir = Scratch::new()?;
    let file = dir.0.join("leases.sqlite");
    let a = lease("n1");
    let b = lease("n2");
    let id = token();
    let db = Journal::open(&file, "alpha")?;
    let spec = limits(2, 1);
    assert_eq!(db.stage(&id, &a, true, &spec)?, Admission::Allowed);
    db.activate(&id, &a.lease, a.expires)?;
    assert_eq!(db.stage(&id, &b, false, &spec)?, Admission::Allowed);
    assert_eq!(db.count(None)?, 1);
    assert!(db.due(None, now())?.is_empty());
    db.activate(&id, &b.lease, b.expires)?;
    let at = now();
    let batch = db.due(Some(&id), at)?;
    assert_eq!(batch.len(), 1);
    assert_eq!(batch[0].lease, a.lease);
    assert!(db.due(None, at + 1)?.is_empty());
    assert_eq!(db.due(None, at + 2)?.len(), 1);
    assert!(db.due(None, at + 5)?.is_empty());
    drop(db);
    assert!(Journal::open(&file, "beta").is_err());
    let db = Journal::open(&file, "alpha")?;
    assert!(!db.claim(&id, a.expires)?);
    assert_eq!(db.due(Some(&id), at)?.len(), 2);
    db.completed(&b.lease)?;
    assert_eq!(db.count(None)?, 1);
    db.sweep(a.expires)?;
    assert_eq!(db.count(None)?, 0);
    assert!(!db.claim(&id, a.expires + 10)?);
    db.sweep(a.expires + 300)?;
    assert!(db.claim(&id, a.expires + 400)?);
    Ok(())
}
#[cfg(unix)]
#[test]
fn rejects_symlink_and_shared_journal() -> Result<()> {
    use std::os::unix::fs::{symlink, PermissionsExt};
    let dir = Scratch::new()?;
    let file = dir.0.join("file");
    let leaf = dir.0.join("alias");
    drop(Journal::open(&file, "alpha")?);
    symlink(&file, &leaf)?;
    assert!(Journal::open(&leaf, "alpha").is_err());
    fs::set_permissions(&file, fs::Permissions::from_mode(0o644))?;
    assert!(Journal::open(&file, "alpha").is_err());
    Ok(())
}
struct Lab {
    dir: Scratch,
    cfg: Vec<Config>,
    spec: Spec,
    nodes: Vec<JoinHandle<Result<()>>>,
    pool: JoinHandle<Result<()>>,
}
impl Drop for Lab {
    fn drop(&mut self) {
        for t in &self.nodes {
            t.abort();
        }
        self.pool.abort();
    }
}
async fn start_node(cfg: &Config) -> Result<JoinHandle<Result<()>>> {
    let t = tokio::spawn(server::serve(cfg.clone()));
    for _ in 0..100 {
        if !t.is_finished() && api(cfg, "status", None).await.is_ok() {
            return Ok(t);
        }
        sleep(Duration::from_millis(10)).await;
    }
    t.abort();
    anyhow::bail!("node unavailable")
}
fn spawn_pool(root: &Path) -> JoinHandle<Result<()>> {
    let path = root.join("pool.json");
    tokio::spawn(async move { serve(&path, false).await })
}
impl Lab {
    async fn new() -> Result<Self> {
        Self::with_nodes(2).await
    }
    async fn with_nodes(n: usize) -> Result<Self> {
        Self::configured(n, None).await
    }
    async fn configured(n: usize, limits: Option<(usize, usize)>) -> Result<Self> {
        let dir = Scratch::new()?;
        let sockets: Vec<_> = (0..(n * 3 + 1))
            .map(|_| std::net::TcpListener::bind("127.0.0.1:0"))
            .collect::<std::io::Result<_>>()?;
        let port = |i: usize| sockets[i].local_addr().unwrap().port();
        let mut cfg = (0..n)
            .map(|_| Config::init(false))
            .collect::<Result<Vec<_>>>()?;
        let mut files = Vec::new();
        for (i, c) in cfg.iter_mut().enumerate() {
            c.api_port = port(i * 3);
            c.port = port(i * 3 + 1);
            c.tls_port = port(i * 3 + 2);
            c.cert = None;
            c.key = None;
            c.site_dir = None;
            c.tls_name = None;
            c.capacity = 4;
            c.tenant_limit = 3;
            c.subject_limit = 1;
            let file = dir.0.join(format!("n{i}.json"));
            c.save_new(&file)?;
            files.push(file);
        }
        let path = dir.0.join("pool.json");
        assert!(init(
            &path,
            port(3 * n),
            &[files[0].clone(), files[0].clone()],
            false
        )
        .is_err());
        assert!(init(&path, port(3 * n), &files, true).is_err());
        assert!(init(&path, port(0), &files, false).is_err());
        init(&path, port(3 * n), &files, false)?;
        let contents = fs::read_to_string(&path)?;
        assert!(!contents.contains(&cfg[0].admin_token) && !contents.contains(&cfg[1].secret));
        let mut spec: Spec = serde_json::from_str(&contents)?;
        if let Some((tenant, subject)) = limits {
            spec.tenant_limit = tenant;
            spec.subject_limit = subject;
            spec.validate()?;
            fs::write(&path, serde_json::to_vec(&spec)?)?;
        }
        drop(sockets);
        let mut nodes = Vec::new();
        for c in &cfg {
            nodes.push(start_node(c).await?);
        }
        let pool = spawn_pool(&dir.0);
        let lab = Self {
            dir,
            cfg,
            spec,
            nodes,
            pool,
        };
        lab.ready().await?;
        Ok(lab)
    }
    async fn ready(&self) -> Result<()> {
        for _ in 0..100 {
            if !self.pool.is_finished() && self.get().await.is_ok() {
                return Ok(());
            }
            sleep(Duration::from_millis(15)).await;
        }
        anyhow::bail!("pool unavailable")
    }
    async fn get(&self) -> Result<Value> {
        local_api(self.spec.port, &self.spec.observer_token, "status", None).await
    }
    async fn post(&self, path: &str, v: Value) -> Result<Value> {
        local_api(self.spec.port, &self.spec.service_token, path, Some(v)).await
    }
    async fn start(&self, id: &str) -> Result<Value> {
        self.post(
            "start",
            json!({"tenant":"t","session":id,"transport":"udp","subjects":["x","y"]}),
        )
        .await
    }
    async fn switch(&self, id: &str, generation: u32) -> Result<Value> {
        self.post(
            "switch",
            json!({"tenant":"t","session":id,"generation":generation}),
        )
        .await
    }
}
fn key(id: &str) -> Value {
    json!({"tenant":"t","session":id})
}

#[tokio::test]
async fn competing_issuance_switch_revoke_and_role_isolation() -> Result<()> {
    let lab = Lab::new().await?;
    assert!(local_api(
        lab.spec.port,
        &lab.spec.observer_token,
        "revoke",
        Some(key("one"))
    )
    .await
    .is_err());
    let (a, b) = tokio::join!(lab.start("one"), lab.start("one"));
    assert_ne!(a.is_ok(), b.is_ok());
    let first = a.or(b)?;
    assert_eq!(first["node"], "n1");
    assert_eq!(lab.get().await?["nodes"][0]["name"], "n2");
    assert_eq!(api(&lab.cfg[0], "status", None).await?["reserved"], 2);
    assert_eq!(
        lab.post("session", json!({"tenant":"other","session":"one"}))
            .await?["active"],
        false
    );
    let (a, b) = tokio::join!(lab.switch("one", 1), lab.switch("one", 1));
    assert_ne!(a.is_ok(), b.is_ok());
    let second = a.or(b)?;
    assert_eq!(second["node"], "n2");
    assert_eq!(second["generation"], 2);
    assert_eq!(second["expires"], first["expires"]);
    assert_eq!(api(&lab.cfg[0], "status", None).await?["grants"], 0);
    assert!(lab.switch("one", 1).await.is_err());
    lab.switch("one", 2).await?;
    lab.switch("one", 3).await?;
    assert!(lab.switch("one", 4).await.is_err());
    lab.post("revoke", key("one")).await?;
    assert!(lab.start("one").await.is_err());
    lab.post("revoke", key("two")).await?;
    assert!(lab.start("two").await.is_err());
    assert_eq!(lab.get().await?["sessions"], 0);
    assert_eq!(lab.get().await?["pending"], 0);
    Ok(())
}
#[tokio::test]
async fn restart_abandons_active_and_never_reissues() -> Result<()> {
    let mut lab = Lab::new().await?;
    lab.start("one").await?;
    lab.pool.abort();
    let _ = (&mut lab.pool).await;
    assert_eq!(api(&lab.cfg[0], "status", None).await?["grants"], 2);
    lab.pool = spawn_pool(&lab.dir.0);
    lab.ready().await?;
    assert_eq!(lab.post("session", key("one")).await?["active"], false);
    assert!(lab.start("one").await.is_err());
    assert!(lab.switch("one", 1).await.is_err());
    assert_eq!(api(&lab.cfg[0], "status", None).await?["reserved"], 0);
    assert_eq!(lab.get().await?["pending"], 0);
    Ok(())
}
#[tokio::test]
async fn drain_no_standby_node_reboot_and_recovery() -> Result<()> {
    let mut lab = Lab::new().await?;
    api(&lab.cfg[0], "drain", Some(json!({}))).await?;
    assert_eq!(lab.start("one").await?["node"], "n2");
    assert!(lab.switch("one", 1).await.is_err());
    assert_eq!(lab.post("session", key("one")).await?["available"], true);
    lab.nodes[1].abort();
    let _ = (&mut lab.nodes[1]).await;
    assert_eq!(lab.post("session", key("one")).await?["available"], false);
    lab.nodes[1] = start_node(&lab.cfg[1]).await?;
    assert_eq!(lab.post("session", key("one")).await?["available"], false);
    api(&lab.cfg[0], "resume", Some(json!({}))).await?;
    assert_eq!(lab.switch("one", 1).await?["node"], "n1");
    lab.post("revoke", key("one")).await?;
    Ok(())
}
#[tokio::test]
async fn pair_rolls_back_failed_second_seat_and_blocks_late_issuance() -> Result<()> {
    let lab = Lab::new().await?;
    let c = &lab.cfg[0];
    let state = api(c, "status", None).await?;
    let make = |sid: &str| {
        json!({"session":sid,"tenant":"t","instance":state["instance"],"accept_until":now()+5,
        "subjects":["alice","bob"],"transport":"udp","expires":now()+60})
    };
    api(c, "lease", Some(make("one"))).await?;
    let mut next = make("two");
    next["subjects"] = json!(["charlie", "dan"]);
    assert!(api(c, "lease", Some(next)).await.is_err());
    let s = api(c, "status", None).await?;
    assert_eq!(s["grants"], 2);
    assert_eq!(s["reserved"], 2);
    api(
        c,
        "revoke",
        Some(json!({"tenant":"t","session":"one","cancel_lease":true})),
    )
    .await?;
    assert!(api(c, "lease", Some(make("one"))).await.is_err());
    let mut stale = make("three");
    stale["accept_until"] = json!(now() - 1);
    assert!(api(c, "lease", Some(stale)).await.is_err());
    assert_eq!(api(c, "status", None).await?["reserved"], 0);
    Ok(())
}
#[tokio::test]
async fn no_dispatch_can_retry_but_revocation_remains_final() -> Result<()> {
    let lab = Lab::new().await?;
    for cfg in &lab.cfg {
        api(cfg, "drain", Some(json!({}))).await?;
    }
    assert!(lab.start("retry").await.is_err());
    lab.post("revoke", key("stopped")).await?;
    api(&lab.cfg[1], "resume", Some(json!({}))).await?;
    assert!(lab.start("stopped").await.is_err());
    assert_eq!(lab.start("retry").await?["node"], "n2");
    lab.post("revoke", key("retry")).await?;
    Ok(())
}
#[tokio::test]
async fn fourth_candidate_may_still_admit_the_pair() -> Result<()> {
    let lab = Lab::with_nodes(4).await?;
    for (i, c) in lab.cfg.iter().enumerate() {
        let state = api(c, "status", None).await?;
        let body = json!({"session":"preexisting","tenant":if i<3{"t"}else{"other"},"instance":state["instance"],
            "accept_until":now()+5,"expires":now()+60,"transport":"udp","subjects":["x","y"]});
        api(c, "lease", Some(body)).await?;
    }
    assert_eq!(lab.start("four").await?["node"], "n4");
    lab.post("revoke", key("four")).await?;
    for c in &lab.cfg {
        assert_eq!(api(c, "status", None).await?["reserved"], 2);
    }
    Ok(())
}
#[tokio::test]
async fn bind_capacity_and_partial_port_exhaustion() -> Result<()> {
    let mut c = Config::init(false)?;
    let held = std::net::UdpSocket::bind("127.0.0.1:0")?;
    let port = held.local_addr()?.port();
    c.min_port = port - 1;
    c.max_port = port;
    c.capacity = 512;
    c.cert = None;
    c.key = None;
    c.tls_name = None;
    c.site_dir = None;
    let sockets: Vec<_> = (0..3)
        .map(|_| std::net::TcpListener::bind("127.0.0.1:0"))
        .collect::<std::io::Result<_>>()?;
    c.api_port = sockets[0].local_addr()?.port();
    c.port = sockets[1].local_addr()?.port();
    c.tls_port = sockets[2].local_addr()?.port();
    drop(sockets);
    assert_eq!(c.effective_capacity(), 2);
    let task = start_node(&c).await?;
    let state = api(&c, "status", None).await?;
    assert_eq!(state["capacity"], 2);
    let body = || {
        json!({"session":"pair","tenant":"t","instance":state["instance"],
        "accept_until":now()+5,"expires":now()+60,"transport":"udp","subjects":["x","y"]})
    };
    assert!(api(&c, "lease", Some(body())).await.is_err());
    assert_eq!(api(&c, "status", None).await?["grants"], 0);
    drop(held);
    api(&c, "lease", Some(body())).await?;
    assert_eq!(api(&c, "status", None).await?["reserved"], 2);
    assert!(std::net::UdpSocket::bind(("127.0.0.1", port)).is_err());
    api(&c, "revoke", Some(json!({"tenant":"t","session":"pair"}))).await?;
    let _available = std::net::UdpSocket::bind(("127.0.0.1", port))?;
    task.abort();
    Ok(())
}
#[tokio::test]
async fn abort_listener_closes_existing_stream() -> Result<()> {
    use tokio::io::AsyncReadExt;
    let mut lab = Lab::new().await?;
    let mut socket = tokio::net::TcpStream::connect(lab.cfg[0].listen()).await?;
    sleep(Duration::from_millis(30)).await;
    lab.nodes[0].abort();
    let _ = (&mut lab.nodes[0]).await;
    let mut b = [0u8; 1];
    let read = timeout(Duration::from_secs(1), socket.read(&mut b)).await?;
    assert!(matches!(read, Ok(0) | Err(_)));
    Ok(())
}

#[test]
fn incomplete_revocations_never_release_capacity() {
    assert_eq!(
        cancellation_ack(&json!({"closed":0,"externalMayRemain":0})),
        Some(0)
    );
    assert_eq!(
        cancellation_ack(&json!({"closed":2,"externalMayRemain":0,"cancelled":true})),
        Some(2)
    );
    for response in [
        json!({}),
        json!({"closed":0}),
        json!({"externalMayRemain":0}),
        json!({"closed":-1,"externalMayRemain":0}),
        json!({"closed":0,"externalMayRemain":1}),
        json!({"closed":1,"externalMayRemain":0,"cancelled":false}),
        json!({"closed":0,"externalMayRemain":0,"cancelled":null}),
        json!({"closed":0,"externalMayRemain":0,"cancelled":1}),
    ] {
        assert!(cancellation_ack(&response).is_none());
    }
}

#[test]
fn subject_charges_bind_both_sides_and_expire_without_ack() -> Result<()> {
    let dir = Scratch::new()?;
    let file = dir.0.join("leases.sqlite");
    let spec = limits(8, 1);
    let db = Journal::open(&file, "scope")?;
    let first = lease("n1");
    assert_eq!(
        db.stage("original", &first, true, &spec)?,
        Admission::Allowed
    );
    db.activate("original", &first.lease, first.expires)?;
    let mut other = lease("n2");
    other.subjects = ["other".into(), "one".into()];
    assert_eq!(
        db.stage("blocked", &other, true, &spec)?,
        Admission::Subject
    );
    assert!(!db.used("blocked")?);
    assert!(db.stage("original", &other, false, &spec).is_err());
    other.tenant = "separate".into();
    assert_eq!(
        db.stage("independent", &other, true, &spec)?,
        Admission::Allowed
    );
    assert!(db.completed(&other.lease)?);
    assert!(!db.completed(&other.lease)?);
    let mut second = lease("n2");
    second.expires = first.expires;
    assert_eq!(
        db.stage("original", &second, false, &spec)?,
        Admission::Allowed
    );
    db.activate("original", &second.lease, first.expires - 5)?;
    assert_eq!(db.quota_status(&spec)?["chargedSeats"], 2);
    db.retire("original")?;
    assert!(db.completed(&second.lease)?);
    let report = db.revocation("original", 0)?;
    assert_eq!(report["confirmed"], false);
    assert_eq!(report["state"], "pending");
    assert_eq!(report["pending"], 1);
    assert_eq!(report["acknowledged"], 1);
    drop(db);
    let db = Journal::open(&file, "scope")?;
    db.sweep(first.expires - 1)?;
    assert_eq!(db.quota_status(&spec)?["chargedSeats"], 2);
    assert_eq!(
        db.stage("blocked", &lease("n2"), true, &spec)?,
        Admission::Subject
    );
    db.sweep(first.expires)?;
    let report = db.revocation("original", 0)?;
    assert_eq!(report["pending"], 0);
    assert_eq!(report["state"], "expired");
    assert_eq!(report["confirmed"], false);
    assert_eq!(report["expiredWithoutAck"], 1);
    assert!(!db.completed(&first.lease)?);
    assert_eq!(db.quota_status(&spec)?["chargedSeats"], 0);
    assert_eq!(
        db.stage("blocked", &lease("n2"), true, &spec)?,
        Admission::Allowed
    );
    db.sweep(first.expires + 301)?;
    assert_eq!(db.quota_status(&spec)?["chargedSeats"], 0);
    assert_eq!(db.quota_status(&spec)?["expiredWithoutAck"], 0);
    Ok(())
}

#[test]
fn legacy_assignments_remain_charged_until_the_last_copy_closes() -> Result<()> {
    let dir = Scratch::new()?;
    let file = dir.0.join("leases.sqlite");
    let spec = limits(8, 1);
    let db = Journal::open(&file, "scope")?;
    assert!(db.claim("old", now() + 30)?);
    // Simulate the previous journal format without subject metadata.
    db.db()?.execute_batch(
        "DROP TRIGGER release_last; DROP TABLE charges;
        DROP TRIGGER forget_outcome; DROP TABLE outcomes;
        INSERT INTO assignments(lease,id,node,tenant,until_at) VALUES
        ('old-1','old','n1','tenant',unixepoch()+30),
        ('old-2','old','n2','tenant',unixepoch()+30);",
    )?;
    drop(db);
    let db = Journal::open(&file, "scope")?;
    let summary = db.quota_status(&spec)?;
    assert_eq!(summary["legacySessions"], 1);
    assert_eq!(summary["chargedSeats"], 2);
    assert!(db.completed("old-1")?);
    assert_eq!(
        db.stage("retry", &lease("n3"), true, &spec)?,
        Admission::Subject
    );
    let mut unrelated = lease("n3");
    unrelated.tenant = "other".into();
    assert_eq!(
        db.stage("other", &unrelated, true, &spec)?,
        Admission::Allowed
    );
    assert!(db.completed("old-2")?);
    assert_eq!(db.quota_status(&spec)?["legacySessions"], 0);
    assert_eq!(
        db.stage("retry", &lease("n3"), true, &spec)?,
        Admission::Allowed
    );
    Ok(())
}

#[tokio::test]
async fn pool_quota_race_switch_and_retry_across_nodes() -> Result<()> {
    let lab = Lab::new().await?;
    assert_eq!(lab.spec.tenant_limit, 3);
    assert_eq!(lab.spec.subject_limit, 1);
    let mut old = serde_json::to_value(&lab.spec)?;
    old.as_object_mut().unwrap().remove("tenant_limit");
    old.as_object_mut().unwrap().remove("subject_limit");
    let prior: Spec = serde_json::from_value(old)?;
    prior.validate()?;
    assert_eq!((prior.tenant_limit, prior.subject_limit), (128, 8));
    assert_eq!(prior.identity(), lab.spec.identity());
    let mut jobs = JoinSet::new();
    for index in 0..16 {
        let token = lab.spec.service_token.clone();
        let port = lab.spec.port;
        jobs.spawn(async move {
            let id = format!("request-{index}");
            let body = json!({"tenant":"t","session":id,"transport":"udp",
                "subjects":[format!("device-a-{index}"),format!("device-b-{index}")]});
            (
                id,
                local_api(port, &token, "start", Some(body)).await.is_ok(),
            )
        });
    }
    let mut accepted = Vec::new();
    let mut refused = Vec::new();
    while let Some(job) = jobs.join_next().await {
        let (id, ok) = job?;
        if ok {
            accepted.push(id);
        } else {
            refused.push(id);
        }
    }
    assert_eq!(accepted.len(), 1);
    let status = lab.get().await?;
    assert_eq!(status["quota"]["chargedSeats"], 2);
    assert_eq!(status["quota"]["tenantDenied"], 15);
    assert!(!status.to_string().contains("device-"));
    let id = &accepted[0];
    let switched = lab.switch(id, 1).await?;
    assert_eq!(switched["generation"], 2);
    assert_eq!(lab.get().await?["quota"]["chargedSessions"], 1);
    let done = lab.post("revoke", key(id)).await?;
    assert_eq!(done["state"], "confirmed");
    assert_eq!(done["confirmed"], true);
    assert_eq!(done["acknowledged"], 2);
    assert_eq!(lab.get().await?["quota"]["chargedSeats"], 0);
    lab.start(&refused[0]).await?;
    lab.post("revoke", key(&refused[0])).await?;
    let fence = lab.post("revoke", key("not-started")).await?;
    assert_eq!(fence["state"], "blocked");
    assert_eq!(fence["confirmed"], false);
    Ok(())
}

#[tokio::test]
async fn unreachable_old_node_stays_charged_through_restart_and_recovery() -> Result<()> {
    let mut lab = Lab::new().await?;
    assert_eq!(lab.start("old").await?["node"], "n1");
    lab.nodes[0].abort();
    let _ = (&mut lab.nodes[0]).await;
    let switched = lab.switch("old", 1).await?;
    assert_eq!(switched["node"], "n2");
    assert_eq!(switched["pending"], 1);
    assert_eq!(lab.get().await?["quota"]["chargedSeats"], 2);
    let cancel = lab.post("revoke", key("old")).await?;
    assert_eq!(cancel["confirmed"], false);
    assert_eq!(cancel["pending"], 1);
    assert_eq!(cancel["acknowledged"], 1);
    assert_eq!(api(&lab.cfg[1], "status", None).await?["reserved"], 0);
    lab.pool.abort();
    let _ = (&mut lab.pool).await;
    lab.pool = spawn_pool(&lab.dir.0);
    lab.ready().await?;
    let summary = lab.get().await?;
    assert_eq!(summary["sessions"], 0);
    assert_eq!(summary["quota"]["chargedSeats"], 2);
    assert_eq!(summary["quota"]["unsettledSessions"], 1);
    assert!(lab.start("next").await.is_err());
    lab.nodes[0] = start_node(&lab.cfg[0]).await?;
    timeout(Duration::from_secs(9), async {
        loop {
            if lab
                .get()
                .await
                .is_ok_and(|v| v["quota"]["chargedSeats"] == 0)
            {
                break;
            }
            sleep(Duration::from_millis(100)).await;
        }
    })
    .await?;
    let done = lab.post("revoke", key("old")).await?;
    assert_eq!(done["confirmed"], true);
    assert_eq!(done["acknowledged"], 2);
    lab.start("next").await?;
    lab.post("revoke", key("next")).await?;
    Ok(())
}

#[tokio::test]
async fn same_subject_on_the_opposite_side_is_not_a_new_device() -> Result<()> {
    let lab = Lab::configured(2, Some((8, 1))).await?;
    let participant = "private-device-8";
    let first =
        json!({"tenant":"t","session":"one","subjects":[participant,"viewer"],"transport":"udp"});
    let second =
        json!({"tenant":"t","session":"two","subjects":["another",participant],"transport":"tcp"});
    assert_eq!(lab.post("start", first).await?["node"], "n1");
    assert!(lab.post("start", second.clone()).await.is_err());
    assert_eq!(api(&lab.cfg[1], "status", None).await?["reserved"], 0);
    let summary = lab.get().await?;
    assert_eq!(summary["quota"]["tenantLimit"], 8);
    assert_eq!(summary["quota"]["subjectLimit"], 1);
    assert_eq!(summary["quota"]["subjectDenied"], 1);
    assert_eq!(summary["quota"]["tenantDenied"], 0);
    assert!(!summary.to_string().contains(participant));
    let mut independent = second.clone();
    independent["tenant"] = json!("other");
    assert_eq!(lab.post("start", independent).await?["node"], "n2");
    assert_eq!(lab.get().await?["quota"]["chargedSeats"], 4);
    lab.post("revoke", key("one")).await?;
    lab.post("start", second).await?;
    lab.post("revoke", key("two")).await?;
    lab.post("revoke", json!({"tenant":"other","session":"two"}))
        .await?;
    assert_eq!(lab.get().await?["quota"]["chargedSeats"], 0);
    Ok(())
}

#[tokio::test]
async fn delegated_identity_cannot_manage_another_tenant_or_observe_the_pool() -> Result<()> {
    let lab = Lab::new().await?;
    let grant = lab
        .post("tenant-grant", json!({"tenant":"t","seconds":40}))
        .await?;
    let secret = grant["token"].as_str().unwrap();
    let call = |method: &'static str, body| local_api(lab.spec.port, secret, method, Some(body));
    let body = json!({"tenant":"t","session":"s","transport":"udp","subjects":["x","y"]});
    let mut foreign = body.clone();
    foreign["tenant"] = json!("b");
    let other = lab.post("start", foreign.clone()).await?;
    assert!(call("start", foreign).await.is_err());
    assert!(local_api(lab.spec.port, secret, "status", None)
        .await
        .is_err());
    for action in ["session", "revoke", "switch", "tenant-grant", "tenant-stop"] {
        let mut request = json!({"tenant":"b","session":"s"});
        match action {
            "switch" => request["generation"] = json!(1),
            "tenant-grant" => request = json!({"tenant":"b","seconds":200}),
            "tenant-stop" => request = json!({"tenant":"b"}),
            _ => {}
        }
        assert!(call(action, request).await.is_err());
    }
    let first = call("start", body).await?;
    assert_eq!(first["expires"], grant["expires"]);
    assert_eq!(call("session", key("s")).await?["active"], true);
    let next = call("switch", json!({"tenant":"t","session":"s","generation":1})).await?;
    assert_eq!(next["expires"], grant["expires"]);
    let stopped = lab.post("tenant-stop", json!({"tenant":"t"})).await?;
    assert_eq!(stopped["retiredSessions"], 1);
    assert_eq!(stopped["pending"], 0);
    assert!(call("session", key("s")).await.is_err());
    let unaffected = lab
        .post("session", json!({"tenant":"b","session":"s"}))
        .await?;
    assert_eq!(unaffected["node"], other["node"]);
    assert_eq!(unaffected["available"], true);
    lab.post("revoke", json!({"tenant":"b","session":"s"}))
        .await?;
    Ok(())
}
#[tokio::test]
async fn tenant_file_omits_operator_keys_and_expires_on_restart() -> Result<()> {
    let mut lab = Lab::new().await?;
    let cfg = lab.dir.0.join("pool.json");
    let out = lab.dir.0.join("consumer.json");
    assert!(manage(&cfg, true, "t", Some(&out), 120).await.is_err());
    assert!(manage(&cfg, false, "t", Some(&out), 1).await.is_err());
    let summary = manage(&cfg, false, "t", Some(&out), 180).await?;
    assert!(summary.get("token").is_none());
    assert!(manage(&cfg, false, "t", Some(&out), 180).await.is_err());
    private_file(&out)?;
    let public = fs::read_to_string(&out)?;
    assert!(!public.contains(&lab.spec.service_token));
    assert!(!public.contains(&lab.spec.nodes[0].issuer_token));
    let record: Value = serde_json::from_str(&public)?;
    let secret = record["token"].as_str().unwrap();
    assert_eq!(
        local_api(lab.spec.port, secret, "session", Some(key("sample"))).await?["active"],
        false
    );
    assert!(lab
        .post("tenant-grant", json!({"tenant":"t","seconds":180}))
        .await
        .is_err());
    lab.pool.abort();
    let _ = (&mut lab.pool).await;
    lab.pool = spawn_pool(&lab.dir.0);
    lab.ready().await?;
    assert!(
        local_api(lab.spec.port, secret, "session", Some(key("sample")))
            .await
            .is_err()
    );
    let stop = manage(&cfg, false, "t", None, 0).await?;
    assert_eq!(stop["keyRemoved"], false);
    Ok(())
}
#[tokio::test]
async fn concurrent_stop_does_not_leave_a_live_tenant_session() -> Result<()> {
    let lab = Lab::new().await?;
    let grant = lab
        .post("tenant-grant", json!({"tenant":"t","seconds":30}))
        .await?;
    let secret = grant["token"].as_str().unwrap();
    let start = local_api(
        lab.spec.port,
        secret,
        "start",
        Some(json!({"tenant":"t","session":"busy","transport":"udp"})),
    );
    let stop = lab.post("tenant-stop", json!({"tenant":"t"}));
    let (issued, closed) = tokio::join!(start, stop);
    let closed = closed?;
    assert_eq!(closed["keyRemoved"], true);
    assert_eq!(closed["retiredSessions"], u64::from(issued.is_ok()));
    assert_eq!(lab.get().await?["quota"]["chargedSeats"], 0);
    assert_eq!(lab.get().await?["sessions"], 0);
    for c in &lab.cfg {
        assert_eq!(api(c, "status", None).await?["reserved"], 0);
    }
    Ok(())
}

#[tokio::test]
#[ignore = "waits for real tenant and node clocks"]
async fn tenant_deadline_releases_pool_and_node_without_operator() -> Result<()> {
    let lab = Lab::new().await?;
    let grant = lab
        .post("tenant-grant", json!({"tenant":"t","seconds":30}))
        .await?;
    let secret = grant["token"].as_str().unwrap();
    let call = |method: &'static str, body| local_api(lab.spec.port, secret, method, Some(body));
    let first = call(
        "start",
        json!({"tenant":"t","session":"expiry","transport":"udp","subjects":["x","y"]}),
    )
    .await?;
    assert_eq!(first["expires"], grant["expires"]);
    assert_eq!(lab.get().await?["quota"]["chargedSeats"], 2);
    sleep(Duration::from_secs(32)).await;
    assert!(call("session", key("expiry")).await.is_err());
    assert!(call(
        "start",
        json!({"tenant":"t","session":"other","transport":"udp","subjects":["x","y"]})
    )
    .await
    .is_err());
    assert_eq!(lab.get().await?["quota"]["chargedSeats"], 0);
    for node in &lab.cfg {
        assert_eq!(api(node, "status", None).await?["grants"], 0);
    }
    lab.start("fresh").await?;
    Ok(())
}
