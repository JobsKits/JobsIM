//! Userspace IPv4/UDP service over a standards-compatible WireGuard tunnel.
use crate::{
    authority::{Permit, Registry},
    device::{Keys, decode_key},
};
use anyhow::{Result, bail, ensure};
use boringtun::{
    noise::{Tunn, TunnResult},
    x25519::PublicKey,
};
use etherparse::{Ipv4Header, PacketBuilder, UdpHeader, ip_number};
use std::{
    net::Ipv4Addr,
    time::{SystemTime, UNIX_EPOCH},
};

pub fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

/// Both local control and an offline device check the same packet boundaries.
pub trait Authorization {
    fn check(&self, permit: &Permit, at: i64) -> Result<()>;
}
impl Authorization for Registry {
    fn check(&self, permit: &Permit, at: i64) -> Result<()> {
        Registry::check(self, permit, at)
    }
}

pub struct Endpoint {
    tunnel: Tunn,
    permit: Permit,
    initiator: bool,
    local_port: Option<u16>,
}

pub struct Frame {
    pub from_port: u16,
    pub bytes: Vec<u8>,
}

#[derive(Default)]
pub struct Output {
    pub wire: Vec<Vec<u8>>,
    pub frame: Option<Frame>,
}

fn parse(
    packet: &[u8],
    src: Ipv4Addr,
    dst: Ipv4Addr,
    from_port: Option<u16>,
    to_port: u16,
) -> Result<Frame> {
    let (ip, payload) = Ipv4Header::from_slice(packet)?;
    ensure!(
        ip.source == src.octets() && ip.destination == dst.octets(),
        "wrong route"
    );
    ensure!(
        !ip.is_fragmenting_payload() && ip.options.is_empty() && ip.protocol == ip_number::UDP,
        "only unfragmented UDP allowed"
    );
    ensure!(
        usize::from(ip.total_len) == packet.len()
            && ip.header_checksum == ip.calc_header_checksum(),
        "invalid IPv4 header"
    );
    let (udp, body) = UdpHeader::from_slice(payload)?;
    ensure!(
        udp.destination_port == to_port
            && udp.source_port != 0
            && from_port.is_none_or(|port| port == udp.source_port),
        "service denied"
    );
    ensure!(
        usize::from(udp.length) == payload.len() && body.len() <= 1200,
        "invalid datagram length"
    );
    ensure!(
        udp.checksum == 0 || udp.checksum == udp.calc_checksum_ipv4(&ip, body)?,
        "bad checksum"
    );
    Ok(Frame {
        from_port: udp.source_port,
        bytes: body.to_vec(),
    })
}

impl Endpoint {
    pub fn new(keys: &Keys, permit: &Permit, initiator: bool) -> Result<Self> {
        let (local, remote) = if initiator {
            (&permit.src, &permit.dst)
        } else {
            (&permit.dst, &permit.src)
        };
        ensure!(keys.public() == local.key, "device key mismatch");
        let tunnel = Tunn::new(
            keys.tunnel.clone(),
            PublicKey::from(decode_key(&remote.key)?),
            None,
            None,
            1,
            None,
        );
        Ok(Self {
            tunnel,
            permit: permit.clone(),
            initiator,
            local_port: None,
        })
    }

    pub fn request(&mut self, db: &impl Authorization, port: u16, data: &[u8]) -> Result<Vec<u8>> {
        ensure!(self.initiator && port != 0, "invalid caller");
        self.local_port = Some(port);
        self.wrap(db, port, data)
    }

    fn wrap(&mut self, db: &impl Authorization, port: u16, data: &[u8]) -> Result<Vec<u8>> {
        db.check(&self.permit, now())?;
        ensure!(data.len() <= 1200, "payload exceeds 1200 bytes");
        let p = &self.permit;
        let (a, b) = if self.initiator {
            ((&p.src, port), (&p.dst, p.port))
        } else {
            ((&p.dst, p.port), (&p.src, port))
        };
        let builder = PacketBuilder::ipv4(a.0.ip.octets(), b.0.ip.octets(), 64).udp(a.1, b.1);
        let mut inner = Vec::with_capacity(builder.size(data.len()));
        builder.write(&mut inner, data)?;
        let mut buf = [0u8; 2048];
        match self.tunnel.encapsulate(&inner, &mut buf) {
            TunnResult::WriteToNetwork(d) => Ok(d.to_vec()),
            _ => bail!("WireGuard send failed"),
        }
    }

