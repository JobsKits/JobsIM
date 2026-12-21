use anyhow::{ensure, Result};
use clap::{Parser, ValueEnum};
use jobs_relay::{config::Config, pool, probe, server};
use std::path::PathBuf;
#[derive(Clone, ValueEnum, PartialEq)]
enum Action {
    Init,
    Serve,
    PoolInit,
    /// Create a short-lived tenant-only credential in a new private file.
    TenantGrant,
    /// Invalidate the tenant key and retire ALL existing pool sessions for that tenant.
    TenantStop,
    Pool,
    Status,
    Drain,
    Resume,
    Check,
    Stress,
    /// Check overload isolation, control access and revocation on a private loopback node.
    Isolation,
    Soak,
    /// Keep the same pair of TURN allocations per transport, including refresh and rebind.
    Sustain,
    Watch,
    Observer,
    Tickets,
    Witness,
    Reconcile,
    Finish,
    Compare,
    Rotate,
}
#[derive(Parser)]
#[command(version, about = "JobsRelayKits TURN node and isolated verification")]
struct Args {
    action: Action,
    #[arg(long)]
    config: PathBuf,
    /// Required tenant ID for tenant-grant and tenant-stop.
    #[arg(long)]
    tenant: Option<String>,
    /// Node config paths in stable order, for pool-init only.
    #[arg(long="node", action=clap::ArgAction::Append)]
    nodes: Vec<PathBuf>,
    /// Dedicated loopback port of the pool control API.
    #[arg(long, default_value_t = 7180)]
    port: u16,
    #[arg(long)]
    production: bool,
    #[arg(long, default_value_t = 8)]
    clients: usize,
    #[arg(long, default_value_t = 100)]
    packets: u32,
    /// Requested ChannelData round trips per pair per second for stress/compare. Zero runs unpaced.
    #[arg(long, default_value_t = 0)]
    rate: u32,
    #[arg(long, default_value_t = 300)]
    seconds: u64,
    /// New ticket directory, existing run directory (finish), or new observer file.
    #[arg(long)]
    out: Option<PathBuf>,
    /// Trusted PEM for a TLS witness, obtained independently of the tickets.
    #[arg(long)]
    ca: Option<PathBuf>,
    #[arg(long,default_value="tls",value_parser=["udp","tcp","tls"])]
    transport: String,
}
#[tokio::main(worker_threads = 4)]
async fn main() -> Result<()> {
    let args = Args::parse();
    ensure!(
        args.rate == 0 || matches!(args.action, Action::Stress | Action::Compare),
        "--rate requires stress or compare"
    );
    if matches!(args.action, Action::TenantGrant | Action::TenantStop) {
        let tenant = args
            .tenant
            .as_deref()
            .ok_or_else(|| anyhow::anyhow!("--tenant required"))?;
        ensure!(
            args.out.is_some() == (args.action == Action::TenantGrant),
            "--out is required only when granting a tenant key"
        );
        println!(
            "{}",
            pool::manage(
                &args.config,
                args.production,
                tenant,
                args.out.as_deref(),
                args.seconds
            )
            .await?
        );
        return Ok(());
    }
    ensure!(
        args.tenant.is_none(),
        "--tenant requires tenant-grant or tenant-stop"
    );
    if args.action == Action::PoolInit {
        pool::init(&args.config, args.port, &args.nodes, args.production)?;
        println!("已建立独立调度配置，请保护目录和凭据");
        return Ok(());
    }
    if args.action == Action::Pool {
        return pool::serve(&args.config, args.production).await;
    }
    if args.action == Action::Init {
        Config::init(args.production)?.save_new(&args.config)?;
        println!("已创建独立配置，请保护配置文件权限");
        return Ok(());
    }
    if args.action == Action::Reconcile {
        println!(
            "{}",
            probe::witness::reconcile(&args.config, args.production)?
        );
        return Ok(());
    }
    if args.action == Action::Watch {
        return probe::watch::run(&args.config, args.seconds, args.production).await;
    }
    if args.action == Action::Witness {
        let report =
            probe::witness::execute(&args.config, args.ca.as_deref(), args.production).await?;
        println!("{report}");
        return Ok(());
    }
    let mut cfg = Config::load(&args.config)?;
    ensure!(
        !args.production || cfg.production,
        "refusing to deploy debug config as production"
    );
    match args.action {
        Action::Serve => server::serve(cfg).await?,
        Action::Check => probe::run(&cfg, false, 1, 1).await?,
        Action::Isolation => probe::isolation(&cfg).await?,
        Action::Stress => probe::load(&cfg, false, args.clients, args.packets, args.rate).await?,
        Action::Sustain => probe::sustain(&cfg, args.seconds).await?,
        Action::Soak => probe::soak(&cfg, args.seconds, args.clients, args.packets).await?,
        Action::Compare => {
            ensure!(!cfg.production && cfg.relay_ip.is_loopback(), "debug only");
            cfg.port = std::env::var("JR_TEST_PORT")?.parse()?;
            cfg.tls_port = std::env::var("JR_TEST_TLS_PORT")
                .ok()
                .map(|x| x.parse())
                .transpose()?
                .unwrap_or(0);
            if cfg.tls_port == 0 {
                cfg.cert = None
            }
            probe::load(&cfg, true, args.clients, args.packets, args.rate).await?
        }
        Action::Status | Action::Drain | Action::Resume | Action::Rotate => {
            let (path, data) = match args.action {
                Action::Status => ("status", None),
                Action::Drain => ("drain", Some(serde_json::json!({}))),
                Action::Rotate => ("rotate", Some(serde_json::json!({}))),
                _ => ("resume", Some(serde_json::json!({}))),
            };
            let result = tokio::time::timeout(
                std::time::Duration::from_secs(4),
                probe::api(&cfg, path, data),
            )
            .await??;
            println!("{result}");
        }
        Action::Tickets | Action::Finish => {
            let path = args
                .out
                .as_deref()
                .ok_or_else(|| anyhow::anyhow!("--out is required"))?;
            let report = if args.action == Action::Tickets {
                probe::witness::issue(&cfg, path, &args.transport).await?
            } else {
                probe::witness::finish(&cfg, path).await?
            };
            println!("{report}");
        }
        Action::Observer => {
            let path = args
                .out
                .as_deref()
                .ok_or_else(|| anyhow::anyhow!("--out is required"))?;
            probe::watch::export(&cfg, path)?;
            println!("已导出只读监测配置");
        }
        Action::Init
        | Action::Pool
        | Action::TenantGrant
        | Action::TenantStop
        | Action::PoolInit
        | Action::Reconcile
        | Action::Watch
        | Action::Witness => unreachable!(),
    }
    Ok(())
}
