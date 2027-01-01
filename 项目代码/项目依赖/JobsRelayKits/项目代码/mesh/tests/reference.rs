use anyhow::Result;
use jobs_mesh::{
    authority::Registry,
    device::Keys,
    transport::{Endpoint, exchange, now},
};
use std::{
    io::{BufRead, BufReader, Write},
    net::UdpSocket,
    process::{Command, Stdio},
};

#[test]
#[ignore = "requires Go toolchain and independent wireguard-go"]
fn wireguard_go() -> Result<()> {
    let tmp = tempfile::tempdir()?;
    let binary = tmp
        .path()
        .join(format!("peer{}", std::env::consts::EXE_SUFFIX));
    assert!(
        Command::new("go")
            .args(["build", "-mod=readonly", "-o"])
            .arg(&binary)
            .arg(".")
            .current_dir("tests/WireGuardGo")
            .status()?
            .success()
    );
    let mut go = Command::new(&binary)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()?;
    let mut output = BufReader::new(go.stdout.take().unwrap());
    let mut public = String::new();
    output.read_line(&mut public)?;
    let mut db = Registry::memory()?;
    let keys = Keys::new()?;
    db.native(7, "go", public.trim(), now())?;
    db.native(7, "rust", &keys.public(), now())?;
    for id in ["go", "rust"] {
        db.approve(id, now())?;
        for op in ["publish", "approve-route", "install"] {
            db.route(id, op, &[], now())?;
        }
    }
    db.policy("go", "rust", 8123, true, now())?;
    let permit = db.permit("go", "rust", 8123, now())?;
    let mut endpoint = Endpoint::new(&keys, &permit, false)?;
    let udp = UdpSocket::bind("127.0.0.1:0")?;
    writeln!(
        go.stdin.take().unwrap(),
        "{} {}:8123 {} {}",
        permit.src.ip,
        permit.dst.ip,
        udp.local_addr()?,
        keys.public()
    )?;
    let result = exchange(&udp, &db, &mut endpoint, None, None);
    let status = go.wait()?;
    assert_eq!(result?, b"JobsRelayKits-interop".len());
    assert!(status.success());
    let mut echoed = String::new();
    output.read_line(&mut echoed)?;
    assert_eq!(echoed.trim(), "echo-ok");
    Ok(())
}
