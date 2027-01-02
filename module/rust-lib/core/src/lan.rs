use crate::desk::Desk;
use crate::places::{Place, Places};
use crate::room::NAME_MAX_CHARS;
use crate::tally::Tally;
use crate::wire::{self, Sample};
use ed25519_dalek::{Signature, Signer, SigningKey, Verifier, VerifyingKey};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::BTreeMap;
use std::net::{IpAddr, Ipv4Addr, SocketAddr, SocketAddrV4, ToSocketAddrs, UdpSocket};

pub const PORT: u16 = 47_806;
pub const PORTS: u16 = 8;
pub const GROUP: Ipv4Addr = Ipv4Addr::new(239, 255, 71, 87);
pub const DATAGRAM_MAX: usize = 1200;
pub const LIVE_MS: u64 = 3_000;
pub const MATES_MAX: usize = 64;
pub const FRIENDS_MAX: usize = 32;
pub const HOPS: u32 = 64;
const MAGIC: &[u8; 4] = b"GWL1";
const DOMAIN: &[u8] = b"glassworks/lan/v1";
const TAG: &[u8] = b"glassworks/lan/world/v1";
const ASK: &[u8] = b"glassworks/lan/ask/v1";
const HEAD: usize = 4 + 8 + 32 + 64;
const HELLO_MS: u64 = 2_000;
const EAGER_MS: u64 = 400;
const EAGER: u32 = 5;
const GREET_MS: u64 = 1_000;
const FORGET_MS: u64 = 30_000;
const GATE_PER_S: f64 = 80.0;
const GATE_BURST: f64 = 160.0;
const GATES_MAX: usize = 256;
const ALL_PER_S: f64 = 2_000.0;
const SERVED_PER_S: f64 = 400.0;
const FRESH_MS: u64 = 120_000;
const SEEN_MS: u64 = 10_000;
const RULES_MS: u64 = 4_000;

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "t", rename_all = "lowercase")]
pub enum Frame {
    Hello {
        sid: u64,
    },
    Greet {
        sid: u64,
        ask: u64,
        echo: u64,
        seq: u64,
    },
    Pos {
        sid: u64,
        seq: u64,
        time: u64,
        at: Sample,
        name: String,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        extra: Vec<(u64, Value)>,
    },
    Peers {
        sid: u64,
        at: Vec<Ipv4Addr>,
    },
    Bye {
        sid: u64,
        seq: u64,
    },
    Say {
        sid: u64,
        seq: u64,
        text: String,
    },
    Vouch {
        sid: u64,
        feat: String,
        at: u64,
    },
    Vouched {
        sid: u64,
        feat: String,
        at: u64,
        secs: u64,
        metres: u64,
        sig: String,
    },
    Rules {
        sid: u64,
        claims: bool,
        #[serde(default)]
        time: u64,
    },
    Claim {
        sid: u64,
        text: String,
    },
    Verdict {
        sid: u64,
        text: String,
    },
    Place {
        sid: u64,
        ask: u64,
    },
    Placed {
        sid: u64,
        ask: u64,
        place: Option<Place>,
    },
}

#[derive(Debug, PartialEq)]
pub enum Event {
    Pos {
        id: String,
        name: String,
        seq: u64,
        time: u64,
        at: Sample,
        extra: Vec<(u64, Value)>,
    },
    Bye {
        id: String,
        seq: u64,
    },
    Say {
        id: String,
        text: String,
    },
    Vouch {
        id: String,
        feat: String,
        at: u64,
    },
    Vouched {
        server: String,
        feat: String,
        at: u64,
        seen: (u64, u64, String),
    },
    Rules {
        claims: bool,
        time: u64,
    },
    Claim {
        id: String,
        text: String,
    },
    Verdict {
        server: String,
        text: String,
    },
    Place {
        id: String,
        ask: u64,
    },
    Placed {
        ask: u64,
        place: Option<Place>,
    },
}

#[derive(Debug, Clone)]
pub struct Config {
    pub bind: SocketAddr,
    pub span: u16,
    pub hello: Vec<Ipv4Addr>,
    pub loopback: bool,
}

impl Config {
    pub fn lan() -> Self {
        Self {
            bind: (Ipv4Addr::UNSPECIFIED, PORT).into(),
            span: PORTS,
            hello: vec![GROUP, Ipv4Addr::BROADCAST],
            loopback: false,
        }
    }

    pub fn loopback() -> Self {
        Self {
            bind: (Ipv4Addr::LOCALHOST, PORT).into(),
            span: PORTS,
            hello: vec![Ipv4Addr::LOCALHOST],
            loopback: true,
        }
    }

    pub fn from_env() -> Option<Self> {
        match std::env::var("GLASSWORKS_LAN").as_deref() {
            Ok("off") => None,
            Ok("loopback") => Some(Self::loopback()),
            _ => Some(Self::lan()),
        }
    }

    pub fn ports(&self) -> impl Iterator<Item = u16> {
        let first = self.bind.port();
        (0..self.span).map(move |n| first.wrapping_add(n))
    }
}

pub fn near(ip: IpAddr, loopback: bool) -> bool {
    match ip {
        IpAddr::V4(ip) => ip.is_private() || ip.is_link_local() || loopback && ip.is_loopback(),
        IpAddr::V6(_) => false,
    }
}

pub fn open(config: &Config) -> std::io::Result<UdpSocket> {
    let ip = config.bind.ip();
    let taken = config
        .ports()
        .find_map(|port| UdpSocket::bind((ip, port)).ok());
    let socket = taken.map_or_else(|| UdpSocket::bind((ip, 0)), Ok)?;
    socket.set_ttl(HOPS)?;
    socket.set_multicast_ttl_v4(1)?;
    socket.set_broadcast(true)?;
    socket.set_read_timeout(Some(std::time::Duration::from_millis(100)))?;
    Ok(socket)
}

pub fn listen(socket: &UdpSocket, on: bool) {
    let _ = if on {
        socket.join_multicast_v4(&GROUP, &Ipv4Addr::UNSPECIFIED)
    } else {
        socket.leave_multicast_v4(&GROUP, &Ipv4Addr::UNSPECIFIED)
    };
}

pub fn source(to: SocketAddr) -> Option<IpAddr> {
    let probe = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0)).ok()?;
    probe.set_broadcast(true).ok()?;
    probe.connect(to).ok()?;
    Some(probe.local_addr().ok()?.ip())
}

pub fn addresses(text: &str) -> Result<Vec<String>, String> {
    let split = |c: char| c == ',' || c == ';' || c.is_whitespace();
    text.split(split)
        .filter(|one| !one.is_empty())
        .map(|one| address(one).ok_or_else(|| one.chars().take(60).collect()))
        .collect()
}

