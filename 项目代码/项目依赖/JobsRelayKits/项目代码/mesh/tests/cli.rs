use anyhow::Result;
use std::{
    io::{BufRead, BufReader, Write},
    path::Path,
    process::{Command, Stdio},
};

fn cli(root: &Path, args: &[&str]) -> Command {
    let mut c = Command::new(env!("CARGO_BIN_EXE_jobs-mesh"));
    c.current_dir(root).args(args);
    c
}
fn checked(root: &Path, args: &[&str], input: &[u8]) -> Result<Vec<u8>> {
    let mut child = cli(root, args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()?;
    child.stdin.take().unwrap().write_all(input)?;
    let result = child.wait_with_output()?;
    assert!(result.status.success(), "{args:?}");
    Ok(result.stdout)
}

#[test]
fn independent_processes() -> Result<()> {
    let tmp = tempfile::tempdir()?;
    let root = tmp.path();
    for name in ["alice", "bob"] {
        let path = format!("{name}.key");
        checked(root, &["keygen", &path], &[])?;
        assert!(!cli(root, &["keygen", &path]).output()?.status.success());
        let token = checked(root, &["db", "mesh.sqlite", "invite", "7", name], &[])?;
        let proof = checked(root, &["prove", &path, name], &token)?;
        checked(root, &["db", "mesh.sqlite", "enroll"], &proof)?;
        checked(root, &["db", "mesh.sqlite", "approve", name], &[])?;
        for op in ["publish", "approve-route", "install"] {
            checked(root, &["db", "mesh.sqlite", "route", name, op], &[])?;
        }
    }
    checked(
        root,
        &["db", "mesh.sqlite", "grant", "alice", "bob", "8123"],
        &[],
    )?;
    let mut server = cli(
        root,
        &[
            "db",
            "mesh.sqlite",
            "echo",
            "alice",
            "bob",
            "8123",
            "bob.key",
            "127.0.0.1:0",
        ],
    )
    .stderr(Stdio::piped())
    .stdout(Stdio::piped())
    .spawn()?;
    let mut line = String::new();
    BufReader::new(server.stderr.take().unwrap()).read_line(&mut line)?;
    let addr = line
        .trim()
        .strip_prefix("listening ")
        .expect("server ready");
    let ping = [
        "db",
        "mesh.sqlite",
        "ping",
        "alice",
        "bob",
        "8123",
        "alice.key",
        addr,
    ];
    let echo = checked(root, &ping, &[])?;
    let outcome = server.wait_with_output()?;
    assert!(outcome.status.success());
    assert_eq!(echo, outcome.stdout);
    checked(root, &["db", "mesh.sqlite", "revoke", "alice"], &[])?;
    assert!(!cli(root, &ping).output()?.status.success());
    Ok(())
}
