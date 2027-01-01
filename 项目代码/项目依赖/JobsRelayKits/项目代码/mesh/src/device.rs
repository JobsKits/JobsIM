use anyhow::{Context, Result, ensure};
use base64::{Engine, engine::general_purpose::STANDARD};
use boringtun::x25519::{PublicKey, StaticSecret};
use ring::{
    digest,
    rand::{SecureRandom, SystemRandom},
    signature::{self, Ed25519KeyPair, KeyPair},
};
use serde::{Deserialize, Serialize};
use std::{
    fs::OpenOptions,
    io::{Read, Write},
    path::Path,
};

pub(crate) fn random() -> Result<[u8; 32]> {
    let mut bytes = [0; 32];
    SystemRandom::new()
        .fill(&mut bytes)
        .map_err(|_| anyhow::anyhow!("OS entropy unavailable"))?;
    Ok(bytes)
}

pub fn encode(bytes: impl AsRef<[u8]>) -> String {
    STANDARD.encode(bytes)
}

pub fn decode_key(s: &str) -> Result<[u8; 32]> {
    STANDARD
        .decode(s)
        .context("invalid key encoding")?
        .try_into()
        .map_err(|_| anyhow::anyhow!("invalid key length"))
}

pub(crate) fn digest_invite(token: &str) -> String {
    encode(digest::digest(&digest::SHA256, token.as_bytes()))
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Enrollment {
    pub device: String,
    pub invite: String,
    pub identity: String,
    pub wireguard: String,
    pub signature: String,
}

impl Enrollment {
    fn body(&self) -> Result<Vec<u8>> {
        Ok(serde_json::to_vec(&(
            "JobsRelayKits/device/v1",
            &self.device,
            &self.invite,
            &self.identity,
            &self.wireguard,
        ))?)
    }
    pub(crate) fn verify(&self) -> Result<()> {
        signature::UnparsedPublicKey::new(&signature::ED25519, decode_key(&self.identity)?)
            .verify(&self.body()?, &STANDARD.decode(&self.signature)?)
            .map_err(|_| anyhow::anyhow!("invalid device proof"))
    }
}

pub struct Keys {
    identity: Ed25519KeyPair,
    pub(crate) tunnel: StaticSecret,
}

impl Keys {
    fn from_seeds(identity: [u8; 32], tunnel: [u8; 32]) -> Result<Self> {
        Ok(Self {
            identity: Ed25519KeyPair::from_seed_unchecked(&identity)
                .map_err(|_| anyhow::anyhow!("invalid identity"))?,
            tunnel: tunnel.into(),
        })
    }
    pub fn new() -> Result<Self> {
        Self::from_seeds(random()?, random()?)
    }
    pub fn create(path: &Path) -> Result<Self> {
        let (identity, tunnel) = (random()?, random()?);
        let mut options = OpenOptions::new();
        options.write(true).create_new(true);
        #[cfg(unix)]
        {
            use std::os::unix::fs::OpenOptionsExt;
            options.mode(0o600);
        }
        let mut file = options.open(path)?;
        file.write_all(&identity)?;
        file.write_all(&tunnel)?;
        file.sync_all()?;
        Self::from_seeds(identity, tunnel)
    }
    pub fn load(path: &Path) -> Result<Self> {
        let mut file = std::fs::File::open(path)?;
        let meta = file.metadata()?;
        ensure!(meta.is_file() && meta.len() == 64, "invalid local key file");
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            ensure!(
                meta.permissions().mode() & 0o077 == 0,
                "key file must be owner-only"
            );
        }
        let (mut identity, mut tunnel) = ([0; 32], [0; 32]);
        file.read_exact(&mut identity)?;
        file.read_exact(&mut tunnel)?;
        Self::from_seeds(identity, tunnel)
    }
    pub fn public(&self) -> String {
        encode(PublicKey::from(&self.tunnel).as_bytes())
    }
    pub fn enroll(&self, device: &str, invite: &str) -> Result<Enrollment> {
        let mut r = Enrollment {
            device: device.into(),
            invite: invite.into(),
            identity: encode(self.identity.public_key().as_ref()),
            wireguard: self.public(),
            signature: String::new(),
        };
        r.signature = encode(self.identity.sign(&r.body()?).as_ref());
        Ok(r)
    }
}