fn address(text: &str) -> Option<String> {
    let text = text.split_once("://").map_or(text, |(_, rest)| rest);
    let text = text.split(['/', '?', '#']).next()?;
    let (host, port) = match text.rsplit_once(':') {
        Some((host, port)) => (host, Some(port.parse::<u16>().ok().filter(|p| *p > 0)?)),
        None => (text, None),
    };
    let fits = |c: char| c.is_ascii_alphanumeric() || matches!(c, '-' | '.' | '_');
    if host.is_empty() || host.len() > 253 || !host.chars().all(fits) {
        return None;
    }
    Some(port.map_or_else(|| host.to_owned(), |port| format!("{host}:{port}")))
}

pub fn is_name(one: &str) -> bool {
    one.parse::<Ipv4Addr>().is_err() && one.parse::<SocketAddrV4>().is_err()
}

pub fn look_up(one: &str) -> Option<String> {
    if !is_name(one) {
        return Some(one.to_owned());
    }
    let full = if one.contains(':') {
        one.to_owned()
    } else {
        format!("{one}:{PORT}")
    };
    let mut found = full.to_socket_addrs().into_iter().flatten();
    found
        .find(SocketAddr::is_ipv4)
        .map(|addr| addr.to_string())
        .or_else(|| ask_system(&full))
}

fn ask_system(full: &str) -> Option<String> {
    let (host, port) = full.rsplit_once(':')?;
    let mut command = std::process::Command::new("getent");
    let out = command.args(["ahostsv4", host]).output().ok()?;
    let ip = first_address(&String::from_utf8_lossy(&out.stdout))?;
    Some(format!("{ip}:{port}"))
}

fn first_address(text: &str) -> Option<Ipv4Addr> {
    text.split_whitespace().find_map(|word| word.parse().ok())
}

fn server(text: &str) -> Option<SocketAddr> {
    if let Ok(addr) = text.parse::<SocketAddrV4>() {
        return Some(addr.into());
    }
    let ip = text.parse::<Ipv4Addr>().ok()?;
    let first = ip.octets()[0];
    let public = !near(ip.into(), true) && first != 0 && first < 224;
    public.then(|| (ip, PORT).into())
}

pub fn serve(
    socket: &UdpSocket,
    mut lan: Lan,
    mut tally: Tally,
    mut desk: Desk,
    clock: fn() -> u64,
) -> std::io::Result<()> {
    socket.set_read_timeout(Some(std::time::Duration::from_millis(100)))?;
    lan.open = true;
    lan.wake(true);
    let mut buffer = [0u8; 2048];
    let (mut ticked, mut players, mut ruled) = (0, 0, 0);
    loop {
        let got = socket.recv_from(&mut buffer);
        let now = clock();
        if let Ok((size, from)) = got {
            let bytes = &buffer[..size];
            let (out, event) = lan.hear(from, bytes, now);
            for (to, bytes) in out {
                let _ = socket.send_to(&bytes, to);
            }
            if let Some(Event::Pos { id, at, .. }) = &event {
                tally.saw(id, at, now);
                if let Some(places) = &mut lan.places {
                    places.saw(id, at, now);
                }
            }
            if let (Some(Event::Bye { id, .. }), Some(places)) = (&event, &mut lan.places) {
                places.left(id);
            }
            if let (Some(Event::Place { id, ask }), Some(places)) = (&event, &lan.places) {
                let answer = Frame::Placed {
                    sid: lan.sid,
                    ask: *ask,
                    place: places.before(id),
                };
                let _ = socket.send_to(&lan.frame(&answer), from);
            }
            if let Some(Event::Vouch { id, feat, at }) = &event {
                let seen = tally.vouch(&lan.key, &lan.world, id, feat, *at, now);
                if let Some((secs, metres, sig)) = seen {
                    let answer = Frame::Vouched {
                        sid: lan.sid,
                        feat: feat.clone(),
                        at: *at,
                        secs,
                        metres,
                        sig,
                    };
                    let _ = socket.send_to(&lan.frame(&answer), from);
                }
            }
            if let Some(Event::Claim { id, text }) = &event {
                let judged = desk
                    .on(now)
                    .then(|| desk.claim(&lan.key, id, text.as_bytes()))
                    .flatten();
                if let Some((verdict, news)) = judged {
                    let bytes = lan.verdict(&verdict);
                    let _ = socket.send_to(&bytes, from);
                    for to in lan.others(id, now).into_iter().filter(|_| news) {
                        let _ = socket.send_to(&bytes, to);
                    }
                }
            }
            if let Some(Event::Pos { id, .. } | Event::Bye { id, .. } | Event::Say { id, .. }) =
                event
            {
                for to in lan.others(&id, now) {
                    let _ = socket.send_to(bytes, to);
                }
            }
        }
        if now.saturating_sub(ticked) >= 100 {
            ticked = now;
            tally.save(now);
            if let Some(places) = &mut lan.places {
                places.tick(now);
            }
            for (to, bytes) in lan.tick(now).1 {
                let _ = socket.send_to(&bytes, to);
            }
            if now.saturating_sub(ruled) >= RULES_MS {
                ruled = now;
                let claims = desk.on(now);
                let rules = Frame::Rules {
                    sid: lan.sid,
                    claims,
                    time: now,
                };
                let first = desk.first(&lan.key).filter(|_| claims);
                for (to, bytes) in lan.to_all(&rules, now) {
                    let _ = socket.send_to(&bytes, to);
                    if let Some(first) = &first {
                        let _ = socket.send_to(&lan.verdict(first), to);
                    }
                }
            }
            if players != lan.reach(now) {
                players = lan.reach(now);
                println!("players: {players}");
            }
        }
    }
}

fn tag(world: &str) -> [u8; 8] {
    let hash = wire::tagged(TAG, &[world.as_bytes()]);
    hash[..8].try_into().expect("eight bytes")
}

pub fn seal(key: &SigningKey, world: &str, frame: &Frame) -> Vec<u8> {
    let body = serde_json::to_vec(frame).expect("a frame always serializes");
    let digest = wire::tagged(DOMAIN, &[world.as_bytes(), &body]);
    let mut out = Vec::with_capacity(HEAD + body.len());
    out.extend_from_slice(MAGIC);
    out.extend_from_slice(&tag(world));
    out.extend_from_slice(key.verifying_key().as_bytes());
    out.extend_from_slice(&key.sign(&digest).to_bytes());
    out.extend_from_slice(&body);
    out
}

fn sender(bytes: &[u8], world_tag: &[u8; 8]) -> Option<[u8; 32]> {
    if bytes.len() <= HEAD
        || bytes.len() > DATAGRAM_MAX
        || &bytes[..4] != MAGIC
        || &bytes[4..12] != world_tag
    {
        return None;
    }
    bytes[12..44].try_into().ok()
}

