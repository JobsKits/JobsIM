//! Read-only adapter for Headscale's node inventory and a joined client's live status.
//! We never import the external network's private keys or modify its routes.
use anyhow::{Context, Result, bail, ensure};
use serde::Serialize;
use serde_json::Value;
use std::net::Ipv4Addr;
use time::{OffsetDateTime, format_description::well_known::Rfc3339};

#[derive(Serialize)]
pub struct Link {
    pub local: Ipv4Addr,
    pub peer: Ipv4Addr,
    pub expires: i64,
}

fn listed(record: &Value, ip: Ipv4Addr) -> bool {
    record.as_array().is_some_and(|array| {
        array
            .iter()
            .any(|v| v.as_str().and_then(|v| v.parse::<Ipv4Addr>().ok()) == Some(ip))
    })
}

fn validate(nodes: &[Value], status: &Value, ip: Ipv4Addr, at: i64) -> Result<i64> {
    ensure!(
        ip.octets()[0] == 100 && (64..=127).contains(&ip.octets()[1]),
        "expected a CGNAT host address"
    );
    let mut owners = nodes
        .iter()
        .filter(|n| listed(&n["ip_addresses"], ip) || listed(&n["ipAddresses"], ip));
    let node = owners.next().context("host not in Headscale inventory")?;
    ensure!(
        owners.next().is_none() && node["online"] == true,
        "offline or conflicting address"
    );
    let key = node
        .get("node_key")
        .or_else(|| node.get("nodeKey"))
        .and_then(Value::as_str)
        .context("missing node key")?;
    ensure!(
        key.starts_with("nodekey:")
            && key.len() == 72
            && key[8..].bytes().all(|b| b.is_ascii_hexdigit()),
        "invalid node key"
    );
    ensure!(
        status["PublicKey"] == key
            && listed(&status["TailscaleIPs"], ip)
            && status["Online"] == true
            && status["Expired"] != true
            && status["InNetworkMap"] != false,
        "client and inventory disagree"
    );
    let expiry = match &node["expiry"] {
        Value::Null => i64::MAX,
        Value::String(s) => OffsetDateTime::parse(s, &Rfc3339)?.unix_timestamp(),
        Value::Object(o) => o
            .get("seconds")
            .and_then(Value::as_i64)
            .context("missing expiration")?,
        _ => bail!("unknown expiration format"),
    };
    ensure!(expiry > at, "expired node");
    Ok(expiry)
}

/// Callers supply trusted fresh snapshots, never a peer's self-asserted identity.
pub fn link(snapshot: &Value, local: Ipv4Addr, peer: Ipv4Addr, at: i64) -> Result<Link> {
    let capture = snapshot["captured"]
        .as_i64()
        .context("snapshot timestamp required")?;
    ensure!(
        capture <= at && capture > at - 15 && local != peer,
        "stale snapshot or self route"
    );
    let nodes = snapshot["nodes"].as_array().context("node list required")?;
    let client = &snapshot["client"];
    ensure!(client["BackendState"] == "Running", "client not connected");
    let a = validate(nodes, &client["Self"], local, at)?;
    let map = client["Peer"].as_object().context("missing peer map")?;
    let mut peers = map.values().filter(|p| listed(&p["TailscaleIPs"], peer));
    let b = validate(nodes, peers.next().context("peer unavailable")?, peer, at)?;
    ensure!(peers.next().is_none(), "ambiguous peer");
    let expires = a.min(b).min(capture + 15);
    ensure!(expires > at + 7, "snapshot expires during exchange");
    Ok(Link {
        local,
        peer,
        expires,
    })
}

/// Only for an operator-selected, already logged-in client. A TSMP reply is a
/// network diagnostic, never authority to open a service or widen a grant.
pub fn probe(
    mut inventory: Value,
    local: Ipv4Addr,
    peer: Ipv4Addr,
    client: &std::path::Path,
    socket: &std::path::Path,
) -> Result<Value> {
    use crate::transport::now;
    use std::process::Command;
    ensure!(
        client.is_absolute() && client.is_file() && socket.is_absolute(),
        "explicit client and socket required"
    );
    let command = || {
        let mut cmd = Command::new(client);
        cmd.arg(format!("--socket={}", socket.display()));
        cmd
    };
    ensure!(inventory.is_object(), "expected inventory");
    let status = command().args(["status", "--json"]).output()?;
    ensure!(status.status.success(), "client status unavailable");
    inventory["client"] = serde_json::from_slice(&status.stdout)?;
    let pair = link(&inventory, local, peer, now())?;
    for tsmp in [false, true] {
        ensure!(
            now() + 2 < pair.expires,
            "diagnostics exceeded snapshot lifetime"
        );
        let mut ping = command();
        ping.args(["ping", "--c=1", "--timeout=2s"]);
        if tsmp {
            ping.arg("--tsmp");
        }
        let result = ping.arg(peer.to_string()).output()?;
        ensure!(
            result.status.success()
                && String::from_utf8_lossy(&result.stdout).contains("pong from"),
            "no client acknowledgement"
        );
    }
    ensure!(now() < pair.expires, "stale acknowledgement");
    Ok(serde_json::json!({"ok":true,"discovery":true,"tsmp":true,"service_verified":false}))
}
