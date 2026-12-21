//! Two clients run independently. Only the operator on the relay can issue or close a pair.
use super::*;
use crate::{config::internet_peer, diagnostic::Ticket};
use std::{fs, io::Write, path::Path, time::Instant};

pub(super) fn store(path: &Path, value: &Value) -> Result<()> {
    let mut options = fs::OpenOptions::new();
    options.create_new(true).write(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        options.mode(0o600);
    }
    let mut file = options.open(path)?;
    file.write_all(&serde_json::to_vec(value)?)?;
    file.sync_all()?;
    Ok(())
}

pub(super) fn read(path: &Path) -> Result<Vec<u8>> {
    let info = fs::symlink_metadata(path)?;
    ensure!(info.is_file() && info.len() <= 4096, "invalid ticket file");
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        ensure!(
            info.permissions().mode() & 0o077 == 0,
            "ticket file must be private (0600)"
        );
    }
    Ok(fs::read(path)?)
}
async fn local(cfg: &Config, path: &str, data: Value) -> Result<Value> {
    timeout(Duration::from_secs(4), api(cfg, path, Some(data))).await?
}
pub async fn issue(cfg: &Config, dir: &Path, transport: &str) -> Result<Value> {
    ensure!(
        matches!(transport, "udp" | "tcp" | "tls") && (transport != "tls" || cfg.cert.is_some()),
        "transport unavailable"
    );
    let builder = fs::DirBuilder::new();
    #[cfg(unix)]
    let builder = {
        use std::os::unix::fs::DirBuilderExt;
        let mut private = builder;
        private.mode(0o700);
        private
    };
    builder
        .create(dir)
        .context("choose a new private directory")?;
    let pair = local(cfg, "tickets", json!({"transport":transport})).await?;
    let receipt = json!({"session":pair["session"]});
    let write = || -> Result<()> {
        store(&dir.join("controller.json"), &receipt)?;
        for (i, name) in ["A.ticket", "B.ticket"].iter().enumerate() {
            store(&dir.join(name), &pair["tickets"][i])?;
        }
        Ok(())
    };
    if let Err(e) = write() {
        local(cfg, "finish", receipt)
            .await
            .context("ticket write failed and cancellation not confirmed; wait for expiry")?;
        return Err(e);
    }
    Ok(
        json!({"runId":pair["tickets"][0]["run_id"],"tickets":2,"transport":transport,"expires":pair["tickets"][0]["expires"],"production":cfg.production}),
    )
}

pub async fn finish(cfg: &Config, dir: &Path) -> Result<Value> {
    let receipt: Value = serde_json::from_slice(&read(&dir.join("controller.json"))?)?;
    let session = receipt["session"]
        .as_str()
        .context("invalid controller receipt")?;
    local(cfg, "finish", json!({"session":session})).await
}

async fn bind(peer: &mut Peer, target: SocketAddr) -> Result<()> {
    // The other operator may start later. Only retry the authenticated "peer not ready" response.
    loop {
        let mut msg = message(METHOD_CHANNEL_BIND, CLASS_REQUEST, None);
        add_addr(&mut msg, ATTR_XOR_PEER_ADDRESS, target);
        msg.add(ATTR_CHANNEL_NUMBER, &[0x40, 1, 0, 0]);
        let r = timeout(Duration::from_secs(5), peer.signed(msg)).await??;
        if r.typ.class == CLASS_SUCCESS_RESPONSE {
            return Ok(());
        }
        ensure!(int_error(&r) == Some(403), "channel rejected");
        tokio::time::sleep(Duration::from_millis(500)).await;
    }
}

// Each side must observe its own fresh challenge echoed by the other side.
async fn exchange(link: &mut Link, listener: bool) -> Result<()> {
    let mut payload = [0u8; 64];
    payload[..32].copy_from_slice(&rand::random::<[u8; 32]>());
    let datagram = matches!(link, Link::Udp(_));
    // B sends a challenge, A echoes it with its challenge, B echoes A, A sends a final receipt.
    // A remains bound while the final receipt is in flight. Never cancel partial stream reads.
    let mut stage = if listener { 0 } else { 1 };
    let mut last = None;
    for _ in 0..48 {
        if stage != 0 {
            let mut frame = vec![stage];
            frame.extend_from_slice(&payload);
            link.send(channel(0x4001, &frame)).await?;
            if stage == 4 {
                if datagram {
                    // Resend only in response to a lost final receipt, while B is still listening.
                    let retry = timeout(Duration::from_millis(550), link.read()).await;
                    if let Ok(Ok(data)) = retry {
                        let (id, again) = unpack(&data).context("bad retry")?;
                        ensure!(
                            id == 0x4001
                                && again.len() == 65
                                && again[0] == 3
                                && again[1..33] == payload[32..]
                                && again[33..] == payload[..32],
                            "wrong retry"
                        );
                        link.send(channel(0x4001, &frame)).await?;
                        tokio::time::sleep(Duration::from_millis(200)).await;
                    }
                } else {
                    tokio::time::sleep(Duration::from_millis(400)).await;
                }
                return Ok(());
            }
        }
        let data = if datagram {
            match timeout(Duration::from_millis(300), link.read()).await {
                Ok(frame) => frame?,
                Err(_) => continue,
            }
        } else {
            link.read().await?
        };
        let (id, frame) = unpack(&data).context("unexpected diagnostic frame")?;
        ensure!(
            id == 0x4001 && frame.len() == 65 && frame[1..33] != payload[..32],
            "invalid diagnostic response"
        );
        if let Some(previous) = last {
            ensure!(frame[1..33] == payload[32..], "unexpected challenge change");
            if frame[0] == previous {
                continue;
            }
        }
        ensure!(frame[0] == stage + 1, "unexpected challenge step");
        if stage != 0 {
            ensure!(frame[33..] == payload[..32], "invalid echo");
        }
        if stage == 3 {
            return Ok(());
        }
        last = Some(frame[0]);
        payload[32..].copy_from_slice(&frame[1..33]);
        stage += 2;
    }
    anyhow::bail!("no verified echo")
}