pub fn unseal(bytes: &[u8], world: &str) -> Option<(String, Frame)> {
    let key = sender(bytes, &tag(world))?;
    let body = &bytes[HEAD..];
    let signature = Signature::from_slice(&bytes[44..HEAD]).ok()?;
    let verifier = VerifyingKey::from_bytes(&key).ok()?;
    let digest = wire::tagged(DOMAIN, &[world.as_bytes(), body]);
    if verifier.is_weak() || verifier.verify(&digest, &signature).is_err() {
        return None;
    }
    Some((hex::encode(key), serde_json::from_slice(body).ok()?))
}

struct Gate {
    tokens: f64,
    at: u64,
}

impl Gate {
    fn take(&mut self, now: u64, per_s: f64, burst: f64) -> bool {
        let gained = now.saturating_sub(self.at) as f64 * per_s / 1000.0;
        self.at = self.at.max(now);
        self.tokens = (self.tokens + gained).min(burst);
        if self.tokens < 1.0 {
            return false;
        }
        self.tokens -= 1.0;
        true
    }
}

struct Mate {
    addr: SocketAddr,
    sid: u64,
    sure: bool,
    heard: u64,
    greeted: u64,
    probed: u64,
    ask: u64,
    theirs: u64,
    echoed: u64,
    greet_seq: u64,
    pos_seq: u64,
}

pub struct Lan {
    key: SigningKey,
    world: String,
    tag: [u8; 8],
    me: [u8; 32],
    sid: u64,
    loopback: bool,
    active: bool,
    quiet: bool,
    hello_at: u64,
    hellos: u32,
    greet_seq: u64,
    asked: u64,
    mates: BTreeMap<String, Mate>,
    gates: BTreeMap<IpAddr, Gate>,
    all: Gate,
    friends: Vec<Ipv4Addr>,
    told: BTreeMap<Ipv4Addr, u64>,
    open: bool,
    hub: Option<SocketAddr>,
    through: BTreeMap<String, (u64, u64)>,
    places: Option<Places>,
}

pub type Out = Vec<(SocketAddr, Vec<u8>)>;

impl Lan {
    pub fn new(key: SigningKey, world: &str, sid: u64, loopback: bool) -> Self {
        Self {
            me: *key.verifying_key().as_bytes(),
            key,
            world: world.to_owned(),
            tag: tag(world),
            sid,
            loopback,
            active: false,
            quiet: false,
            hello_at: 0,
            hellos: 0,
            greet_seq: 0,
            asked: 0,
            mates: BTreeMap::new(),
            gates: BTreeMap::new(),
            all: Gate {
                tokens: ALL_PER_S,
                at: 0,
            },
            friends: Vec::new(),
            told: BTreeMap::new(),
            open: false,
            hub: None,
            through: BTreeMap::new(),
            places: None,
        }
    }

    pub fn keeping(mut self, places: Places) -> Self {
        self.places = Some(places);
        self
    }

