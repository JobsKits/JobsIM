//! Two clients exchange datagrams through a temporary, loopback-only TURN node.
use anyhow::{bail, ensure, Result};
use jobs_relay::{
    config::Config,
    probe::{api, LoopbackPair},
    server,
};
use std::net::{Ipv4Addr, TcpListener};
use tokio::time::{sleep, timeout, Duration};

fn local_config() -> Result<Config> {
    let mut cfg = Config::init(false)?;
    ensure!(cfg.relay_ip == Ipv4Addr::LOCALHOST, "use IPv4 loopback");
    // Reserve distinct local ports without relying on an existing deployment.
    let reserve = || TcpListener::bind((Ipv4Addr::LOCALHOST, 0));
    let ports = [reserve()?, reserve()?, reserve()?];
    cfg.port = ports[0].local_addr()?.port();
    cfg.api_port = ports[1].local_addr()?.port();
    cfg.tls_port = ports[2].local_addr()?.port();
    cfg.site_dir = None;
    cfg.tls_name = None;
    cfg.cert = None;
    cfg.key = None;
    cfg.validate()?;
    Ok(cfg)
}

async fn exchange(cfg: &Config) -> Result<()> {
    while api(cfg, "status", None).await.is_err() {
        sleep(Duration::from_millis(20)).await;
    }
    let mut pair = LoopbackPair::open(cfg).await?;
    let result = async {
        ensure!(pair.pass(0, b"ping").await? == b"ping");
        ensure!(pair.pass(1, b"pong").await? == b"pong");
        anyhow::Ok(())
    }
    .await;
    pair.close().await?;
    result?;
    let state = api(cfg, "status", None).await?;
    ensure!(state["active"] == 0 && state["grants"] == 0);
    println!("ping → pong，两个方向的数据一致，会话已撤销。");
    Ok(())
}

#[tokio::main]
async fn main() -> Result<()> {
    let cfg = local_config()?;
    // Dropping the server future releases its sockets on success, error or timeout.
    tokio::select! {
        result = server::serve(cfg.clone()) => {
            result?;
            bail!("local relay stopped before the exchange completed");
        }
        result = timeout(Duration::from_secs(15), exchange(&cfg)) => result?,
    }
}
