use anyhow::{ensure, Result};
use std::{io, net::SocketAddr};
use stun::{
    attributes::*, fingerprint::FINGERPRINT, integrity::MessageIntegrity, message::*,
    xoraddr::XorMappedAddress,
};
use tokio::io::{AsyncRead, AsyncReadExt};
extern "C" {
    fn jrk_frame_size(data: *const u8, len: usize) -> u32;
    fn jrk_validate_stun(data: *const u8, len: usize) -> bool;
}
pub fn size(b: &[u8]) -> usize {
    // Native functions borrow data only for this call and check length before access.
    unsafe { jrk_frame_size(b.as_ptr(), b.len()) as usize }
}
pub async fn read_frame<R: AsyncRead + Unpin>(reader: &mut R) -> io::Result<Vec<u8>> {
    let mut h = [0; 4];
    reader.read_exact(&mut h).await?;
    let n = size(&h);
    if !(4..=65535).contains(&n) {
        return Err(io::ErrorKind::InvalidData.into());
    }
    let mut data = vec![0; (n + 3) & !3];
    data[..4].copy_from_slice(&h);
    reader.read_exact(&mut data[4..]).await?;
    data.truncate(n);
    Ok(data)
}
pub fn parse(data: &[u8]) -> Result<Message> {
    ensure!(
        unsafe { jrk_validate_stun(data.as_ptr(), data.len()) },
        "invalid frame"
    );
    let mut m = Message::new();
    m.unmarshal_binary(data)?;
    if m.contains(ATTR_FINGERPRINT) {
        FINGERPRINT.check(&m)?
    }
    let mut single = std::collections::HashSet::new();
    for a in &m.attributes.0 {
        if a.typ != ATTR_XOR_PEER_ADDRESS {
            ensure!(single.insert(a.typ.0), "duplicate attribute");
        }
    }
    Ok(m)
}
pub fn field(m: &Message, k: AttrType) -> Option<&[u8]> {
    m.attributes
        .0
        .iter()
        .find(|v| v.typ == k)
        .map(|v| v.value.as_slice())
}
pub fn int(m: &Message, k: AttrType) -> Option<u32> {
    Some(u32::from_be_bytes(field(m, k)?.try_into().ok()?))
}
pub fn message(method: Method, class: MessageClass, req: Option<&Message>) -> Message {
    let mut m = Message::new();
    m.typ = MessageType::new(method, class);
    if let Some(r) = req {
        m.transaction_id = r.transaction_id;
    } else {
        m.transaction_id.0 = rand::random();
    }
    m.write_header();
    m
}
pub fn error(req: &Message, code: u16) -> Message {
    let mut m = message(req.typ.method, CLASS_ERROR_RESPONSE, Some(req));
    let desc = match code {
        401 => "Unauthorized",
        403 => "Forbidden",
        437 => "Allocation Mismatch",
        438 => "Stale Nonce",
        441 => "Wrong Credentials",
        442 => "Unsupported Transport",
        486 => "Allocation Quota Reached",
        508 => "Insufficient Capacity",
        440 => "Address Family not Supported",
        420 => "Unknown Attribute",
        _ => "Bad Request",
    };
    let mut b = vec![0, 0, (code / 100) as u8, (code % 100) as u8];
    b.extend_from_slice(desc.as_bytes());
    m.add(ATTR_ERROR_CODE, &b);
    m
}
pub fn encode(mut m: Message, key: Option<&MessageIntegrity>) -> Result<Vec<u8>> {
    if let Some(key) = key {
        key.add_to(&mut m)?;
    }
    FINGERPRINT.add_to(&mut m)?;
    Ok(m.raw)
}
pub fn add_addr(m: &mut Message, k: AttrType, a: SocketAddr) {
    let addr = XorMappedAddress {
        ip: a.ip(),
        port: a.port(),
    };
    addr.add_to_as(m, k).expect("socket IP is v4 or v6")
}
pub fn addrs(m: &Message, k: AttrType) -> Option<Vec<SocketAddr>> {
    let mut out = Vec::new();
    for attr in m.attributes.0.iter().filter(|x| x.typ == k) {
        let v = &attr.value;
        if !matches!((v.get(1), v.len()), (Some(1), 8) | (Some(2), 20)) || v[0] != 0 {
            return None;
        }
        let mut tmp = Message::new();
        tmp.transaction_id = m.transaction_id;
        tmp.attributes.0.push(attr.clone());
        let mut a = XorMappedAddress::default();
        a.get_from_as(&tmp, k).ok()?;
        if a.port == 0 {
            return None;
        }
        out.push(SocketAddr::new(a.ip, a.port));
    }
    (!out.is_empty()).then_some(out)
}
pub fn channel(id: u16, payload: &[u8]) -> Vec<u8> {
    let mut d = Vec::with_capacity(payload.len() + 4);
    d.extend(id.to_be_bytes());
    d.extend((payload.len() as u16).to_be_bytes());
    d.extend(payload);
    d
}
pub fn unpack(d: &[u8]) -> Option<(u16, &[u8])> {
    let n = size(d);
    if n < 4 || !(0x40..=0x7f).contains(&d[0]) || !(d.len() == n || d.len() == (n + 3) & !3) {
        return None;
    }
    Some((u16::from_be_bytes([d[0], d[1]]), &d[4..n]))
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn frames() {
        let mut m = message(METHOD_ALLOCATE, CLASS_REQUEST, None);
        m.add(ATTR_USERNAME, b"abc");
        let key = MessageIntegrity::new_short_term_integrity("demo".into());
        let full = encode(m.clone(), Some(&key)).unwrap();
        let mut decoded = parse(&full).unwrap();
        key.check(&mut decoded).unwrap();
        for i in 0..full.len() {
            assert!(parse(&full[..i]).is_err())
        }
        key.add_to(&mut m).unwrap();
        m.add(ATTR_LIFETIME, &0u32.to_be_bytes());
        assert!(parse(&m.raw).is_err());
        let ch = channel(0x4001, b"123");
        assert_eq!(unpack(&ch).unwrap().1, b"123");
        assert!(unpack(&ch[..6]).is_none());
    }
}
