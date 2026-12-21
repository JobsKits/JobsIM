use anyhow::{Context, Result, bail, ensure};
use jobs_mesh::{
    authority::Registry,
    delivery::{self, Publisher},
    device::{Enrollment, Keys},
    example, headscale,
    snapshot::{Issuer, Store},
    transport::{Endpoint, exchange, now},
};
use serde_json::{Value, json};
use std::{
    io::Read,
    net::{SocketAddrV4, UdpSocket},
    path::Path,
    time::{Duration, Instant},
};

const HELP: &str = r#"jobs-mesh 0.1.0
  demo | stress 3..100000
  keygen KEY
  issuer-keygen SIGNING_KEY | issuer-public SIGNING_KEY
  db DB export SIGNING_KEY DEVICE TTL_SECONDS
  db DB publish SIGNING_KEY DEVICE CHANNEL TTL_SECONDS INTERVAL_MS ROUNDS
  trust STATE KEY NET DEVICE SIGNER_PUBLIC
  device STATE KEY apply                    < snapshot.json
  device STATE KEY pull CHANNEL INTERVAL_MS ROUNDS
  device STATE KEY status
  device STATE KEY echo|ping SOURCE TARGET UDP_PORT LOCAL_IPV4 PEER_IPV4 OUTER_PORT [ROUNDS [PING_PAUSE_MS]]
    Repeated probes require two loopback addresses. Rounds 1..10000, ping pause 0..200 ms.
  prove KEY DEVICE                           < invitation.json
  headscale-view LOCAL_IP PEER_IP             < snapshot.json
  headscale-probe LOCAL_IP PEER_IP CLIENT SOCKET < inventory.json
  db DB status | invite NET DEVICE | enroll  < proof.json (enroll only)
  db DB native NET DEVICE WG_PUBLIC
  db DB approve DEVICE | node DEVICE | renew DEVICE | revoke DEVICE
  db DB rotate DEVICE WG_PUBLIC
  db DB route DEVICE publish|approve-route|install|withdraw [CONFLICT_CIDR ...]
  db DB grant|deny SOURCE TARGET UDP_PORT
  db DB echo SOURCE TARGET UDP_PORT KEY BIND_IPV4:PORT
  db DB ping SOURCE TARGET UDP_PORT KEY DEST_IPV4:PORT
  db DB headscale-echo|headscale-ping SOURCE TARGET UDP_PORT KEY LOCAL_IPV4 PEER_IPV4 OUTER_PORT < snapshot.json
ROUNDS 0 keeps polling in the foreground. CHANNEL must be a dedicated private directory.
Local trusted operator only. Store DB and keys in a private directory. No OS routes are changed."#;

fn input() -> Result<Value> {
    let mut data = Vec::new();
    std::io::stdin().take(2_000_001).read_to_end(&mut data)?;
    ensure!(data.len() <= 2_000_000, "oversized input");
    Ok(serde_json::from_slice(&data)?)
}

