use super::*;

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Begin {
    tenant: String,
    session: String,
    transport: String,
    subjects: Option<[String; 2]>,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Key {
    tenant: String,
    session: String,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Switch {
    tenant: String,
    session: String,
    generation: u32,
}

fn identify(tenant: &str, session: &str) -> std::result::Result<String, Code> {
    if !valid(tenant) || !valid(session) || tenant == crate::diagnostic::TENANT {
        return Err(Code::BAD_REQUEST);
    }
    Ok(format!(
        "{:x}",
        Sha256::digest(format!("{tenant}/{session}").as_bytes())
    ))
}
fn unavailable(_: anyhow::Error) -> Code {
    Code::SERVICE_UNAVAILABLE
}
enum Status {
    Available,
    Lost,
    Revoked,
}
impl Route {
    pub(super) fn live(&self) -> bool {
        now() < self.expires && Instant::now() < self.deadline
    }
    async fn check(&self, p: &Engine) -> Status {
        if !self.live() {
            return Status::Revoked;
        }
        let Some(node) = p.node(&self.node) else {
            return Status::Revoked;
        };
        let result = node
            .post(
                "session",
                json!({"tenant":self.tenant,"session":self.lease,"subjects":self.subjects}),
            )
            .await;
        match result {
            Ok(v) if !v["instance"].is_string() || !v["active"].is_boolean() => Status::Revoked,
            Ok(v) if v["instance"] != self.instance => Status::Lost,
            Ok(v) if v["active"] == true => Status::Available,
            Ok(_) => Status::Revoked,
            Err(e) if e.is::<std::io::Error>() || e.is::<tokio::time::error::Elapsed>() => {
                Status::Lost
            }
            Err(_) => Status::Revoked,
        }
    }
    fn description(&self, available: bool) -> Value {
        json!({"active":true,"node":self.node,"generation":self.generation,
            "expires":self.expires,"available":available})
    }
}
impl Engine {
    pub(super) fn gate(&self, id: &str) -> &tokio::sync::Mutex<()> {
        let index = u8::from_str_radix(&id[..2], 16).expect("hex hash");
        &self.gates[index as usize % self.gates.len()]
    }
    fn stop(&self, id: &str) -> Result<()> {
        self.journal.retire(id)?;
        self.map().remove(id);
        Ok(())
    }
    async fn assign(&self, id: &str, mut route: Route) -> Reply {
        let previous = route.node.clone();
        let until = Instant::now() + Duration::from_secs(4);
        let candidates = self.inspect().await;
        for s in candidates
            .into_iter()
            .filter(|s| {
                s.ready
                    && s.node.name != previous
                    && (route.transport != "tls" || s.raw["tls"] == true)
            })
            .take_while(|_| Instant::now() < until)
        {
            if !route.live() || route.expires.saturating_sub(now()) < 3 {
                return Err(Code::GONE);
            }
            route.node = s.node.name.clone();
            route.instance = s.raw["instance"]
                .as_str()
                .ok_or(Code::BAD_GATEWAY)?
                .to_owned();
            let first = route.lease.is_empty();
            route.lease = token();
            match self
                .journal
                .stage(id, &route, first, &self.spec)
                .map_err(unavailable)?
            {
                quota::Admission::Allowed => {}
                quota::Admission::Duplicate => return Err(Code::CONFLICT),
                quota::Admission::PoolFull => return Err(Code::SERVICE_UNAVAILABLE),
                quota::Admission::Tenant | quota::Admission::Subject => {
                    return Err(Code::TOO_MANY_REQUESTS)
                }
            }
            let answer=s.node.post("lease",json!({"tenant":route.tenant,"session":route.lease,
                "transport":route.transport,"instance":route.instance,"accept_until":now()+5,"expires":route.expires,"subjects":route.subjects})).await;
            let Some(v) = answer.ok().filter(|v| {
                v["instance"] == route.instance
                    && v["expires"]
                        .as_u64()
                        .is_some_and(|e| e <= route.expires && e > now())
                    && v["peers"].as_array().is_some_and(|a| {
                        a.len() == 2
                            && a.iter().all(|x| {
                                x["iceTransportPolicy"] == "relay" && x["expires"] == v["expires"]
                            })
                    })
            }) else {
                self.journal
                    .reset_retries(&route.lease)
                    .map_err(unavailable)?;
                continue;
            };
            if !route.live() {
                return Err(Code::GONE);
            }
            route.expires = v["expires"].as_u64().unwrap();
            route.deadline = route
                .deadline
                .min(Instant::now() + Duration::from_secs(route.expires.saturating_sub(now())));
            let mut response = route.description(true);
            response["peers"] = v["peers"].clone();
            {
                let mut sessions = self.map();
                if sessions.len() >= 4096 && !sessions.contains_key(id) {
                    self.journal
                        .reset_retries(&route.lease)
                        .map_err(unavailable)?;
                    return Err(Code::SERVICE_UNAVAILABLE);
                }
                self.journal
                    .activate(id, &route.lease, route.expires)
                    .map_err(unavailable)?;
                sessions.insert(id.to_owned(), route);
            }
            // Never discard a committed credential pair because an old lease could not be closed.
            if self.cleanup(Some(id)).await.is_err() {
                eprintln!("lease cleanup pending, journal check required");
            }
            response["pending"] = json!(self.journal.count(Some(id)).ok());
            return Ok(Json(response));
        }
        Err(Code::SERVICE_UNAVAILABLE)
    }
}
pub(super) async fn start(State(p): State<Pool>, h: HeaderMap, Json(req): Json<Begin>) -> Reply {
    let _permit_tenant = p.access(&h, &req.tenant).await?;
    let _permit = p
        .capacity
        .try_acquire()
        .map_err(|_| Code::TOO_MANY_REQUESTS)?;
    let id = identify(&req.tenant, &req.session)?;
    if !matches!(req.transport.as_str(), "udp" | "tcp" | "tls") {
        return Err(Code::BAD_REQUEST);
    }
    let subjects = match req.subjects {
        Some([a, b]) if a != b && valid(&a) && valid(&b) => [a, b],
        None if !p.spec.production => ["A".into(), "B".into()],
        _ => return Err(Code::BAD_REQUEST),
    };
    let _operation = p.gate(&id).lock().await;
    let cutoff = _permit_tenant.expires;
    if p.map().len() >= 4096 {
        return Err(Code::SERVICE_UNAVAILABLE);
    }
    if p.journal.used(&id).map_err(unavailable)? {
        return Err(Code::CONFLICT);
    }
    let route = Route {
        node: String::new(),
        instance: String::new(),
        tenant: req.tenant,
        lease: String::new(),
        transport: req.transport,
        subjects,
        generation: 1,
        expires: cutoff,
        deadline: _permit_tenant.deadline,
    };
    p.assign(&id, route).await
}
pub(super) async fn session(State(p): State<Pool>, h: HeaderMap, Json(req): Json<Key>) -> Reply {
    let _permit_tenant = p.access(&h, &req.tenant).await?;
    let id = identify(&req.tenant, &req.session)?;
    let _operation = p.gate(&id).lock().await;
    let current = p.map().get(&id).cloned();
    if let Some(route) = current {
        let state = route.check(&p).await;
        if !matches!(state, Status::Revoked) && route.live() {
            return Ok(Json(route.description(matches!(state, Status::Available))));
        }
        p.stop(&id).map_err(unavailable)?;
    }
    Ok(Json(json!({"active":false})))
}
pub(super) async fn switch(State(p): State<Pool>, h: HeaderMap, Json(req): Json<Switch>) -> Reply {
    let _permit_tenant = p.access(&h, &req.tenant).await?;
    let _permit = p
        .capacity
        .try_acquire()
        .map_err(|_| Code::TOO_MANY_REQUESTS)?;
    let id = identify(&req.tenant, &req.session)?;
    let _operation = p.gate(&id).lock().await;
    let mut route = p.map().get(&id).cloned().ok_or(Code::GONE)?;
    if route.generation != req.generation || route.generation >= 4 {
        return Err(Code::CONFLICT);
    }
    if matches!(route.check(&p).await, Status::Revoked) {
        p.stop(&id).map_err(unavailable)?;
        return Err(Code::GONE);
    }
    route.expires = route.expires.min(_permit_tenant.expires);
    route.deadline = route.deadline.min(_permit_tenant.deadline);
    route.generation += 1;
    p.assign(&id, route).await
}
pub(super) async fn revoke(State(p): State<Pool>, h: HeaderMap, Json(req): Json<Key>) -> Reply {
    let _permit_tenant = p.access(&h, &req.tenant).await?;
    let id = identify(&req.tenant, &req.session)?;
    let _operation = p.gate(&id).lock().await;
    // A cancellation arriving before start must also block a delayed issuance.
    p.journal
        .claim(&id, now() + p.spec.ttl)
        .map_err(unavailable)?;
    p.stop(&id).map_err(unavailable)?;
    let closed = p.cleanup(Some(&id)).await.map_err(unavailable)?;
    Ok(Json(
        p.journal.revocation(&id, closed).map_err(unavailable)?,
    ))
}