pub async fn execute(path: &Path, ca: Option<&Path>, production: bool) -> Result<Value> {
    let ticket: Ticket = serde_json::from_slice(&read(path)?)
        .map_err(|_| anyhow::anyhow!("invalid ticket format"))?;
    let server = ticket.server;
    let lifetime = ticket.expires.saturating_sub(now());
    ensure!(
        valid_id(&ticket.run_id)
            && ticket.version == 1
            && ticket.production == production
            && if production {
                internet_peer(server.ip())
            } else {
                server.ip().is_loopback()
            },
        "wrong scope; only use --production with a trusted external ticket"
    );
    ensure!(
        (1..=300).contains(&lifetime)
            && matches!(ticket.side.as_str(), "A" | "B")
            && matches!(ticket.transport.as_str(), "udp" | "tcp" | "tls")
            && ticket.peer_port >= 1024
            && ticket.local_port >= 1024
            && ticket.local_port != ticket.peer_port
            && server.port() != 0
            && ticket.username.len() <= 128
            && ticket.credential.len() == 43,
        "invalid or expired ticket; check clocks"
    );
    ensure!(
        (ticket.transport == "tls") == ca.is_some(),
        "only TLS requires --ca with an independently trusted PEM"
    );
    let started = Instant::now();
    let run = async {
        let mut peer = timeout(Duration::from_secs(10), async {
            let link = Link::connect(
                server,
                server.port(),
                ticket.tls_name.as_deref(),
                ca,
                &ticket.transport,
            )
            .await?;
            Peer::authenticate(link, server, ticket.username, ticket.credential).await
        })
        .await??;
        let test = async {
            ensure!(
                peer.addr == SocketAddr::new(server.ip(), ticket.local_port),
                "unexpected relay assignment"
            );
            bind(&mut peer, SocketAddr::new(server.ip(), ticket.peer_port)).await?;
            timeout(
                Duration::from_secs(20),
                exchange(&mut peer.link, ticket.side == "A"),
            )
            .await??;
            anyhow::Ok(())
        }
        .await;
        let release = timeout(Duration::from_secs(5), peer.refresh(0)).await;
        test?;
        release??;
        anyhow::Ok(())
    };
    timeout(Duration::from_secs(lifetime), run)
        .await
        .context("ticket expired while waiting for the other endpoint")??;
    Ok(
        json!({"runId":ticket.run_id,"side":ticket.side,"transport":ticket.transport,"echoVerified":true,
        "elapsedMs":started.elapsed().as_millis(),"released":true,
        "scope":if production{"operator-verification-required"}else{"loopback"}}),
    )
}

fn valid_id(id: &str) -> bool {
    id.len() == 32 && id.bytes().all(|b| b.is_ascii_hexdigit())
}

// Compare trusted operator files offline. Matching records do not establish network independence.
pub fn reconcile(dir: &Path, production: bool) -> Result<Value> {
    let report = |name: &str| -> Result<Value> {
        let file = dir.join(name);
        let info = fs::symlink_metadata(&file).with_context(|| format!("missing {name}"))?;
        ensure!(
            info.is_file() && info.len() <= 4096,
            "invalid receipt {name}"
        );
        let bytes = std::io::Read::take(fs::File::open(&file)?, 4097);
        serde_json::from_reader(bytes).map_err(|_| anyhow::anyhow!("invalid receipt JSON: {name}"))
    };
    let a = report("A.json")?;
    let b = report("B.json")?;
    let node = report("finish.json")?;
    check_reports(&a, &b, &node, production)
}

fn check_reports(a: &Value, b: &Value, node: &Value, production: bool) -> Result<Value> {
    let id = node["runId"]
        .as_str()
        .filter(|s| valid_id(s))
        .context("missing run identifier")?;
    let scope = if production {
        "operator-verification-required"
    } else {
        "loopback"
    };
    let mode = a["transport"].as_str().context("missing transport")?;
    ensure!(
        matches!(mode, "udp" | "tcp" | "tls") && node["scope"] == scope,
        "invalid mode or scope"
    );
    ensure!(
        node["bothDirectionsObserved"] == true
            && node["closedAllocations"] == 0
            && node["ticketsRevoked"] == 2
            && node["endpoints"].as_array().is_some_and(|v| v.len() == 2),
        "node did not observe a clean two-sided exchange"
    );
    for (index, client) in [a, b].into_iter().enumerate() {
        let side = ["A", "B"][index];
        let stats = &node["endpoints"][index];
        ensure!(
            client["runId"] == id
                && client["side"] == side
                && client["transport"] == mode
                && client["scope"] == scope
                && client["echoVerified"] == true
                && client["released"] == true
                && client["elapsedMs"].is_u64(),
            "mismatched or failed endpoint {side}"
        );
        ensure!(
            stats["side"] == side
                && stats["transport"] == mode
                && stats["claimed"] == true
                && stats["sent"].as_u64().is_some_and(|n| n >= 2)
                && stats["received"].as_u64().is_some_and(|n| n >= 2),
            "missing node evidence for {side}"
        );
    }
    let distinct = node["distinctSourceAddresses"]
        .as_bool()
        .context("missing source evidence")?;
    ensure!(
        !production || distinct,
        "independent source addresses not observed"
    );
    Ok(
        json!({"runId":id,"scope":scope,"transport":mode,"receiptsMatch":true,
        "distinctSourceAddresses":distinct,"networkIndependenceVerified":false}),
    )
}