fn db_command(file: &str, op: &str, args: &[String]) -> Result<Value> {
    let mut db = Registry::open(Path::new(file))?;
    match (op, args) {
        ("status", []) => return db.status(now()),
        ("publish", [file, id, dir, ttl, interval, rounds]) => {
            let lifetime: i64 = ttl.parse()?;
            let interval: u64 = interval.parse()?;
            ensure!(
                (50..=60_000).contains(&interval)
                    && (2..=300).contains(&lifetime)
                    && interval <= lifetime as u64 * 250,
                "poll at least four times per lifetime"
            );
            let issuer = Issuer::load(Path::new(file))?;
            let mut publisher = Publisher::open(Path::new(dir), id, issuer, lifetime)?;
            return delivery::run("published", interval, rounds.parse()?, |at| {
                publisher.step(&mut db, at)
            });
        }
        ("export", [signer, id, lifetime]) => {
            let issuer = Issuer::load(Path::new(signer))?;
            return Ok(json!({"jws":issuer.export(&mut db,id,lifetime.parse()?,now())?}));
        }
        ("invite", [net, id]) => {
            return Ok(json!({"invite":db.invite(net.parse()?,id,now())?,"device":id}));
        }
        ("enroll", []) => {
            let proof: Enrollment = serde_json::from_value(input()?)?;
            db.enroll(&proof, now())?;
        }
        ("native", [net, id, key]) => db.native(net.parse()?, id, key, now())?,
        ("approve", [id]) => return Ok(json!({"ip":db.approve(id,now())?})),
        ("renew", [id]) => db.renew(id, now())?,
        ("rotate", [id, key]) => db.rotate(id, key, now())?,
        ("revoke", [id]) => db.revoke(id, now())?,
        ("node", [id]) => return Ok(serde_json::to_value(db.node(id, now())?)?),
        ("route", [id, operation, nets @ ..]) => {
            let nets = nets
                .iter()
                .map(|s| s.parse())
                .collect::<Result<Vec<_>, _>>()?;
            db.route(id, operation, &nets, now())?;
        }
        ("grant" | "deny", [a, b, port]) => db.policy(a, b, port.parse()?, op == "grant", now())?,
        (
            "echo" | "ping" | "headscale-echo" | "headscale-ping",
            [a, b, port, path, addresses @ ..],
        ) => {
            let initiator = op.ends_with("ping");
            let external = op.starts_with("headscale-");
            let permit = db.permit(a, b, port.parse()?, now())?;
            let mut endpoint = Endpoint::new(&Keys::load(Path::new(path))?, &permit, initiator)?;
            let (socket, to, source) = match addresses {
                [address] if !external => {
                    let addr: SocketAddrV4 = address.parse()?;
                    ensure!(
                        addr.ip().is_loopback() && (!initiator || addr.port() != 0),
                        "use explicit loopback endpoint"
                    );
                    if initiator {
                        (UdpSocket::bind("127.0.0.1:0")?, Some(addr.into()), None)
                    } else {
                        (UdpSocket::bind(addr)?, None, None)
                    }
                }
                [local, peer, outer] if external => {
                    let snapshot = input()?;
                    let pair = headscale::link(&snapshot, local.parse()?, peer.parse()?, now())?;
                    let out: u16 = outer.parse()?;
                    ensure!(out != 0, "outer port required");
                    let s = UdpSocket::bind((pair.local, if initiator { 0 } else { out }))?;
                    if initiator {
                        (
                            s,
                            Some(SocketAddrV4::new(pair.peer, out).into()),
                            Some(pair.peer.into()),
                        )
                    } else {
                        (s, None, Some(pair.peer.into()))
                    }
                }
                _ => bail!("incorrect address arguments"),
            };
            if !initiator {
                eprintln!("listening {}", socket.local_addr()?);
            }
            let n = exchange(&socket, &db, &mut endpoint, to, source)?;
            return Ok(json!({"ok":true,"payload_bytes":n,"headscale":external}));
        }
        _ => bail!("invalid database command, see --help"),
    }
    Ok(json!({"ok":true}))
}

