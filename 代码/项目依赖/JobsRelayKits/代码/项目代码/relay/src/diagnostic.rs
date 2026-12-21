//! Short-lived, single-allocation tickets for a pair of operator-controlled clients.
use crate::{
    config::{now, token},
    state::{Core, Grant, GrantKind},
};
use anyhow::{ensure, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::{
    net::{IpAddr, SocketAddr},
    sync::Arc,
};
use tokio::net::UdpSocket;

pub const TENANT: &str = "jr-diagnostic";
pub struct Reservation {
    pub run_id: String,
    pub socket: Option<Arc<UdpSocket>>,
    pub public: SocketAddr,
    pub transport: String,
    pub source: Option<IpAddr>,
    pub sent: u64,
    pub received: u64,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Ticket {
    pub run_id: String,
    pub version: u32,
    pub side: String,
    pub production: bool,
    pub server: SocketAddr,
    pub tls_name: Option<String>,
    pub transport: String,
    pub local_port: u16,
    pub peer_port: u16,
    pub expires: u64,
    pub username: String,
    pub credential: String,
}

impl Core {
    pub fn reserved(&self) -> usize {
        self.seats.len()
            + self
                .diagnostics
                .values()
                .filter(|s| s.socket.is_some())
                .count()
    }

    pub fn create_pair(&mut self, transport: &str) -> Result<Value> {
        ensure!(
            !self.draining
                && self.diagnostics.len() < 16
                && self.cfg.tenant_limit >= 2
                && self.grants.len() + 2 <= self.cfg.capacity * 8
                && self.allocations.len() + self.reserved() + 2 <= self.cfg.effective_capacity(),
            "insufficient diagnostic capacity"
        );
        let port = match transport {
            "udp" | "tcp" => self.cfg.port,
            "tls" if self.cfg.cert.is_some() => self.cfg.tls_port,
            _ => anyhow::bail!("transport unavailable"),
        };
        // Hold both sockets before publishing either credential. No address exchange service is required.
        let first = self.bind_peer().context("no port")?;
        let second = self.bind_peer().context("no port")?;
        let ports = [first.1.port(), second.1.port()];
        let session = token();
        let run_id = format!("{:032x}", rand::random::<u128>());
        let expires = now() + self.cfg.ttl.min(300);
        let mut tickets = Vec::new();
        for (i, (socket, public)) in [first, second].into_iter().enumerate() {
            let side = ["A", "B"][i];
            let username = format!("{expires}:{}", token());
            let credential = token();
            self.grants.insert(
                username.clone(),
                Grant {
                    tenant: TENANT.into(),
                    subject: side.into(),
                    session: session.clone(),
                    expires,
                    password: credential.clone(),
                    kind: GrantKind::Diagnostic,
                },
            );
            self.diagnostics.insert(
                username.clone(),
                Reservation {
                    run_id: run_id.clone(),
                    socket: Some(socket),
                    public,
                    transport: transport.into(),
                    source: None,
                    sent: 0,
                    received: 0,
                },
            );
            tickets.push(Ticket {
                run_id: run_id.clone(),
                version: 1,
                side: side.into(),
                production: self.cfg.production,
                server: SocketAddr::new(self.cfg.public_ip, port),
                tls_name: self.cfg.tls_name.clone(),
                transport: transport.into(),
                local_port: ports[i],
                peer_port: ports[1 - i],
                expires,
                username,
                credential,
            });
        }
        Ok(json!({"session":session,"tickets":tickets}))
    }

    pub fn end_pair(&mut self, session: &str) -> Result<Value> {
        let time = now();
        let mut endpoints = Vec::new();
        for (user, grant) in &self.grants {
            if grant.kind == GrantKind::Diagnostic
                && grant.session == session
                && grant.expires > time
            {
                endpoints.push((
                    &grant.subject,
                    self.diagnostics.get(user).context("lost reservation")?,
                ));
            }
        }
        ensure!(endpoints.len() == 2, "pair expired or already closed");
        endpoints.sort_by_key(|x| x.0);
        let distinct =
            matches!((endpoints[0].1.source,endpoints[1].1.source),(Some(a),Some(b)) if a!=b);
        let forwarded = endpoints
            .iter()
            .all(|(_, slot)| slot.sent > 0 && slot.received > 0);
        let counters: Vec<_> = endpoints
            .iter()
            .map(|(side, slot)| {
                json!({
                    "side":side,"transport":slot.transport,"claimed":slot.source.is_some(),
                    "sent":slot.sent,"received":slot.received
                })
            })
            .collect();
        let run_id = endpoints[0].1.run_id.clone();
        let (closed, _) = self.revoke(TENANT, session);
        Ok(
            json!({"runId":run_id,"endpoints":counters,"distinctSourceAddresses":distinct,
            "bothDirectionsObserved":forwarded,"closedAllocations":closed,"ticketsRevoked":2,
            "scope":if self.cfg.production {"operator-verification-required"}else{"loopback"}}),
        )
    }
}