    pub fn receive(
        &mut self,
        db: &impl Authorization,
        data: &[u8],
        sender: std::net::IpAddr,
    ) -> Result<Output> {
        db.check(&self.permit, now())?;
        ensure!((32..=1600).contains(&data.len()), "bad transport length");
        let mut buf = [0u8; 2048];
        let mut output = Output::default();
        let mut incoming = data;
        for _ in 0..=258 {
            match self.tunnel.decapsulate(Some(sender), incoming, &mut buf) {
                TunnResult::Done => return Ok(output),
                TunnResult::WriteToNetwork(datagram) => output.wire.push(datagram.to_vec()),
                TunnResult::WriteToTunnelV4(packet, _) => {
                    let p = &self.permit;
                    let frame = if self.initiator {
                        parse(
                            packet,
                            p.dst.ip,
                            p.src.ip,
                            Some(p.port),
                            self.local_port
                                .ok_or_else(|| anyhow::anyhow!("unsolicited reply"))?,
                        )?
                    } else {
                        parse(packet, p.src.ip, p.dst.ip, None, p.port)?
                    };
                    db.check(&self.permit, now())?;
                    if !self.initiator {
                        output
                            .wire
                            .push(self.wrap(db, frame.from_port, &frame.bytes)?);
                    }
                    output.frame = Some(frame);
                    return Ok(output);
                }
                _ => bail!("rejected tunnel packet"),
            }
            incoming = &[];
        }
        bail!("WireGuard queue limit")
    }
}

/// Serve or request one bounded echo without changing an OS interface.
pub fn exchange(
    socket: &std::net::UdpSocket,
    db: &impl Authorization,
    endpoint: &mut Endpoint,
    to: Option<std::net::SocketAddr>,
    allowed_source: Option<std::net::IpAddr>,
) -> Result<usize> {
    use std::time::{Duration, Instant};
    let message = crate::device::random()?;
    if let Some(addr) = to {
        let req = endpoint.request(db, 54321, &message)?;
        db.check(&endpoint.permit, now())?;
        socket.send_to(&req, addr)?;
    }
    let started = Instant::now();
    let mut buffer = [0; 2048];
    for _ in 0..64 {
        let elapsed = started.elapsed();
        ensure!(
            elapsed < Duration::from_secs(7),
            "no authorized response in time"
        );
        // Recheck revocation during idle receives as well as before every packet.
        db.check(&endpoint.permit, now())?;
        let remaining = Duration::from_secs(7) - elapsed;
        socket.set_read_timeout(Some(remaining.min(Duration::from_millis(200))))?;
        let (len, sender) = match socket.recv_from(&mut buffer) {
            Ok(pair) => pair,
            Err(e)
                if matches!(
                    e.kind(),
                    std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut
                ) =>
            {
                continue;
            }
            Err(e) => return Err(e.into()),
        };
        if allowed_source.is_some_and(|ip| ip != sender.ip())
            || to.is_some_and(|addr| addr != sender)
        {
            continue;
        }
        let output = match endpoint.receive(db, &buffer[..len], sender.ip()) {
            Ok(r) => r,
            Err(e) => {
                db.check(&endpoint.permit, now())?;
                if to.is_some() {
                    return Err(e);
                }
                continue;
            }
        };
        for packet in output.wire {
            db.check(&endpoint.permit, now())?;
            socket.send_to(&packet, sender)?;
        }
        if let Some(frame) = output.frame {
            db.check(&endpoint.permit, now())?;
            ensure!(to.is_none() || frame.bytes == message, "invalid echo");
            return Ok(frame.bytes.len());
        }
    }
    bail!("receive budget exceeded")
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn forged_addresses_and_ports() {
        let src = Ipv4Addr::new(10, 90, 5, 1);
        let dst = Ipv4Addr::new(10, 90, 5, 2);
        let mut packet = Vec::new();
        PacketBuilder::ipv4(src.octets(), dst.octets(), 64)
            .udp(12345, 8080)
            .write(&mut packet, b"test")
            .unwrap();
        assert!(parse(&packet, src, dst, None, 8080).is_ok());
        assert!(parse(&packet, dst, src, None, 8080).is_err());
        assert!(parse(&packet, src, dst, None, 8000).is_err());
        assert!(parse(&packet, src, dst, Some(8888), 8080).is_err());
        *packet.last_mut().unwrap() ^= 1;
        assert!(parse(&packet, src, dst, None, 8080).is_err());
    }
}