fn device_command(file: &str, key: &str, op: &str, args: &[String]) -> Result<Value> {
    let keys = Keys::load(Path::new(key))?;
    let mut store = Store::open(Path::new(file))?;
    if let ("pull", [dir, interval, rounds]) = (op, args) {
        return delivery::run("applied", interval.parse()?, rounds.parse()?, |at| {
            delivery::pull(Path::new(dir), &mut store, &keys, at)
        });
    }
    if op == "apply" && args.is_empty() {
        let input = input()?;
        let token = input
            .get("jws")
            .and_then(Value::as_str)
            .context("missing signed snapshot")?;
        return Ok(serde_json::to_value(store.apply(&keys, token, now())?)?);
    }
    let session = store.active(&keys, now())?;
    match (op, args) {
        ("status", []) => Ok(serde_json::to_value(session.summary(now()))?),
        ("echo" | "ping", [src, dst, port, local, remote, outer, repeat @ ..]) => {
            let initiator = op == "ping";
            let permit = session.permit(src, dst, port.parse()?, now())?;
            let mut endpoint = Endpoint::new(&keys, &permit, initiator)?;
            let local: std::net::Ipv4Addr = local.parse()?;
            let remote: std::net::Ipv4Addr = remote.parse()?;
            ensure!(
                [local, remote]
                    .iter()
                    .all(|ip| ip.is_loopback() || ip.is_private())
                    && local.is_loopback() == remote.is_loopback(),
                "expected two explicit loopback or private IPv4 addresses"
            );
            let port: u16 = outer.parse()?;
            ensure!(!initiator || port != 0, "peer port required");
            let (rounds, pause): (u64, u64) = match repeat {
                [] => (1, 0),
                [n] => (n.parse()?, 0),
                [n, ms] if initiator => (n.parse()?, ms.parse()?),
                _ => bail!("invalid loopback probe options"),
            };
            ensure!(
                repeat.is_empty() || local.is_loopback(),
                "repeated probes are loopback only"
            );
            ensure!(
                (1..=10_000).contains(&rounds) && pause <= 200 && (rounds - 1) * pause <= 60_000,
                "invalid probe duration"
            );
            let socket = UdpSocket::bind((local, if initiator { 0 } else { port }))?;
            if !initiator {
                eprintln!("listening {}", socket.local_addr()?);
            }
            let dest = initiator.then_some(SocketAddrV4::new(remote, port).into());
            let start = Instant::now();
            let mut bytes = 0usize;
            for completed in 0..rounds {
                if completed != 0 && pause > 0 {
                    std::thread::sleep(Duration::from_millis(pause));
                }
                ensure!(
                    start.elapsed() < Duration::from_secs(90),
                    "loopback probe timed out"
                );
                bytes += exchange(&socket, &session, &mut endpoint, dest, Some(remote.into()))
                    .with_context(|| format!("flow stopped after {completed} exchanges"))?;
                if completed == 0 && rounds > 1 {
                    eprintln!("first exchange verified");
                }
            }
            let mut result = json!({"ok":true,"payload_bytes":bytes,"offline":true});
            if !repeat.is_empty() {
                result["rounds"] = json!(rounds);
            }
            Ok(result)
        }
        _ => bail!("invalid device command, see --help"),
    }
}

fn main() -> Result<()> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let mut args = args.as_slice();
    if args.is_empty() {
        println!("{HELP}");
        return Ok(());
    }
    let cmd = args[0].as_str();
    args = &args[1..];
    let result = match (cmd, args) {
        ("--help" | "-h", []) => {
            println!("{HELP}");
            return Ok(());
        }
        ("--version", []) => {
            json!({"version":env!("CARGO_PKG_VERSION"),"sqlite":rusqlite::version()})
        }
        ("issuer-keygen", [file]) => json!({"signer":Issuer::create(Path::new(file))?.public()}),
        ("issuer-public", [file]) => json!({"signer":Issuer::load(Path::new(file))?.public()}),
        ("trust", [file, key, net, id, signer]) => {
            Store::trust(
                Path::new(file),
                &Keys::load(Path::new(key))?,
                id,
                net.parse()?,
                signer,
            )?;
            json!({"ok":true})
        }
        ("device", [file, key, op, args @ ..]) => device_command(file, key, op, args)?,
        ("demo", []) => example::run(9)?,
        ("stress", [n]) => example::run(n.parse()?)?,
        ("keygen", [path]) => json!({"wireguard":Keys::create(Path::new(path))?.public()}),
        ("prove", [path, id]) => {
            let request = input()?;
            ensure!(request["device"] == *id, "invitation device mismatch");
            serde_json::to_value(
                Keys::load(Path::new(path))?
                    .enroll(id, request["invite"].as_str().context("missing token")?)?,
            )?
        }
        ("headscale-probe", [local, peer, client, socket]) => headscale::probe(
            input()?,
            local.parse()?,
            peer.parse()?,
            Path::new(client),
            Path::new(socket),
        )?,
        ("headscale-view", [local, peer]) => {
            let snapshot = input()?;
            serde_json::to_value(headscale::link(
                &snapshot,
                local.parse()?,
                peer.parse()?,
                now(),
            )?)?
        }
        ("db", [file, op, args @ ..]) => db_command(file, op, args)?,
        _ => bail!("invalid command, see --help"),
    };
    println!("{result}");
    Ok(())
}
