use super::{
    api,
    config::{now, Config},
    state::*,
    turn::dispatch,
    wire::read_frame,
};
use anyhow::{Context, Result};
use std::{
    fs::File,
    io::BufReader,
    net::SocketAddr,
    sync::{Arc, Mutex},
    time::Duration,
};
use tokio::{
    io::{AsyncRead, AsyncWrite, AsyncWriteExt},
    net::{TcpListener, UdpSocket},
    sync::{mpsc, Semaphore},
    time::{sleep, timeout},
};
use tokio_rustls::{rustls, TlsAcceptor};

// Keep the portable TLS provider shared with the WireGuard client on all targets.
// rustls 0.23 deprecates this provider because it does not offer hybrid PQ groups.
#[allow(deprecated)]
pub(crate) fn provider() -> rustls::crypto::CryptoProvider {
    rustls::crypto::ring::default_provider()
}
pub fn certs(path: &std::path::Path) -> Result<Vec<rustls::pki_types::CertificateDer<'static>>> {
    let mut input = BufReader::new(File::open(path)?);
    Ok(rustls_pemfile::certs(&mut input).collect::<Result<Vec<_>, _>>()?)
}
fn tls(cfg: &Config) -> Result<TlsAcceptor> {
    let mut key = BufReader::new(File::open(cfg.key.as_ref().context("key")?)?);
    let key = rustls_pemfile::private_key(&mut key)?.context("missing TLS private key")?;
    let conf = rustls::ServerConfig::builder_with_provider(Arc::new(provider()))
        .with_safe_default_protocol_versions()?
        .with_no_client_auth()
        .with_single_cert(certs(cfg.cert.as_deref().context("cert")?)?, key)?;
    Ok(TlsAcceptor::from(Arc::new(conf)))
}
async fn session<S: AsyncRead + AsyncWrite + Unpin>(
    socket: S,
    addr: SocketAddr,
    shared: Shared,
    transport: &'static str,
) {
    let (mut read, mut write) = tokio::io::split(socket);
    let (out, mut pending) = mpsc::channel::<Vec<u8>>(64);
    let id = Client {
        transport,
        addr,
        stream: rand::random::<u64>().max(1),
    };
    let receive = async {
        while let Ok(Ok(data)) = timeout(Duration::from_secs(630), read_frame(&mut read)).await {
            dispatch(&shared, id, Sink::Stream(out.clone()), &data).await;
        }
    };
    let send = async {
        while let Some(frame) = pending.recv().await {
            if !matches!(
                timeout(Duration::from_secs(15), write.write_all(&frame)).await,
                Ok(Ok(()))
            ) {
                break;
            }
        }
    };
    tokio::select! {_=receive=>{},_=send=>{}}
    let mut state = shared.lock().unwrap();
    if state.allocations.remove(&id).is_some() {
        state.stats.released += 1
    }
}
pub(crate) async fn backoff(
    failures: &mut u32,
    e: std::io::Error,
    shared: &Shared,
) -> std::io::Result<()> {
    *failures += 1;
    shared.lock().unwrap().stats.io_errors += 1;
    if *failures > 8 {
        return Err(e);
    }
    sleep(Duration::from_millis((10u64 << *failures).min(1000))).await;
    Ok(())
}
async fn listen(streams: TcpListener, acceptor: Option<TlsAcceptor>, shared: Shared) -> Result<()> {
    let slots = Arc::new(Semaphore::new(512));
    let mut sessions = tokio::task::JoinSet::new();
    let mut failures = 0;
    loop {
        let permit = slots.clone().acquire_owned().await?;
        let (s, addr) = match streams.accept().await {
            Ok(x) => x,
            Err(e) => {
                backoff(&mut failures, e, &shared).await?;
                continue;
            }
        };
        failures = 0;
        if s.set_nodelay(true).is_err() {
            shared.lock().unwrap().stats.io_errors += 1;
            continue;
        }
        let acc = acceptor.clone();
        let shared = shared.clone();
        // Dropping the listener also aborts accepted streams that hold the old node state.
        while sessions.try_join_next().is_some() {}
        sessions.spawn(async move {
            let _permit = permit;
            if let Some(a) = acc {
                if let Ok(Ok(upgraded)) = timeout(Duration::from_secs(8), a.accept(s)).await {
                    session(upgraded, addr, shared, "tls").await
                }
            } else {
                session(s, addr, shared, "tcp").await
            }
        });
    }
}
async fn udp(sock: Arc<UdpSocket>, shared: Shared) -> Result<()> {
    let mut data = vec![0; 65536];
    let mut failures = 0;
    loop {
        let (n, addr) = match sock.recv_from(&mut data).await {
            Ok(x) => x,
            Err(e) => {
                backoff(&mut failures, e, &shared).await?;
                continue;
            }
        };
        failures = 0;
        dispatch(
            &shared,
            Client {
                addr,
                stream: 0,
                transport: "udp",
            },
            Sink::Udp(sock.clone(), addr),
            &data[..n],
        )
        .await;
    }
}
pub async fn serve(c: Config) -> Result<()> {
    let dgram = Arc::new(UdpSocket::bind(c.listen()).await.context("bind TURN UDP")?);
    let tcp = TcpListener::bind(c.listen())
        .await
        .context("bind TURN TCP")?;
    let http = TcpListener::bind(c.api())
        .await
        .context("bind local admin")?;
    let secure = if c.cert.is_some() {
        Some((TcpListener::bind((c.relay_ip, c.tls_port)).await?, tls(&c)?))
    } else {
        None
    };
    let shared = Arc::new(Mutex::new(Core::new(c.clone())));
    let app = api::router(&c, shared.clone())?;
    println!(
        "JobsRelayKits {}  TURN {}  管理 http://{}/",
        env!("CARGO_PKG_VERSION"),
        c.listen(),
        c.api()
    );
    let secure_loop = async {
        match secure {
            Some((ls, a)) => listen(ls, Some(a), shared.clone()).await,
            None => std::future::pending().await,
        }
    };
    let timer = async {
        loop {
            sleep(Duration::from_secs(1)).await;
            shared.lock().unwrap().expire(now());
        }
    };
    tokio::select! {
    r=udp(dgram,shared.clone())=>r,
    r=listen(tcp,None,shared.clone())=>r,
    r=secure_loop=>r,
    r=axum::serve(http,app)=>Ok(r?),
    _=timer=>Ok(()),
    _=crate::turn::pump(&shared)=>Ok(()),
    _=tokio::signal::ctrl_c()=>Ok(()),
    }
}
