use anyhow::{bail, ensure, Context, Result};
use base64::{engine::general_purpose::URL_SAFE_NO_PAD, Engine};
use serde::{Deserialize, Serialize};
use std::{
    env, fs,
    io::Write,
    net::{IpAddr, SocketAddr},
    path::{Path, PathBuf},
    time::{SystemTime, UNIX_EPOCH},
};
pub fn token() -> String {
    URL_SAFE_NO_PAD.encode(rand::random::<[u8; 32]>())
}
pub fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs()
}

#[derive(Deserialize, Serialize, Clone)]
#[serde(deny_unknown_fields)]
pub struct Config {
    pub production: bool,
    pub relay_ip: IpAddr,
    pub public_ip: IpAddr,
    pub port: u16,
    pub api_port: u16,
    pub tls_port: u16,
    #[serde(default)]
    pub tls_name: Option<String>,
    pub cert: Option<PathBuf>,
    pub key: Option<PathBuf>,
    pub site_dir: Option<PathBuf>,
    pub admin_token: String,
    pub issuer_token: String,
    pub observer_token: String,
    pub secret: String,
    pub min_port: u16,
    pub max_port: u16,
    pub capacity: usize,
    pub tenant_limit: usize,
    pub subject_limit: usize,
    pub ttl: u64,
    pub realm: String,
    #[serde(default)]
    pub coturn: Option<External>,
}
#[derive(Deserialize, Serialize, Clone)]
#[serde(deny_unknown_fields)]
pub struct External {
    pub urls: Vec<String>,
    pub secret: String,
}
fn val<T: std::str::FromStr>(name: &str, def: T) -> Result<T> {
    match env::var(name) {
        Ok(x) => x.parse().map_err(|_| anyhow::anyhow!("invalid {name}")),
        Err(_) => Ok(def),
    }
}
impl Config {
    pub fn init(production: bool) -> Result<Self> {
        let relay_ip = val("JR_RELAY_IP", "127.0.0.1".parse::<IpAddr>()?)?;
        let cfg = Self {
            production,
            relay_ip,
            public_ip: val("JR_PUBLIC_IP", relay_ip)?,
            port: val("JR_PORT", 3478)?,
            api_port: val("JR_API_PORT", 7080)?,
            tls_port: val("JR_TLS_PORT", 5349)?,
            tls_name: env::var("JR_TLS_NAME").ok().filter(|s| !s.is_empty()),
            cert: env::var_os("JR_CERT").map(Into::into),
            key: env::var_os("JR_KEY").map(Into::into),
            site_dir: env::var_os("JR_SITE_DIR").map(Into::into),
            admin_token: token(),
            issuer_token: token(),
            observer_token: token(),
            secret: token(),
            min_port: val("JR_MIN_PORT", 49152)?,
            max_port: val("JR_MAX_PORT", 51999)?,
            capacity: 512,
            tenant_limit: 128,
            subject_limit: 8,
            ttl: 600,
            realm: "jobs-relay".into(),
            coturn: None,
        };
        cfg.validate()?;
        Ok(cfg)
    }
    pub fn save_new(&self, path: &Path) -> Result<()> {
        Self::write_private(self, path)
    }
    pub(crate) fn write_private(value: &impl Serialize, path: &Path) -> Result<()> {
        let mut opts = fs::OpenOptions::new();
        opts.create_new(true).write(true);
        #[cfg(unix)]
        {
            use std::os::unix::fs::OpenOptionsExt;
            opts.mode(0o600);
        }
        let mut f = opts
            .open(path)
            .context("cannot create config (never overwrites)")?;
        f.write_all(&serde_json::to_vec_pretty(value)?)?;
        f.sync_all()?;
        Ok(())
    }
    pub fn load(path: &Path) -> Result<Self> {
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            ensure!(
                fs::metadata(path)?.permissions().mode() & 0o077 == 0,
                "config must be private (0600)"
            );
        }
        let mut c: Self = serde_json::from_slice(&fs::read(path)?)?;
        if let Some(v) = env::var_os("JR_SITE_DIR") {
            c.site_dir = Some(v.into());
        }
        c.validate()?;
        Ok(c)
    }
    pub fn effective_capacity(&self) -> usize {
        let ports = usize::from(self.max_port.saturating_sub(self.min_port)) + 1;
        let listener = usize::from((self.min_port..=self.max_port).contains(&self.port));
        self.capacity.min(ports - listener)
    }
    pub fn validate(&self) -> Result<()> {
        ensure!(
            self.port > 0
                && self.api_port > 0
                && self.tls_port > 0
                && self.port != self.tls_port
                && self.port != self.api_port
                && self.tls_port != self.api_port,
            "invalid port combination"
        );
        ensure!(
            self.min_port >= 1024
                && self.max_port >= self.min_port
                && self.effective_capacity() > 0
                && self.capacity <= 65535
                && self.subject_limit > 0
                && self.tenant_limit > 0,
            "invalid quota or relay range"
        );
        ensure!(
            self.cert.is_some() == self.key.is_some() && (30..=3600).contains(&self.ttl),
            "need certificate and key together, TTL 30..3600s"
        );
        ensure!(
            self.public_ip.is_ipv4() == self.relay_ip.is_ipv4()
                && !self.public_ip.is_unspecified()
                && !self.relay_ip.is_unspecified(),
            "explicit same-family bind and advertised IP required"
        );
        if self.production {
            ensure!(
                self.cert.is_some()
                    && !self.relay_ip.is_loopback()
                    && internet_peer(self.public_ip),
                "production requires a non-loopback address, public IP and TLS"
            );
        } else {
            ensure!(
                self.relay_ip.is_loopback() && self.public_ip == self.relay_ip,
                "debug is loopback only"
            );
        }
        if let Some(name) = &self.tls_name {
            ensure!(
                self.cert.is_some()
                    && !name.ends_with('.')
                    && matches!(
                        tokio_rustls::rustls::pki_types::ServerName::try_from(name.as_str()),
                        Ok(tokio_rustls::rustls::pki_types::ServerName::DnsName(_))
                    )
                    && name
                        .bytes()
                        .all(|v| v.is_ascii_alphanumeric() || matches!(v, b'-' | b'.')),
                "JR_TLS_NAME must be a DNS name matching the certificate"
            );
        }
        for path in [&self.cert, &self.key].into_iter().flatten() {
            ensure!(
                path.is_absolute() && path.is_file(),
                "TLS paths must be absolute files"
            );
        }
        let mut keys = std::collections::HashSet::new();
        for k in [
            &self.admin_token,
            &self.issuer_token,
            &self.observer_token,
            &self.secret,
        ] {
            ensure!(
                k.len() >= 32 && k.bytes().all(|b| b.is_ascii_graphic()) && keys.insert(k),
                "use distinct keys of at least 32 characters"
            );
        }
        ensure!(
            !self.realm.is_empty() && self.realm.len() <= 128 && self.realm.is_ascii(),
            "invalid realm"
        );
        if let Some(ref c) = self.coturn {
            ensure!(
                c.secret.len() >= 32
                    && !keys.contains(&c.secret)
                    && !c.urls.is_empty()
                    && c.urls
                        .iter()
                        .all(|x| x.starts_with("turn:") || x.starts_with("turns:")),
                "invalid external provider"
            );
        }
        Ok(())
    }
    pub fn api(&self) -> SocketAddr {
        SocketAddr::from(([127, 0, 0, 1], self.api_port))
    }
    pub fn listen(&self) -> SocketAddr {
        SocketAddr::new(self.relay_ip, self.port)
    }
    pub fn endpoint(&self) -> String {
        if self.public_ip.is_ipv6() {
            format!("[{}]", self.public_ip)
        } else {
            self.public_ip.to_string()
        }
    }
    pub fn urls(&self, transport: &str) -> Result<Vec<String>> {
        let mut urls = vec![];
        for (name, prefix, suffix, port) in [
            ("udp", "turn", "udp", self.port),
            ("tcp", "turn", "tcp", self.port),
            ("tls", "turns", "tcp", self.tls_port),
        ] {
            if name == "tls" && self.cert.is_none() {
                continue;
            }
            if transport == name || transport == "all" {
                urls.push(format!(
                    "{prefix}:{}:{port}?transport={suffix}",
                    if name == "tls" {
                        self.tls_name.clone().unwrap_or_else(|| self.endpoint())
                    } else {
                        self.endpoint()
                    }
                ));
            }
        }
        if urls.is_empty() {
            bail!("unsupported transport")
        };
        Ok(urls)
    }
}
pub fn internet_peer(ip: IpAddr) -> bool {
    match ip.to_canonical() {
        IpAddr::V4(v) => {
            let [a, b, c, _] = v.octets();
            !(a == 0
                || a >= 224
                || v.is_private()
                || v.is_loopback()
                || v.is_link_local()
                || v.is_documentation()
                || (a == 100 && (64..128).contains(&b))
                || (a == 198 && matches!(b, 18 | 19))
                || (a == 192 && ((b == 0 && c == 0) || (b == 88 && c == 99)))
                || v.octets() == [168, 63, 129, 16])
        }
        IpAddr::V6(v) => {
            let s = v.segments();
            (0x2000..=0x3fff).contains(&s[0])
                && s[0] != 0x2002
                && !(s[0] == 0x2001 && (s[1] == 0xdb8 || s[1] < 0x200))
                && s[0] != 0x3fff
        }
    }
}