    pub fn befriend<'a>(&mut self, list: impl IntoIterator<Item = &'a str>) -> Vec<String> {
        let mut refused = Vec::new();
        self.friends.clear();
        self.told.clear();
        self.through.clear();
        let before = self.hub.take();
        for text in list {
            if let Some(hub) = server(text.trim()) {
                if self.hub.is_some_and(|old| old != hub) {
                    refused.push(text.trim().chars().take(40).collect());
                } else {
                    self.hub = Some(hub);
                }
                continue;
            }
            match text.trim().parse::<Ipv4Addr>() {
                Ok(ip) if self.friends.contains(&ip) => {}
                Ok(ip) if near(ip.into(), self.loopback) && self.friends.len() < FRIENDS_MAX => {
                    self.friends.push(ip);
                }
                _ => refused.push(text.trim().chars().take(40).collect()),
            }
        }
        if before != self.hub {
            self.mates.retain(|_, mate| Some(mate.addr) != before);
        }
        self.hellos = 0;
        self.hello_at = 0;
        refused
    }

    pub fn far(&self) -> Vec<Ipv4Addr> {
        if self.quiet {
            return Vec::new();
        }
        let told = self.told.keys().filter(|ip| !self.friends.contains(ip));
        self.friends.iter().chain(told).copied().collect()
    }

    pub fn hub(&self) -> Option<SocketAddr> {
        self.hub
    }

    pub fn served(&self, now: u64) -> bool {
        self.live(now).any(|(_, mate)| Some(mate.addr) == self.hub)
    }

    pub fn players(&self, now: u64) -> usize {
        let through = self
            .through
            .iter()
            .filter(|(id, (_, at))| now.saturating_sub(*at) < SEEN_MS && !self.reaches(id, now))
            .count();
        through + self.reach(now) - usize::from(self.served(now))
    }

    fn allowed(&self, addr: SocketAddr) -> bool {
        self.open || self.hub == Some(addr) || near(addr.ip(), self.loopback)
    }

    fn relayed(&mut self, id: &str, from: SocketAddr, seq: u64, now: u64) -> bool {
        let full = self.through.len() >= MATES_MAX && !self.through.contains_key(id);
        if self.hub != Some(from) || !self.served(now) || seq.abs_diff(now) > FRESH_MS || full {
            return false;
        }
        let last = self.through.entry(id.to_owned()).or_insert((0, now));
        if seq <= last.0 {
            return false;
        }
        *last = (seq, now);
        true
    }

    fn others(&self, id: &str, now: u64) -> Vec<SocketAddr> {
        self.live(now)
            .filter(|(other, _)| *other != id)
            .map(|(_, mate)| mate.addr)
            .collect()
    }

    fn verdict(&self, text: &[u8]) -> Vec<u8> {
        self.frame(&Frame::Verdict {
            sid: self.sid,
            text: String::from_utf8_lossy(text).into_owned(),
        })
    }

    pub fn claim(&self, text: &[u8], now: u64) -> Option<(SocketAddr, Vec<u8>)> {
        let hub = self.hub.filter(|_| self.served(now))?;
        let frame = Frame::Claim {
            sid: self.sid,
            text: String::from_utf8_lossy(text).into_owned(),
        };
        Some((hub, self.frame(&frame)))
    }

    pub fn place(&self, ask: u64, now: u64) -> Option<(SocketAddr, Vec<u8>)> {
        let hub = self.hub.filter(|_| self.served(now))?;
        Some((hub, self.frame(&Frame::Place { sid: self.sid, ask })))
    }

    fn introduce(&self, now: u64) -> Out {
        if self.open {
            return Vec::new();
        }
        let live: Vec<(SocketAddr, Ipv4Addr)> = self
            .live(now)
            .filter(|(_, mate)| Some(mate.addr) != self.hub)
            .filter_map(|(_, mate)| match mate.addr.ip() {
                IpAddr::V4(ip) => Some((mate.addr, ip)),
                IpAddr::V6(_) => None,
            })
            .collect();
        let same = |a: Ipv4Addr, b: Ipv4Addr| a != b && a.octets()[..2] == b.octets()[..2];
        let mut out = Vec::new();
        for (addr, ip) in &live {
            let others = live.iter().map(|(_, other)| *other);
            let mut at: Vec<Ipv4Addr> = others.filter(|other| same(*other, *ip)).collect();
            at.sort_unstable();
            at.dedup();
            at.truncate(FRIENDS_MAX);
            if !at.is_empty() {
                out.push((*addr, self.frame(&Frame::Peers { sid: self.sid, at })));
            }
        }
        out
    }

    pub fn wake(&mut self, active: bool) {
        self.active = active;
        self.quiet = false;
        self.hellos = 0;
        self.hello_at = 0;
    }

    pub fn watch(&mut self) {
        self.wake(true);
        self.quiet = true;
        let hub = self.hub;
        self.mates.retain(|_, mate| Some(mate.addr) == hub);
    }

    pub fn quiet(&self) -> bool {
        self.quiet
    }

    fn frame(&self, frame: &Frame) -> Vec<u8> {
        seal(&self.key, &self.world, frame)
    }

    fn greet(
        &mut self,
        id: &str,
        to: Option<SocketAddr>,
        now: u64,
    ) -> Option<(SocketAddr, Vec<u8>)> {
        self.greet_seq = now.max(self.greet_seq + 1);
        let (sid, seq) = (self.sid, self.greet_seq);
        let mate = self.mates.get_mut(id)?;
        match to {
            Some(_) => mate.probed = now,
            None => {
                mate.greeted = now;
                mate.echoed = mate.theirs;
            }
        }
        let (addr, ask, echo) = (to.unwrap_or(mate.addr), mate.ask, mate.theirs);
        let frame = Frame::Greet {
            sid,
            ask,
            echo,
            seq,
        };
        Some((addr, self.frame(&frame)))
    }

    pub fn tick(&mut self, now: u64) -> (bool, Out) {
        self.mates
            .retain(|_, mate| now.saturating_sub(mate.heard) < FORGET_MS);
        self.gates
            .retain(|_, gate| now.saturating_sub(gate.at) < FORGET_MS);
        self.told
            .retain(|_, at| now.saturating_sub(*at) < FORGET_MS);
        self.through
            .retain(|_, (_, at)| now.saturating_sub(*at) < FRESH_MS);
        if !self.active {
            return (false, Vec::new());
        }
        let every = if self.hellos < EAGER {
            EAGER_MS
        } else {
            HELLO_MS
        };
        let hello = now.saturating_sub(self.hello_at) >= every;
        if hello {
            self.hello_at = now;
            self.hellos += 1;
        }
        let due: Vec<String> = self
            .mates
            .iter()
            .filter(|(_, mate)| now.saturating_sub(mate.greeted) >= GREET_MS)
            .map(|(id, _)| id.clone())
            .collect();
        let mut out: Out = due
            .iter()
            .filter_map(|id| self.greet(id, None, now))
            .collect();
        if hello {
            out.extend(self.introduce(now));
        }
        (hello, out)
    }

    pub fn hello(&self) -> Vec<u8> {
        self.frame(&Frame::Hello { sid: self.sid })
    }

    fn admit(&mut self, from: SocketAddr, now: u64) -> bool {
        if self.hub == Some(from) || self.open && from.ip().is_loopback() {
            return self.all.take(now, ALL_PER_S, ALL_PER_S);
        }
        if self.quiet
            || !self.allowed(from)
            || !self.gates.contains_key(&from.ip()) && self.gates.len() >= GATES_MAX
        {
            return false;
        }
        let gate = self.gates.entry(from.ip()).or_insert(Gate {
            tokens: GATE_BURST,
            at: now,
        });
        let per_s = if self.open { SERVED_PER_S } else { GATE_PER_S };
        gate.take(now, per_s, GATE_BURST.max(per_s)) && self.all.take(now, ALL_PER_S, ALL_PER_S)
    }

    fn meet(&mut self, id: &str, from: SocketAddr, sid: u64, now: u64) -> bool {
        if self.mates.contains_key(id) {
            return true;
        }
        if self.mates.len() >= MATES_MAX {
            let stale = self
                .mates
                .iter()
                .filter(|(_, mate)| !mate.sure || now.saturating_sub(mate.heard) >= LIVE_MS)
                .min_by_key(|(_, mate)| mate.heard)
                .map(|(id, _)| id.clone());
            match stale {
                Some(stale) => self.mates.remove(&stale),
                None => return false,
            };
        }
        self.asked += 1;
        let secret = self.key.to_bytes();
        let parts: [&[u8]; 4] = [
            &secret,
            &self.sid.to_le_bytes(),
            id.as_bytes(),
            &self.asked.to_le_bytes(),
        ];
        let ask = wire::tagged(ASK, &parts);
        let mate = Mate {
            addr: from,
            sid,
            sure: false,
            heard: now,
            greeted: 0,
            probed: 0,
            ask: u64::from_le_bytes(ask[..8].try_into().expect("eight bytes")),
            theirs: 0,
            echoed: 0,
            greet_seq: 0,
            pos_seq: 0,
        };
        self.mates.insert(id.to_owned(), mate);
        true
    }

    pub fn hear(&mut self, from: SocketAddr, bytes: &[u8], now: u64) -> (Out, Option<Event>) {
        let mut out = Vec::new();
        if !self.active || sender(bytes, &self.tag).is_none_or(|key| key == self.me) {
            return (out, None);
        }
        if !self.admit(from, now) {
            return (out, None);
        }
        let Some((id, frame)) = unseal(bytes, &self.world) else {
            return (out, None);
        };
        match frame {
            Frame::Hello { sid } => {
                if !self.meet(&id, from, sid, now) {
                    return (out, None);
                }
                let mate = self.mates.get_mut(&id).expect("just met");
                if !mate.sure {
                    mate.addr = from;
                    mate.sid = sid;
                    mate.heard = now;
                    if now.saturating_sub(mate.greeted) >= EAGER_MS {
                        out.extend(self.greet(&id, None, now));
                    }
                } else if (mate.addr != from || mate.sid != sid)
                    && now.saturating_sub(mate.probed) >= GREET_MS
                {
                    out.extend(self.greet(&id, Some(from), now));
                }
                (out, None)
            }
            Frame::Greet {
                sid,
                ask,
                echo,
                seq,
            } => {
                if !self.meet(&id, from, sid, now) {
                    return (out, None);
                }
                let mate = self.mates.get_mut(&id).expect("just met");
                if seq <= mate.greet_seq {
                    return (out, None);
                }
                mate.greet_seq = seq.min(now);
                if echo == mate.ask {
                    if mate.sid != sid {
                        mate.pos_seq = 0;
                    }
                    mate.sure = true;
                    mate.sid = sid;
                    mate.addr = from;
                    mate.heard = now;
                    mate.theirs = ask;
                } else if !mate.sure {
                    mate.sid = sid;
                    mate.addr = from;
                    mate.heard = now;
                    mate.theirs = ask;
                } else {
                    if now.saturating_sub(mate.probed) >= GREET_MS {
                        out.extend(self.greet(&id, Some(from), now));
                    }
                    return (out, None);
                }
                let wait = if echo == mate.ask { GREET_MS } else { EAGER_MS };
                if mate.echoed != mate.theirs || now.saturating_sub(mate.greeted) >= wait {
                    out.extend(self.greet(&id, None, now));
                }
                (out, None)
            }
            Frame::Pos {
                sid,
                seq,
                time,
                at,
                name,
                extra,
            } => {
                if let Some(mate) = self.known(&id, from, sid, seq) {
                    mate.heard = now;
                    mate.pos_seq = seq;
                } else if !self.relayed(&id, from, seq, now) {
                    return (out, None);
                }
                let name = name.chars().take(NAME_MAX_CHARS).collect();
                let event = Event::Pos {
                    id,
                    name,
                    seq,
                    time,
                    at,
                    extra,
                };
                (out, Some(event))
            }
            Frame::Peers { sid, at } => {
                let proven = |mate: &Mate| mate.sure && mate.sid == sid && mate.addr == from;
                if self.mates.get(&id).is_some_and(proven) {
                    for ip in at.into_iter().take(FRIENDS_MAX) {
                        let room = self.told.len() < FRIENDS_MAX || self.told.contains_key(&ip);
                        if room && near(ip.into(), self.loopback) {
                            self.told.insert(ip, now);
                        }
                    }
                }
                (out, None)
            }
            Frame::Say { sid, seq, text } => {
                if let Some(mate) = self.known(&id, from, sid, seq) {
                    mate.heard = now;
                    mate.pos_seq = seq;
                } else if !self.relayed(&id, from, seq, now) {
                    return (out, None);
                }
                (out, Some(Event::Say { id, text }))
            }
            Frame::Vouch { sid, feat, at } => {
                let known = self.open && self.sure(&id, from, sid);
                (out, known.then_some(Event::Vouch { id, feat, at }))
            }
            Frame::Vouched {
                sid,
                feat,
                at,
                secs,
                metres,
                sig,
            } => {
                let known = self.hub == Some(from) && self.sure(&id, from, sid);
                let event = Event::Vouched {
                    server: id,
                    feat,
                    at,
                    seen: (secs, metres, sig),
                };
                (out, known.then_some(event))
            }
            Frame::Rules { sid, claims, time } => {
                let known = self.hub == Some(from) && self.sure(&id, from, sid);
                (out, known.then_some(Event::Rules { claims, time }))
            }
            Frame::Verdict { sid, text } => {
                let known = self.hub == Some(from) && self.sure(&id, from, sid);
                (out, known.then_some(Event::Verdict { server: id, text }))
            }
            Frame::Claim { sid, text } => {
                let known = self.open && self.sure(&id, from, sid);
                (out, known.then_some(Event::Claim { id, text }))
            }
            Frame::Place { sid, ask } => {
                let known = self.open && self.sure(&id, from, sid);
                (out, known.then_some(Event::Place { id, ask }))
            }
            Frame::Placed { sid, ask, place } => {
                let known = self.hub == Some(from) && self.sure(&id, from, sid);
                (out, known.then_some(Event::Placed { ask, place }))
            }
            Frame::Bye { sid, seq } => {
                if self.known(&id, from, sid, seq).is_some() {
                    self.mates.remove(&id);
                } else if !self.relayed(&id, from, seq, now) {
                    return (out, None);
                }
                (out, Some(Event::Bye { id, seq }))
            }
        }
    }

    fn sure(&self, id: &str, from: SocketAddr, sid: u64) -> bool {
        let proven = |mate: &Mate| mate.sure && mate.sid == sid && mate.addr == from;
        self.mates.get(id).is_some_and(proven)
    }

    pub fn vouch(&self, feat: &str, at: u64, now: u64) -> Option<(SocketAddr, Vec<u8>)> {
        let hub = self.hub.filter(|_| self.served(now))?;
        let frame = Frame::Vouch {
            sid: self.sid,
            feat: feat.to_owned(),
            at,
        };
        Some((hub, self.frame(&frame)))
    }

    fn known(&mut self, id: &str, from: SocketAddr, sid: u64, seq: u64) -> Option<&mut Mate> {
        let fresh = |mate: &&mut Mate| {
            mate.sure && mate.sid == sid && mate.addr == from && seq > mate.pos_seq
        };
        self.mates.get_mut(id).filter(fresh)
    }

    fn live(&self, now: u64) -> impl Iterator<Item = (&String, &Mate)> {
        self.mates
            .iter()
            .filter(move |(_, mate)| mate.sure && now.saturating_sub(mate.heard) < LIVE_MS)
    }

    pub fn reach(&self, now: u64) -> usize {
        self.live(now).count()
    }

    pub fn reaches(&self, id: &str, now: u64) -> bool {
        self.live(now).any(|(mate, _)| mate == id)
    }

    fn to_all(&self, frame: &Frame, now: u64) -> Out {
        let bytes = self.frame(frame);
        if bytes.len() > DATAGRAM_MAX {
            return Vec::new();
        }
        self.live(now)
            .filter(|(_, mate)| self.allowed(mate.addr))
            .map(|(_, mate)| (mate.addr, bytes.clone()))
            .collect()
    }

    pub fn pos(
        &self,
        seq: u64,
        time: u64,
        at: Sample,
        name: &str,
        extra: Vec<(u64, Value)>,
        now: u64,
    ) -> Out {
        let frame = Frame::Pos {
            sid: self.sid,
            seq,
            time,
            at,
            name: name.to_owned(),
            extra,
        };
        self.to_all(&frame, now)
    }

    pub fn say(&self, seq: u64, text: &str, now: u64) -> Out {
        let frame = Frame::Say {
            sid: self.sid,
            seq,
            text: text.to_owned(),
        };
        self.to_all(&frame, now)
    }

    pub fn renew(&mut self) {
        let mut fresh = Self::new(
            self.key.clone(),
            &self.world,
            self.sid.wrapping_add(1),
            self.loopback,
        );
        fresh.active = self.active;
        fresh.quiet = self.quiet;
        fresh.open = self.open;
        fresh.hub = self.hub;
        fresh.friends = std::mem::take(&mut self.friends);
        *self = fresh;
    }

    pub fn bye(&self, seq: u64, now: u64) -> Out {
        self.to_all(&Frame::Bye { sid: self.sid, seq }, now)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const T: u64 = 1_000_000_000;

    fn lan(n: u8) -> Lan {
        let mut lan = Lan::new(
            SigningKey::from_bytes(&[n; 32]),
            "w",
            u64::from(n) * 77,
            false,
        );
        lan.wake(true);
        lan
    }

    fn addr(last: u8) -> SocketAddr {
        (Ipv4Addr::new(192, 168, 1, last), PORT).into()
    }

    fn at(x: f32) -> Sample {
        Sample(x, 0.0, 0.0, 0.0, 0, 0.0)
    }

    fn id(lan: &Lan) -> String {
        hex::encode(lan.me)
    }

    fn pass(from_addr: SocketAddr, to: &mut Lan, out: Out, now: u64) -> Out {
        let mut back = Vec::new();
        for (_, bytes) in out {
            back.extend(to.hear(from_addr, &bytes, now).0);
        }
        back
    }

    fn shake(a: &mut Lan, b: &mut Lan, now: u64) -> Vec<Vec<u8>> {
        let hello = vec![(addr(255), a.hello())];
        let greet = pass(addr(1), b, hello, now);
        assert_eq!(greet.len(), 1);
        assert_eq!(greet[0].0, addr(1));
        let answer = pass(addr(2), a, greet, now);
        assert_eq!(answer.len(), 1);
        let sealed = pass(addr(1), b, answer.clone(), now);
        assert_eq!(sealed.len(), 1);
        let quiet = pass(addr(2), a, sealed, now);
        assert!(quiet.is_empty());
        answer.into_iter().map(|(_, bytes)| bytes).collect()
    }

    #[test]
    fn voice_packets_of_older_games_are_ignored() {
        let (mut a, mut b) = (lan(1), lan(2));
        shake(&mut a, &mut b, T);
        let old = serde_json::json!({"t": "voice", "sid": a.sid, "seq": T, "n": 1, "data": "QUJD"})
            .to_string();
        let mut bytes = a.frame(&Frame::Bye { sid: a.sid, seq: T });
        let key = SigningKey::from_bytes(&[1; 32]);
        let digest = wire::tagged(DOMAIN, &[b"w", old.as_bytes()]);
        bytes.truncate(44);
        bytes.extend(key.sign(&digest).to_bytes());
        bytes.extend(old.as_bytes());
        assert_eq!(b.hear(addr(1), &bytes, T), (vec![], None));
        assert!(b.reaches(&id(&a), T));
    }

    #[test]
    fn two_players_shake_hands_and_then_hear_positions() {
        let (mut a, mut b) = (lan(1), lan(2));
        assert_eq!(a.reach(T), 0);
        assert!(a.pos(1, 1, at(1.0), "Ada", vec![], T).is_empty());
        shake(&mut a, &mut b, T);
        assert!(a.reaches(&id(&b), T) && b.reaches(&id(&a), T));
        let sent = a.pos(
            T,
            T,
            at(1.0),
            "Ada",
            vec![(5, serde_json::json!({"k": "stone"}))],
            T,
        );
        assert_eq!(sent.len(), 1);
        assert_eq!(sent[0].0, addr(2));
        let (_, event) = b.hear(addr(1), &sent[0].1, T);
        let Some(Event::Pos {
            id: from,
            name,
            time,
            extra,
            ..
        }) = event
        else {
            panic!("no position");
        };
        assert_eq!(
            (from, name.as_str(), time, extra.len()),
            (id(&a), "Ada", T, 1)
        );
    }

    #[test]
    fn a_position_from_an_unproven_or_wrong_address_is_dropped() {
        let (mut a, mut b, mut c) = (lan(1), lan(2), lan(3));
        let early = Lan::pos(&a, T, T, at(1.0), "Ada", vec![], T);
        assert!(early.is_empty());
        let frame = Frame::Pos {
            sid: a.sid,
            seq: T,
            time: T,
            at: at(1.0),
            name: "Ada".into(),
            extra: vec![],
        };
        let bytes = seal(&a.key, "w", &frame);
        assert_eq!(b.hear(addr(1), &bytes, T).1, None);
        shake(&mut a, &mut b, T);
        assert!(b.hear(addr(1), &bytes, T).1.is_some());
        assert_eq!(b.hear(addr(9), &bytes, T).1, None);
        let forged = seal(&c.key, "w", &frame);
        assert_eq!(b.hear(addr(1), &forged, T).1, None);
        let mut bent = bytes.clone();
        *bent.last_mut().unwrap() ^= 1;
        assert_eq!(b.hear(addr(1), &bent, T).1, None);
        let elsewhere = seal(&a.key, "other", &frame);
        assert_eq!(b.hear(addr(1), &elsewhere, T).1, None);
        shake(&mut c, &mut b, T);
    }

    #[test]
    fn packets_from_outside_the_local_network_are_dropped_and_nothing_is_sent_there() {
        let (mut a, mut b) = (lan(1), lan(2));
        let far: SocketAddr = (Ipv4Addr::new(8, 8, 8, 8), PORT).into();
        let (out, event) = b.hear(far, &a.hello(), T);
        assert!(out.is_empty() && event.is_none());
        assert_eq!(b.mates.len(), 0);
        for ip in [
            [10, 1, 2, 3],
            [172, 16, 0, 1],
            [192, 168, 0, 1],
            [169, 254, 3, 4],
        ] {
            assert!(near(IpAddr::V4(ip.into()), false));
        }
        for ip in [
            [8, 8, 8, 8],
            [100, 64, 0, 1],
            [172, 32, 0, 1],
            [127, 0, 0, 1],
            [224, 0, 0, 1],
        ] {
            assert!(!near(IpAddr::V4(ip.into()), false));
        }
        assert!(near(IpAddr::V4(Ipv4Addr::LOCALHOST), true));
        assert!(!near("fe80::1".parse().unwrap(), false));
        shake(&mut a, &mut b, T);
        a.mates.get_mut(&id(&b)).unwrap().addr = far;
        assert!(a.pos(T, T, at(1.0), "Ada", vec![], T).is_empty());
    }

    #[test]
    fn the_answer_of_the_system_is_read() {
        let text = "192.0.2.7      STREAM example.org\n192.0.2.7      DGRAM\n";
        assert_eq!(first_address(text), Some(Ipv4Addr::new(192, 0, 2, 7)));
        assert_eq!(first_address(""), None);
        assert_eq!(ask_system("localhost:9").as_deref(), Some("127.0.0.1:9"));
    }

    #[test]
    fn friends_are_private_addresses_only() {
        let mut a = lan(1);
        let refused = a.befriend(["10.9.0.2", " 10.9.0.2 ", "224.0.0.1", "bruno", "127.0.0.1"]);
        assert_eq!(refused, ["224.0.0.1", "bruno", "127.0.0.1"]);
        assert_eq!(a.hub(), None);
        assert_eq!(a.far(), [Ipv4Addr::new(10, 9, 0, 2)]);
        assert!(a.befriend([]).is_empty() && a.far().is_empty());
    }

    #[test]
    fn an_address_may_be_a_name_a_url_or_an_ip_with_or_without_a_port() {
        let good =
            "play.example.org, https://play.example.org:5000/x udp://10.9.0.1:47806;10.9.0.2";
        assert_eq!(
            addresses(good).unwrap(),
            [
                "play.example.org",
                "play.example.org:5000",
                "10.9.0.1:47806",
                "10.9.0.2"
            ]
        );
        assert!(addresses(" ").unwrap().is_empty());
        for bad in [
            "a:0",
            "a:70000",
            "a:b",
            "::1",
            "pl\u{e4}y.org",
            ":47806",
            "https://",
        ] {
            assert!(addresses(bad).is_err(), "{bad}");
        }
        assert_eq!(look_up("10.9.0.2").unwrap(), "10.9.0.2");
        assert_eq!(look_up("localhost:5000").unwrap(), "127.0.0.1:5000");
        assert_eq!(look_up("localhost").unwrap(), "127.0.0.1:47806");
        assert_eq!(look_up("nowhere.invalid"), None);
    }

    #[test]
    fn a_public_address_or_one_with_a_port_is_a_server_and_only_one_is_taken() {
        let mut a = lan(1);
        assert_eq!(
            a.befriend(["203.0.113.9", "8.8.8.8", "10.9.0.2"]),
            ["8.8.8.8"]
        );
        assert_eq!(a.hub(), Some("203.0.113.9:47806".parse().unwrap()));
        assert_eq!(a.far(), [Ipv4Addr::new(10, 9, 0, 2)]);
        assert!(a.befriend(["10.9.0.1:5000"]).is_empty());
        assert_eq!(a.hub(), Some("10.9.0.1:5000".parse().unwrap()));
        a.befriend([]);
        assert_eq!(a.hub(), None);
    }

    #[test]
    fn only_the_chosen_server_may_pass_on_positions_and_old_or_repeated_ones_are_dropped() {
        let hub: SocketAddr = "203.0.113.9:47806".parse().unwrap();
        let (mut a, mut server, mut c) = (lan(1), lan(2), lan(3));
        server.open = true;
        a.befriend(["203.0.113.9"]);
        let pos = |seq: u64| Frame::Pos {
            sid: 5,
            seq,
            time: seq,
            at: at(1.0),
            name: "Cleo".into(),
            extra: vec![],
        };
        let bytes = seal(&c.key, "w", &pos(T));
        assert_eq!(a.hear(hub, &bytes, T).1, None);
        let home: SocketAddr = "198.51.100.4:50000".parse().unwrap();
        let greet = server.hear(home, &a.hello(), T).0;
        let answer = a.hear(hub, &greet[0].1, T).0;
        server.hear(home, &answer[0].1, T);
        assert!(!a.served(T));
        let greet = server.greet(&id(&a), None, T + 1).unwrap();
        a.hear(hub, &greet.1, T + 1);
        assert!(a.served(T + 1) && a.players(T + 1) == 0);
        assert!(a.hear(hub, &bytes, T + 1).1.is_some());
        assert_eq!(a.players(T + 1), 1);
        assert_eq!(a.hear(hub, &bytes, T + 1).1, None);
        assert_eq!(
            a.hear(addr(9), &seal(&c.key, "w", &pos(T + 1)), T + 1).1,
            None
        );
        let late = T + 1 + FRESH_MS + 9;
        a.mates.get_mut(&id(&server)).unwrap().heard = late;
        assert_eq!(a.hear(hub, &seal(&c.key, "w", &pos(T + 2)), late).1, None);
        assert!(server.introduce(T).is_empty());
        shake(&mut c, &mut server, T);
        assert_eq!(server.others(&id(&c), T), [home]);
        a.befriend([]);
        assert_eq!(a.reach(late), 0);
    }

    #[test]
    fn a_proven_player_introduces_the_others_of_its_network_and_a_stranger_cannot() {
        let (mut a, mut b, mut c) = (lan(1), lan(2), lan(3));
        shake(&mut a, &mut b, T);
        assert!(a.introduce(T).is_empty());
        let greet = a.hear(addr(3), &c.hello(), T).0;
        let answer = c.hear(addr(1), &greet[0].1, T).0;
        a.hear(addr(3), &answer[0].1, T);
        assert!(a.reaches(&id(&c), T));
        let told = a.introduce(T);
        assert_eq!(told.len(), 2);
        let (_, bytes) = told.iter().find(|(to, _)| *to == addr(2)).unwrap();
        b.hear(addr(9), bytes, T);
        assert!(b.far().is_empty());
        b.hear(addr(1), bytes, T);
        assert_eq!(b.far(), [Ipv4Addr::new(192, 168, 1, 3)]);
        b.tick(T + FORGET_MS);
        assert!(b.far().is_empty());
        a.mates.get_mut(&id(&c)).unwrap().addr = "10.9.0.4:47806".parse().unwrap();
        assert!(a.introduce(T).is_empty());
    }

    #[test]
    fn a_recorded_session_opens_nothing_later() {
        let (mut a, mut b) = (lan(1), lan(2));
        let hello = a.hello();
        let answer = shake(&mut a, &mut b, T).remove(0);
        let pos = a.pos(T, T, at(1.0), "Ada", vec![], T).remove(0).1;
        assert!(b.hear(addr(1), &pos, T).1.is_some());
        assert_eq!(b.hear(addr(1), &pos, T + 1).1, None);
        let (out, event) = b.hear(addr(7), &answer, T + 20);
        assert!(out.is_empty() && event.is_none());
        assert_eq!(b.mates[&id(&a)].addr, addr(1));
        let mut again = Lan::new(SigningKey::from_bytes(&[2; 32]), "w", 999, false);
        again.wake(true);
        b.tick(T + 2 * FORGET_MS);
        assert!(b.mates.is_empty());
        for (lan, now) in [(&mut again, T + 5000), (&mut b, T + 2 * FORGET_MS)] {
            for bytes in [&hello, &answer, &pos] {
                assert_eq!(lan.hear(addr(1), bytes, now).1, None);
            }
            assert!(!lan.reaches(&id(&a), now));
            assert!(lan.pos(now, now, at(1.0), "Bruno", vec![], now).is_empty());
        }
    }

    #[test]
    fn a_restarted_player_is_taken_back_and_an_old_greeting_cannot_undo_it() {
        let (mut a, mut b) = (lan(1), lan(2));
        let old = shake(&mut a, &mut b, T).remove(0);
        let mut new = Lan::new(SigningKey::from_bytes(&[1; 32]), "w", 4242, false);
        new.wake(true);
        let now = T + 5000;
        let probe = b.hear(addr(1), &new.hello(), now).0;
        assert_eq!(probe.len(), 1);
        assert!(b.reaches(&id(&a), T + 100) && b.mates[&id(&a)].sid != 4242);
        let answer = pass(addr(2), &mut new, probe, now);
        let sealed = pass(addr(1), &mut b, answer, now);
        pass(addr(2), &mut new, sealed, now);
        assert!(new.reaches(&id(&b), now) && b.mates[&id(&a)].sid == 4242);
        let (out, _) = b.hear(addr(1), &old, now + 10);
        assert!(out.is_empty());
        assert!(b.mates[&id(&a)].sure && b.mates[&id(&a)].sid == 4242);
        let pos = new.pos(now, now, at(2.0), "Ada", vec![], now).remove(0).1;
        assert!(b.hear(addr(1), &pos, now).1.is_some());
    }

    #[test]
    fn a_flood_from_one_address_is_cut_off_before_signatures_are_checked() {
        let (a, mut b) = (lan(1), lan(2));
        let hello = a.hello();
        let answered = (0..1000)
            .filter(|_| !b.hear(addr(1), &hello, T).0.is_empty())
            .count();
        assert_eq!(answered, 1);
        assert!(b.gates[&addr(1).ip()].tokens < 1.0);
        let other = lan(3);
        assert_eq!(b.hear(addr(1), &other.hello(), T).0.len(), 0);
        assert_eq!(b.hear(addr(3), &other.hello(), T).0.len(), 1);
        let huge = vec![0u8; DATAGRAM_MAX + 1];
        assert!(b.hear(addr(4), &huge, T).0.is_empty());
        for n in 0..=255u8 {
            for m in 0..2u8 {
                let mut seed = [9u8; 32];
                seed[..2].copy_from_slice(&[n, m]);
                let key = SigningKey::from_bytes(&seed);
                let from: SocketAddr = (Ipv4Addr::new(10, 0, m, n), PORT).into();
                b.hear(from, &seal(&key, "w", &Frame::Hello { sid: 1 }), T);
            }
        }
        assert!(b.mates.len() <= MATES_MAX && b.gates.len() <= GATES_MAX);
    }

    #[test]
    fn a_silent_player_is_no_longer_sent_to_and_a_goodbye_ends_it_at_once() {
        let (mut a, mut b) = (lan(1), lan(2));
        shake(&mut a, &mut b, T);
        assert_eq!(
            a.pos(T, T, at(1.0), "Ada", vec![], T + LIVE_MS - 1).len(),
            1
        );
        assert_eq!(a.pos(T, T, at(1.0), "Ada", vec![], T + LIVE_MS).len(), 0);
        let (hello, greets) = a.tick(T + GREET_MS);
        assert!(hello);
        assert_eq!(greets.len(), 1);
        let back = pass(addr(1), &mut b, greets, T + GREET_MS);
        pass(addr(2), &mut a, back, T + GREET_MS);
        let bye = b.bye(T + 1500, T + 1500);
        assert_eq!(bye.len(), 1);
        let (_, event) = a.hear(addr(2), &bye[0].1, T + 1500);
        assert_eq!(
            event,
            Some(Event::Bye {
                id: id(&b),
                seq: T + 1500
            })
        );
        assert_eq!(a.reach(T + 1500), 0);
        a.tick(T + FORGET_MS * 2);
        assert!(a.mates.is_empty());
        a.wake(false);
        assert_eq!(a.tick(T + FORGET_MS * 3), (false, vec![]));
        assert!(a.hear(addr(2), &b.hello(), T + FORGET_MS * 3).0.is_empty());
    }

    #[test]
    fn two_sockets_on_this_machine_find_each_other() {
        let config = Config {
            bind: (Ipv4Addr::LOCALHOST, 0).into(),
            span: 1,
            hello: vec![],
            loopback: true,
        };
        let (one, two) = (open(&config).unwrap(), open(&config).unwrap());
        let (mut a, mut b) = (lan(1), lan(2));
        a.loopback = true;
        b.loopback = true;
        one.send_to(&a.hello(), two.local_addr().unwrap()).unwrap();
        let mut buffer = [0u8; 2048];
        for _ in 0..3 {
            for (socket, lan) in [(&two, &mut b), (&one, &mut a)] {
                if let Ok((size, from)) = socket.recv_from(&mut buffer) {
                    for (to, bytes) in lan.hear(from, &buffer[..size], T).0 {
                        socket.send_to(&bytes, to).unwrap();
                    }
                }
            }
        }
        assert!(a.reaches(&id(&b), T) && b.reaches(&id(&a), T));
        assert_eq!(one.multicast_ttl_v4().unwrap(), 1);
    }

    #[test]
    fn a_player_who_set_the_clock_back_is_let_in_at_once() {
        let mut hub = lan(8);
        hub.open = true;
        let (server, home) = (addr(1), addr(9));
        let real = 1_000_000_000;
        let mut join = |sid: u64, ahead: u64, start: u64| {
            let key = SigningKey::from_bytes(&[1; 32]);
            let mut lan = Lan::new(key, "w", sid, false);
            lan.hub = Some(server);
            lan.wake(true);
            for step in 0..20 {
                let now = start + step * 100;
                let (hello, mut sent) = lan.tick(now + ahead);
                if hello {
                    sent.push((server, lan.hello()));
                }
                while let Some((_, bytes)) = sent.pop() {
                    for (_, answer) in hub.hear(home, &bytes, now).0 {
                        sent.extend(lan.hear(server, &answer, now + ahead).0);
                    }
                }
                for (_, bytes) in lan.pos(
                    now + ahead,
                    now + ahead,
                    at(1.0),
                    "Ben",
                    vec![],
                    now + ahead,
                ) {
                    if matches!(hub.hear(home, &bytes, now).1, Some(Event::Pos { .. })) {
                        return step;
                    }
                }
            }
            panic!("not let in");
        };
        assert!(join(1, 123 * 60_000, real) < 20);
        assert!(join(2, 0, real + 5_000) < 20);
    }
}
