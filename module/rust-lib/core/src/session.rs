use crate::album::{self, Album, Line};
use crate::feats::{Feat, Feats};
use crate::hunt::{self, Answer, Hunt};
use crate::judge::Judge;
use crate::lan::{self, Lan};
use crate::live::Live;
use crate::pay::{Call, Event, Payer};
use crate::places::Place;
use crate::room::{self, Budget, Heard, Room, Sample, EXTRA_MAX, FEED_MIN_MS, STEP_MS};
use crate::wire::{self, Body};
use ed25519_dalek::SigningKey;
use serde_json::{json, Value};
use std::collections::btree_map::Entry;
use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::net::{SocketAddr, UdpSocket};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicI64, Ordering};
use std::sync::mpsc::Sender;
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::time::{SystemTime, UNIX_EPOCH};

const HASHES_KEEP: usize = 1024;
const NOTICES: usize = 256;
const RESEND_MS: u64 = 20 * 60_000;
const RESEND_MAX_MS: u64 = 16 * RESEND_MS;
const RESEND_CHECK_MS: u64 = 60_000;
const REFUSED_MS: u64 = 5_000;
const ANSWER_MS: u64 = 60_000;
const NO_RECORD: &str = "This game has no record of paying for it.";
const JUDGE_EVERY: std::time::Duration = std::time::Duration::from_secs(5);
const JUDGE_BURST: usize = 20;
const JUDGE_INBOX: usize = 1024;
const PAY_EVERY: std::time::Duration = std::time::Duration::from_secs(3);
const STEP_SLACK_MS: u64 = 30;
const STILL_MS: u64 = 500;
const NEAR_REPEAT: u8 = 3;
const NEAR_EXTRA: usize = 800;
const NEAR_TICK_MS: u64 = 100;
const VOUCH_MS: u64 = 5_000;
const VOUCHES: usize = 3;
const ALBUM_MS: u64 = 60_000;
const ALBUM_MAX_MS: u64 = 60 * 60_000;
const DIAL_MS: u64 = 300;
const DIAL_AGAIN_MS: u64 = 15_000;
const CLOCK_MS: u64 = 60_000;
const PATIENCE_MS: u64 = 12_000;
const PLACE_WAIT: std::time::Duration = std::time::Duration::from_secs(2);
const PLACE_MS: u64 = 5_000;

enum Order {
    Quote,
    Claim(String, Vec<u8>),
}

pub struct Packet {
    pub topic: String,
    pub bytes: Vec<u8>,
}

#[derive(Default)]
struct Work {
    queue: VecDeque<String>,
    done: BTreeMap<String, [u8; 32]>,
    closed: bool,
}

struct Seek {
    ask: u64,
    since: std::time::Instant,
    own: Option<Place>,
}

struct Posted {
    key: String,
    next: u64,
    pause: u64,
}

struct Inner {
    room: Room,
    hunt: Hunt,
    organiser: String,
    game: Option<Sender<Value>>,
    pending: Vec<Sample>,
    stamps: Vec<u64>,
    stamp: u64,
    anchor: u64,
    floating: bool,
    extra: Vec<(u64, Value)>,
    mark: u64,
    fresh: VecDeque<(u64, Value, u8)>,
    shown: Option<(Sample, u64)>,
    lan: Option<(Lan, Arc<UdpSocket>)>,
    reached: (usize, bool),
    dial: String,
    redial: bool,
    trouble: String,
    live: Live,
    known: BTreeSet<String>,
    posted: BTreeMap<String, Posted>,
    hashes: VecDeque<(String, Packet)>,
    resend_at: u64,
    judged: BTreeMap<String, bool>,
    verdicts: BTreeMap<String, Value>,
    link: String,
    payer: Option<Sender<Order>>,
    settled: BTreeSet<String>,
    unsent: BTreeSet<String>,
    referee: Option<VecDeque<Vec<u8>>>,
    refereed: usize,
    referee_trouble: String,
    feats: Feats,
    vouch_at: u64,
    says: Vec<(String, u8)>,
    album_at: u64,
    album_pause: u64,
    solo: bool,
    place: Option<Place>,
    place_saved: Option<Place>,
    seek: Option<Seek>,
    rules: Option<bool>,
    prizes: Vec<String>,
    won: BTreeMap<String, usize>,
    begun: u64,
    shift: i64,
    told: String,
}

pub struct Session {
    inner: Mutex<Inner>,
    work: Mutex<Work>,
    wake: Condvar,
    saving: Mutex<()>,
    network: Sender<Packet>,
    store: PathBuf,
}

static SHIFT: AtomicI64 = AtomicI64::new(0);

pub fn now_ms() -> u64 {
    own_ms().saturating_add_signed(SHIFT.load(Ordering::Relaxed))
}

fn own_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_millis() as u64)
}

pub fn open_hunt(text: &str) -> Option<(Hunt, String)> {
    let file: Value = serde_json::from_str(text).ok()?;
    let organiser = file["organiser"].as_str()?.to_owned();
    let hunt = Hunt::open(file["announcement"].as_str()?.as_bytes(), &organiser)?;
    Some((hunt, organiser))
}

pub fn open_prizes(text: &str) -> Vec<String> {
    let file: Value = serde_json::from_str(text).unwrap_or_default();
    let list = file["prizes"].as_array().into_iter().flatten();
    list.filter_map(Value::as_str).map(str::to_owned).collect()
}

fn lock<T>(mutex: &Mutex<T>) -> MutexGuard<'_, T> {
    mutex.lock().unwrap_or_else(|e| e.into_inner())
}

pub(crate) fn write_private(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
    use std::io::Write;
    use std::os::unix::fs::OpenOptionsExt;
    let fresh = path.with_extension("new");
    let mut file = std::fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o600)
        .open(&fresh)?;
    file.write_all(bytes)?;
    file.sync_all()?;
    std::fs::rename(fresh, path)?;
    if let Some(Ok(folder)) = path.parent().map(std::fs::File::open) {
        let _ = folder.sync_all();
    }
    Ok(())
}

pub fn player_key(dir: &Path) -> std::io::Result<SigningKey> {
    let path = dir.join("player.key");
    if let Ok(seed) = std::fs::read(&path) {
        let seed: [u8; 32] = seed
            .try_into()
            .map_err(|_| std::io::Error::other("player.key is damaged"))?;
        return Ok(SigningKey::from_bytes(&seed));
    }
    let mut seed = [0u8; 32];
    std::io::Read::read_exact(&mut std::fs::File::open("/dev/urandom")?, &mut seed)?;
    std::fs::create_dir_all(dir)?;
    write_private(&path, &seed)?;
    Ok(SigningKey::from_bytes(&seed))
}

impl Posted {
    fn new(result: &[u8; 32], next: u64) -> Self {
        Self {
            key: wire::public_hex(&hunt::item_key(result)),
            next,
            pause: RESEND_MS,
        }
    }
}

fn pack(extra: &[(u64, Value)]) -> (String, usize) {
    let mut out = String::new();
    let mut used = 0;
    for (_, one) in extra {
        let text = one.to_string();
        if out.len() + text.len() + 3 > EXTRA_MAX {
            if used == 0 {
                used = 1;
            }
            break;
        }
        out.push(if used == 0 { '[' } else { ',' });
        out.push_str(&text);
        used += 1;
    }
    if !out.is_empty() {
        out.push(']');
    }
    (out, used)
}

impl Session {
    pub fn adopt(store: &Path, former: &str) -> std::io::Result<bool> {
        if store.join("player.key").exists() {
            return Ok(false);
        }
        let Some(data) = store.parent().and_then(Path::parent) else {
            return Ok(false);
        };
        let Ok(folders) = std::fs::read_dir(data.join(former)) else {
            return Ok(false);
        };
        let age = |folder: &PathBuf| {
            let files = std::fs::read_dir(folder).into_iter().flatten().flatten();
            files
                .filter_map(|file| file.metadata().ok()?.modified().ok())
                .max()
        };
        let newest = folders
            .flatten()
            .map(|folder| folder.path())
            .filter(|folder| folder.join("player.key").is_file())
            .max_by_key(age);
        let Some(newest) = newest else {
            return Ok(false);
        };
        std::fs::create_dir_all(store)?;
        let files = std::fs::read_dir(newest)?.collect::<Result<Vec<_>, _>>()?;
        let key = |file: &std::fs::DirEntry| file.file_name() == "player.key";
        let (last, first): (Vec<_>, Vec<_>) = files.into_iter().partition(key);
        for file in first.into_iter().chain(last) {
            let to = store.join(file.file_name());
            if file.file_type()?.is_file() && !to.exists() {
                std::fs::copy(file.path(), to)?;
            }
        }
        Ok(true)
    }

    pub fn start(
        hunt: Hunt,
        organiser: String,
        name: &str,
        store: &Path,
        network: Sender<Packet>,
    ) -> std::io::Result<Arc<Self>> {
        let key = player_key(store)?;
        let mut feats = Feats::open(store);
        let store = store.join(format!("{}.json", hunt.world));
        let saved: Value = std::fs::read(&store)
            .ok()
            .and_then(|bytes| serde_json::from_slice(&bytes).ok())
            .unwrap_or_default();
        let mut done = BTreeMap::new();
        if saved["treasure"] == hunt.treasure.as_str() {
            for (item, result) in saved["done"].as_object().into_iter().flatten() {
                let result = result.as_str().and_then(|r| hex::decode(r).ok());
                if let Some(result) = result.and_then(|r| <[u8; 32]>::try_from(r).ok()) {
                    done.insert(item.clone(), result);
                }
            }
        }
        let posted = saved["sent"]
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(Value::as_str)
            .filter_map(|item| Some((item.to_owned(), Posted::new(done.get(item)?, 0))))
            .collect();
        let judged = saved["judged"]
            .as_object()
            .into_iter()
            .flatten()
            .filter(|(item, _)| done.contains_key(*item))
            .filter_map(|(item, found)| Some((item.clone(), found.as_bool()?)))
            .collect();
        let known = |one: &Value| one.as_str().map(str::to_owned);
        let prizes = saved["prizes"].as_array().into_iter().flatten();
        let prizes: Vec<String> = prizes.filter_map(known).collect();
        let won = saved["won"].as_object().into_iter().flatten();
        let won: BTreeMap<String, usize> = won
            .filter(|(item, _)| done.contains_key(*item))
            .filter_map(|(item, n)| Some((item.clone(), usize::try_from(n.as_u64()?).ok()?)))
            .collect();
        let posted: BTreeMap<String, Posted> = posted;
        let judged: BTreeMap<String, bool> = judged;
        for item in done.keys() {
            feats.mark("worked", item, now_ms());
        }
        for item in posted.keys().chain(judged.keys()) {
            feats.mark("claims", item, now_ms());
        }
        let place = std::fs::read(store.with_extension("place.json")).ok();
        let place = place
            .and_then(|bytes| serde_json::from_slice::<Place>(&bytes).ok())
            .filter(|place| room::sane(&place.at));
        let name = saved["name"].as_str().unwrap_or(name).to_owned();
        let room = Room::new(&hunt.world, &name, key, Budget::new(600, 600, 20));
        let session = Arc::new(Self {
            inner: Mutex::new(Inner {
                room,
                hunt,
                organiser,
                game: None,
                pending: Vec::new(),
                stamps: Vec::new(),
                stamp: 0,
                anchor: 0,
                floating: false,
                extra: Vec::new(),
                mark: now_ms() << 10,
                fresh: VecDeque::new(),
                shown: None,
                lan: None,
                reached: (0, false),
                dial: String::new(),
                redial: true,
                live: Live::default(),
                trouble: String::new(),
                known: BTreeSet::new(),
                posted,
                hashes: VecDeque::new(),
                resend_at: 0,
                judged,
                verdicts: BTreeMap::new(),
                link: "offline".to_owned(),
                payer: None,
                settled: BTreeSet::new(),
                unsent: BTreeSet::new(),
                referee: None,
                refereed: 0,
                referee_trouble: String::new(),
                feats,
                vouch_at: 0,
                says: Vec::new(),
                album_at: 0,
                album_pause: ALBUM_MS,
                begun: now_ms(),
                shift: SHIFT.load(Ordering::Relaxed),
                told: String::new(),
                solo: false,
                place,
                place_saved: place,
                seek: None,
                rules: None,
                prizes,
                won,
            }),
            work: Mutex::new(Work {
                done,
                ..Work::default()
            }),
            wake: Condvar::new(),
            saving: Mutex::new(()),
            network,
            store,
        });
        let worker = Arc::clone(&session);
        std::thread::Builder::new()
            .name("item-work".into())
            .spawn(move || worker.run_work())?;
        let clock = Arc::downgrade(&session);
        std::thread::Builder::new()
            .name("claim-resend".into())
            .spawn(move || loop {
                std::thread::sleep(std::time::Duration::from_secs(1));
                let Some(session) = clock.upgrade() else {
                    return;
                };
                if lock(&session.work).closed {
                    return;
                }
                session.resend(now_ms());
                session.prove(now_ms());
                session.save_feats();
                session.save_place(PLACE_MS);
            })?;
        Ok(session)
    }

    pub fn topics(&self) -> Vec<String> {
        let world = lock(&self.inner).room.world.clone();
        ["chat", "move", "claims", "board"]
            .iter()
            .map(|kind| wire::topic(&world, kind))
            .collect()
    }

    pub fn attach(&self, game: Sender<Value>) {
        let done: Vec<Value> = {
            let mut inner = lock(&self.inner);
            inner.game = Some(game);
            inner.known.clear();
            inner.room.feed_ms = STEP_MS;
            inner.reached = (0, false);
            if let Some((lan, _)) = &mut inner.lan {
                lan.wake(true);
            }
            let work = lock(&self.work);
            work.done
                .keys()
                .map(|item| json!({"item": item, "state": inner.state(item)}))
                .collect()
        };
        let mut inner = lock(&self.inner);
        inner.tell(json!({
            "t": "welcome", "me": inner.room.me(), "name": inner.room.name, "world": inner.hunt.world,
            "hints": inner.hunt.hints, "done": done, "link": inner.link, "claims": if inner.solo { json!(inner.rules.unwrap_or(false)) } else { Value::Null },
        }));
        let mut verdicts: Vec<&Value> = inner.verdicts.values().collect();
        verdicts.sort_by_key(|verdict| verdict["place"].as_u64());
        for verdict in verdicts {
            inner.tell(verdict.clone());
        }
        for line in inner.room.chat() {
            inner.tell(json!({"t": "chat", "id": line.from, "who": line.name, "text": line.text, "old": true}));
        }
        inner.seek = Some(Seek {
            ask: now_ms(),
            since: std::time::Instant::now(),
            own: inner.place,
        });
        if inner.lan.is_none() {
            inner.placed(None);
        }
        let unsent = std::mem::take(&mut inner.unsent);
        for item in unsent.iter().filter(|item| inner.state(item) == "worked") {
            inner.tell(json!({"t": "unsent", "item": item, "why": NO_RECORD}));
        }
        drop(inner);
        if !unsent.is_empty() {
            self.save();
        }
    }

    fn prove(&self, now: u64) {
        let mut inner = lock(&self.inner);
        if now >= inner.vouch_at {
            inner.vouch_at = now + VOUCH_MS;
            let unseen = inner.feats.unseen();
            if let Some((lan, socket)) = &inner.lan {
                for (feat, at) in unseen.iter().take(VOUCHES) {
                    if let Some((to, bytes)) = lan.vouch(feat, *at, now) {
                        let _ = socket.send_to(&bytes, to);
                    }
                }
            }
        }
        if now < inner.album_at {
            return;
        }
        let mut proofs: BTreeMap<String, Vec<Line>> = BTreeMap::new();
        for (server, line) in inner.feats.unwritten() {
            proofs.entry(server).or_default().push(line);
        }
        if proofs.is_empty() {
            return;
        }
        inner.album_at = now + inner.album_pause;
        inner.album_pause = (inner.album_pause * 2).min(ALBUM_MAX_MS);
        for (server, lines) in proofs {
            for some in lines.chunks(album::PAGE) {
                let bytes = album::page(&inner.room.key, &inner.room.world, &server, some);
                if let Some(inbox) = &mut inner.referee {
                    inbox.push_back(bytes.clone());
                }
                self.send(&inner, "claims", bytes);
            }
        }
    }

    fn save_feats(&self) {
        if let Err(error) = lock(&self.inner).feats.save() {
            eprintln!("cannot save what was achieved: {error}");
        }
    }

    fn save_place(&self, every: u64) {
        let _saving = lock(&self.saving);
        let place = {
            let mut inner = lock(&self.inner);
            let (Some(place), saved) = (inner.place, inner.place_saved) else {
                return;
            };
            let recent =
                |saved: Place| saved.at == place.at || place.time.abs_diff(saved.time) < every;
            if saved.is_some_and(recent) {
                return;
            }
            inner.place_saved = Some(place);
            place
        };
        let path = self.store.with_extension("place.json");
        if let Err(error) = write_private(&path, json!(place).to_string().as_bytes()) {
            eprintln!("cannot save the place: {error}");
        }
    }

    pub fn feats(&self) -> Value {
        lock(&self.inner).feats.view()
    }

    pub fn detach(&self) {
        self.save_feats();
        self.save_place(0);
        lock(&self.inner).seek = None;
        let mut inner = lock(&self.inner);
        inner.game = None;
        inner.pending.clear();
        inner.stamps.clear();
        inner.fresh.clear();
        let now = now_ms();
        let seq = inner.room.next_seq(now);
        let me = inner.room.me();
        inner.live.left(&me);
        let watched = inner.live.watched();
        if let Some((lan, socket)) = &mut inner.lan {
            for (to, bytes) in lan.bye(seq, now) {
                let _ = socket.send_to(&bytes, to);
            }
            if watched {
                lan.watch();
            } else {
                lan.wake(false);
            }
        }
        let bytes = inner.room.leave(now);
        self.send(&inner, "move", bytes);
    }

    pub fn nearby(self: &Arc<Self>, config: lan::Config) -> std::io::Result<()> {
        let socket = Arc::new(lan::open(&config)?);
        let mut sid = [0u8; 8];
        std::io::Read::read_exact(&mut std::fs::File::open("/dev/urandom")?, &mut sid)?;
        {
            let mut inner = lock(&self.inner);
            let key = inner.room.key.clone();
            let mut lan = Lan::new(
                key,
                &inner.room.world,
                u64::from_le_bytes(sid),
                config.loopback,
            );
            if let Ok(friends) = std::env::var("GLASSWORKS_FRIENDS") {
                inner.dial = friends;
            }
            lan.wake(inner.game.is_some());
            inner.lan = Some((lan, Arc::clone(&socket)));
        }
        let caller = Arc::downgrade(self);
        std::thread::Builder::new()
            .name("dial".into())
            .spawn(move || {
                let mut at = 0;
                while let Some(session) = caller.upgrade() {
                    if lock(&session.work).closed {
                        return;
                    }
                    session.call(&mut at, now_ms());
                    drop(session);
                    std::thread::sleep(std::time::Duration::from_millis(DIAL_MS));
                }
            })?;
        let session = Arc::downgrade(self);
        std::thread::Builder::new()
            .name("nearby".into())
            .spawn(move || {
                let mut buffer = [0u8; 2048];
                let mut ticked = 0;
                loop {
                    let got = socket.recv_from(&mut buffer);
                    let Some(session) = session.upgrade() else {
                        return;
                    };
                    if lock(&session.work).closed {
                        return;
                    }
                    let now = now_ms();
                    match got {
                        Ok((size, from)) => session.neighbour_said(from, &buffer[..size], now),
                        Err(error) => {
                            use std::io::ErrorKind::{TimedOut, WouldBlock};
                            if !matches!(error.kind(), TimedOut | WouldBlock) {
                                std::thread::sleep(std::time::Duration::from_millis(NEAR_TICK_MS));
                            }
                        }
                    }
                    if now.abs_diff(ticked) >= NEAR_TICK_MS {
                        ticked = now;
                        session.tick_nearby(&config, now);
                        lock(&session.inner).explain(now_ms());
                        lock(&session.inner).look_for_place(now_ms());
                    }
                }
            })?;
        Ok(())
    }

    pub fn prizes(&self, list: Vec<String>) {
        let mut inner = lock(&self.inner);
        if inner.prizes != list {
            inner.judged.retain(|_, found| *found);
            inner.prizes = list;
        }
    }

    pub fn dial(&self, text: &str) {
        let mut inner = lock(&self.inner);
        if inner.dial == text {
            return;
        }
        text.clone_into(&mut inner.dial);
        inner.redial = true;
        inner.trouble.clear();
        inner.live.clear();
        if let Some((lan, _)) = &mut inner.lan {
            lan.befriend([]);
        }
    }

    pub fn live(&self, since: u64, stay: u64) -> Value {
        let mut inner = lock(&self.inner);
        let now = now_ms();
        let begins = inner.live.ask();
        let playing = inner.game.is_some();
        let hopeless = inner.lan.is_none() || inner.dial.is_empty() || !inner.trouble.is_empty();
        let mut connected = false;
        if let Some((lan, _)) = &mut inner.lan {
            if begins && !playing {
                lan.watch();
            }
            connected = lan.reach(now) > 0;
        }
        let state = inner.live.state(connected, hopeless);
        let me = inner.room.me();
        inner.live.view(since, &me, state, stay, now)
    }

    fn call(&self, at: &mut u64, now: u64) {
        let (text, redial, served) = {
            let inner = lock(&self.inner);
            let served = inner.lan.as_ref().is_some_and(|(lan, _)| lan.served(now));
            (inner.dial.clone(), inner.redial, served)
        };
        let list = lan::addresses(&text).unwrap_or_default();
        let named = list.iter().any(|one| lan::is_name(one));
        let again = named && !served && now.abs_diff(*at) >= DIAL_AGAIN_MS;
        if !redial && !again {
            return;
        }
        let found: Vec<(String, Option<String>)> = list
            .into_iter()
            .map(|one| (one.clone(), lan::look_up(&one)))
            .collect();
        let mut inner = lock(&self.inner);
        if inner.dial != text {
            return;
        }
        *at = now;
        let missing = found.iter().find(|(_, addr)| addr.is_none());
        let mut trouble = missing.map_or_else(String::new, |(one, _)| format!("cannot find {one}"));
        let known: Vec<&str> = found
            .iter()
            .filter_map(|(_, addr)| addr.as_deref())
            .collect();
        if let Some((lan, _)) = &mut inner.lan {
            if redial || !known.is_empty() {
                let refused = lan.befriend(known);
                if let Some(one) = refused.first() {
                    trouble = format!("cannot use {one}");
                }
            }
        }
        inner.trouble = trouble;
        inner.redial = false;
    }

    fn tick_nearby(&self, config: &lan::Config, now: u64) {
        let hello = {
            let mut inner = lock(&self.inner);
            let asleep = inner.live.forgotten() && inner.game.is_none();
            if asleep {
                inner.live.clear();
            }
            let Some((lan, socket)) = &mut inner.lan else {
                return;
            };
            if asleep {
                lan.wake(false);
            }
            let (hello, out) = lan.tick(now);
            for (to, bytes) in out {
                let _ = socket.send_to(&bytes, to);
            }
            let served = lan.reach(now) > 0;
            let quiet = lan.quiet();
            let hello =
                hello.then(|| (lan.hello(), Arc::clone(socket), lan.far(), lan.hub(), quiet));
            let reached = (lan.players(now), lan.served(now));
            if inner.reached != reached {
                inner.reached = reached;
                inner.tell(json!({"t": "near", "n": reached.0, "server": reached.1}));
            }
            if served {
                inner.repeat_says(now);
            }
            hello
        };
        let Some((bytes, socket, far, hub, quiet)) = hello else {
            return;
        };
        if let Some(hub) = hub {
            let _ = socket.send_to(&bytes, hub);
        }
        for to in far {
            for port in config.ports() {
                let _ = socket.send_to(&bytes, (to, port));
            }
        }
        for to in config.hello.iter().filter(|_| !quiet) {
            let first = SocketAddr::from((*to, config.bind.port()));
            let ours = lan::source(first).is_some_and(|ip| lan::near(ip, config.loopback));
            if *to == lan::GROUP {
                lan::listen(&socket, ours);
            }
            for port in config.ports().filter(|_| ours) {
                let _ = socket.send_to(&bytes, (*to, port));
            }
        }
    }

    fn neighbour_said(&self, from: SocketAddr, bytes: &[u8], now: u64) {
        let mut inner = lock(&self.inner);
        let Some((lan, socket)) = &mut inner.lan else {
            return;
        };
        let (out, event) = lan.hear(from, bytes, now);
        for (to, bytes) in out {
            let _ = socket.send_to(&bytes, to);
        }
        let heard = match event {
            Some(lan::Event::Pos {
                id,
                name,
                seq,
                time,
                at,
                extra,
            }) => inner
                .room
                .receive_direct(&id, &name, seq, (at, time), extra, now),
            Some(lan::Event::Bye { id, seq }) => inner.room.left_direct(&id, seq, now),
            Some(lan::Event::Say { text, .. }) => inner.room.receive(text.as_bytes(), true, now),
            Some(lan::Event::Vouched {
                server,
                feat,
                at,
                seen,
            }) => {
                inner.vouched(&server, &feat, at, seen, now);
                return;
            }
            Some(lan::Event::Rules { claims, time }) => {
                self.ruled(&mut inner, claims);
                inner.compare(time, now);
                return;
            }
            Some(lan::Event::Placed { ask, place }) => {
                if inner.seek.as_ref().is_some_and(|seek| seek.ask == ask) {
                    inner.placed(place.filter(|place| room::sane(&place.at)));
                }
                return;
            }
            Some(lan::Event::Verdict { server, text }) => {
                if inner.solo {
                    drop(inner);
                    let done = lock(&self.work).done.clone();
                    let mut inner = lock(&self.inner);
                    let before = inner.judged.len();
                    inner.judge(text.as_bytes(), &done, Some(&server));
                    let changed = before != inner.judged.len();
                    drop(inner);
                    if changed {
                        self.save();
                    }
                }
                return;
            }
            Some(
                lan::Event::Vouch { .. } | lan::Event::Claim { .. } | lan::Event::Place { .. },
            )
            | None => return,
        };
        inner.hear(heard, true);
    }

    pub fn close(&self) {
        lock(&self.work).closed = true;
        self.save_feats();
        self.wake.notify_all();
    }

    pub fn link(&self, state: &str) {
        let mut inner = lock(&self.inner);
        if inner.link != state {
            inner.link = state.to_owned();
            inner.tell(json!({"t": "link", "state": state}));
        }
    }

    pub fn summary(&self) -> Value {
        let done = lock(&self.work).done.len();
        let mut inner = lock(&self.inner);
        let now = now_ms();
        let peers = inner.room.peers(now).len();
        let near = inner.lan.as_ref().map_or(0, |(lan, _)| lan.players(now));
        let served = inner.lan.as_ref().is_some_and(|(lan, _)| lan.served(now));
        json!({"link": inner.link, "peers": peers, "near": near, "served": served, "trouble": inner.trouble, "samples": inner.room.stats,
            "worked": done, "posted": inner.posted.len(),
            "referee": inner.referee.is_some().then(|| json!({"claims": inner.refereed, "trouble": inner.referee_trouble}))})
    }

    pub fn alone(&self) {
        lock(&self.inner).solo = true;
    }

    fn hand_in(&self, inner: &Inner, claim: Vec<u8>) {
        if !inner.solo {
            self.send(inner, "claims", claim);
        } else if let Some((lan, socket)) = &inner.lan {
            if let Some((to, bytes)) = lan.claim(&claim, now_ms()) {
                let _ = socket.send_to(&bytes, to);
            }
        }
    }

    fn ruled(&self, inner: &mut Inner, claims: bool) {
        if !inner.solo || inner.rules == Some(claims) {
            return;
        }
        inner.rules = Some(claims);
        inner.resend_at = 0;
        for posted in inner.posted.values_mut().filter(|_| claims) {
            posted.next = 0;
            posted.pause = RESEND_MS / 2;
        }
        inner.tell(json!({"t": "rules", "claims": claims}));
    }

    fn send(&self, inner: &Inner, kind: &str, bytes: Vec<u8>) {
        let topic = wire::topic(&inner.room.world, kind);
        let _ = self.network.send(Packet { topic, bytes });
    }

    pub fn from_game(&self, message: &Value) {
        let now = now_ms();
        match message["t"].as_str() {
            Some("pos") => {
                if let Ok(sample) = serde_json::from_value::<Sample>(message["at"].clone()) {
                    let mut inner = lock(&self.inner);
                    inner.stamp = now.max(inner.stamp + 1);
                    let time = inner.stamp;
                    if let Some(feed) = message["feed"].as_u64() {
                        inner.room.feed_ms = feed.clamp(FEED_MIN_MS, STEP_MS);
                    }
                    for one in message["extra"].as_array().into_iter().flatten() {
                        inner.mark += 1;
                        let mark = inner.mark;
                        inner.extra.push((mark, one.clone()));
                        inner.fresh.push_back((mark, one.clone(), NEAR_REPEAT));
                    }
                    inner.near(sample, time, now);
                    let (me, name) = (inner.room.me(), inner.room.name.clone());
                    inner.live.saw(&me, &name, &[sample], &[time], now);
                    let extra = message["extra"].as_array();
                    inner.live.mates(&me, extra.map_or(&[], Vec::as_slice), now);
                    if inner.floating {
                        inner.pending.pop();
                        inner.stamps.pop();
                    }
                    inner.pending.push(sample);
                    inner.stamps.push(time);
                    inner.floating = time + STEP_SLACK_MS < inner.anchor + STEP_MS;
                    if !inner.floating {
                        inner.anchor = time;
                    }
                    let path = std::mem::take(&mut inner.pending);
                    let times = std::mem::take(&mut inner.stamps);
                    let (extra, used) = pack(&inner.extra);
                    let en = inner.extra.first().map_or(0, |(mark, _)| *mark);
                    match inner
                        .room
                        .movement_with(path, times.clone(), extra, en, now)
                    {
                        Ok(Some(bytes)) => {
                            inner.extra.drain(..used);
                            inner.anchor = time;
                            inner.floating = false;
                            self.send(&inner, "move", bytes);
                        }
                        Ok(None) => inner.floating = false,
                        Err(path) => {
                            inner.stamps = times[times.len() - path.len()..].to_vec();
                            inner.pending = path;
                        }
                    }
                    if inner.seek.is_none() && room::sane(&sample) {
                        inner.place = Some(Place {
                            at: sample,
                            time: now,
                        });
                    }
                    inner.sweep(now);
                    drop(inner);
                    self.resend(now);
                }
            }
            Some("chat") => {
                let mut inner = lock(&self.inner);
                let text = message["text"].as_str().unwrap_or_default();
                let name = inner.room.name.clone();
                let name = message["as"].as_str().unwrap_or(&name);
                match inner.room.say_as(name, text, now) {
                    Some(bytes) => {
                        let text = String::from_utf8_lossy(&bytes).into_owned();
                        if inner.says.len() < 16 {
                            inner.says.push((text, NEAR_REPEAT));
                        }
                        let me = inner.room.me();
                        let line = inner.room.chat().filter(|line| line.from == me).last();
                        if let Some(line) = line.cloned() {
                            inner.live.said(&line, now);
                        }
                        self.send(&inner, "chat", bytes);
                    }
                    None => inner.tell(
                        json!({"t": "notice", "text": "That was too fast. Try again in a moment."}),
                    ),
                }
            }
            Some("name") => {
                lock(&self.inner)
                    .room
                    .rename(message["name"].as_str().unwrap_or_default());
                self.save();
            }
            Some("inspect") => {
                let item = message["item"].as_str().unwrap_or_default();
                if item.len() == 64 && item.bytes().all(|b| b.is_ascii_hexdigit()) {
                    let mut work = lock(&self.work);
                    if !work.done.contains_key(item) {
                        work.queue.retain(|q| q != item);
                        work.queue.push_front(item.to_owned());
                        self.wake.notify_all();
                    }
                }
            }
            Some("count") => {
                if let (Some(stat), Some(n)) = (message["stat"].as_str(), message["n"].as_u64()) {
                    lock(&self.inner).count(stat, n);
                }
            }
            Some("mark") => {
                if let (Some(stat), Some(what)) =
                    (message["stat"].as_str(), message["what"].as_str())
                {
                    lock(&self.inner).mark(stat, what);
                }
            }
            Some("wallet") => {
                let inner = lock(&self.inner);
                match &inner.payer {
                    Some(payer) => drop(payer.send(Order::Quote)),
                    None if inner.solo && inner.rules != Some(true) => {
                        let why = if inner.rules.is_none() {
                            "no game server"
                        } else {
                            "claims are off"
                        };
                        inner.tell(json!({"t": "wallet", "error": why}));
                    }
                    None => inner.tell(json!({"t": "wallet", "error": "no blockchain module"})),
                }
            }
            Some("claim") => {
                let items = message["items"].as_array().into_iter().flatten();
                self.post(items.filter_map(Value::as_str));
                self.save();
            }
            _ => {}
        }
    }

    pub fn from_network(&self, topic: &str, bytes: &[u8], live: bool) {
        let now = now_ms();
        let mut inner = lock(&self.inner);
        if topic == wire::topic(&inner.room.world, "board") {
            if let Some((signer, _, list)) = album::read(bytes, &inner.room.world) {
                if signer == inner.organiser {
                    let me = inner.room.me().to_owned();
                    for line in list.iter().filter(|line| line.player == me) {
                        inner.feats.written(&line.feat);
                    }
                }
                return;
            }
            let done = lock(&self.work).done.clone();
            let before = inner.judged.clone();
            inner.judge(bytes, &done, None);
            let changed = before != inner.judged;
            drop(inner);
            if changed {
                self.save();
            }
            return;
        }
        if topic == wire::topic(&inner.room.world, "claims") {
            if let Some(inbox) = inner.referee.as_mut().filter(|all| all.len() < JUDGE_INBOX) {
                inbox.push_back(bytes.to_vec());
            }
            return;
        }
        if topic != wire::topic(&inner.room.world, "chat")
            && topic != wire::topic(&inner.room.world, "move")
        {
            return;
        }
        let heard = inner.room.receive(bytes, live, now);
        inner.hear(heard, live);
    }

    fn post<'a>(&self, items: impl Iterator<Item = &'a str>) {
        let done = lock(&self.work).done.clone();
        let mut inner = lock(&self.inner);
        for item in items {
            let Some(result) = done.get(item) else {
                continue;
            };
            if let Entry::Vacant(entry) = inner.posted.entry(item.to_owned()) {
                entry.insert(Posted::new(result, now_ms() + RESEND_MS));
                let claim = inner.hunt.claim(&inner.room.key, result);
                match &inner.payer {
                    Some(payer) => drop(payer.send(Order::Claim(item.to_owned(), claim))),
                    None => self.hand_in(&inner, claim),
                }
                inner.tell(json!({"t": "sent", "item": item}));
            }
        }
    }

    pub fn pay_with(self: &Arc<Self>, call: Call) -> std::io::Result<()> {
        let hunt: String = lock(&self.inner).hunt.treasure.chars().take(16).collect();
        let mut payer = Payer::open(self.store.with_extension(format!("{hunt}.paid.json")), call)?;
        let (orders, queue) = std::sync::mpsc::channel();
        {
            let mut inner = lock(&self.inner);
            let Inner {
                posted,
                judged,
                unsent,
                ..
            } = &mut *inner;
            posted.retain(|item, _| {
                let kept = judged.contains_key(item) || payer.knows(item) || payer.waits(item);
                if !kept {
                    unsent.insert(item.clone());
                }
                kept
            });
            inner.payer = Some(orders);
            inner.settled = payer.settled().into_iter().collect();
        }
        self.save();
        let session = Arc::downgrade(self);
        std::thread::Builder::new()
            .name("claim-pay".into())
            .spawn(move || loop {
                let order = queue.recv_timeout(PAY_EVERY);
                let Some(session) = session.upgrade() else {
                    return;
                };
                if lock(&session.work).closed {
                    return;
                }
                match order {
                    Ok(Order::Quote) => {
                        let mut answer = payer
                            .quote()
                            .unwrap_or_else(|error| json!({ "error": error }));
                        answer["t"] = json!("wallet");
                        lock(&session.inner).tell(answer);
                        continue;
                    }
                    Ok(Order::Claim(item, claim)) => payer.order(item, claim),
                    Err(std::sync::mpsc::RecvTimeoutError::Timeout) => {}
                    Err(std::sync::mpsc::RecvTimeoutError::Disconnected) => return,
                }
                for event in payer.step() {
                    session.paid(event);
                }
            })?;
        Ok(())
    }

    pub fn judge_with(
        self: &Arc<Self>,
        answer: Answer,
        others: Vec<Answer>,
        organiser: SigningKey,
        call: Call,
        from: u64,
        depth: usize,
        album: Option<(String, usize)>,
    ) -> Result<(), String> {
        let hunt = {
            let mut inner = lock(&self.inner);
            if inner.referee.is_some() {
                return Ok(());
            }
            if !answer.fits(&inner.hunt) {
                return Err("this answer does not belong to this hunt".to_owned());
            }
            if others
                .iter()
                .any(|one| !inner.prizes.contains(&one.commitment()))
            {
                return Err("one of the other answers does not belong to this hunt".to_owned());
            }
            if wire::public_hex(&organiser) != inner.organiser {
                return Err("this key did not sign the hunt".to_owned());
            }
            inner.referee = Some(VecDeque::new());
            inner.hunt.clone()
        };
        let world = hunt.world.clone();
        let mut judge = Judge::new(hunt, answer, organiser.clone(), call, from, depth);
        judge.relay.also(others);
        judge.album =
            album.map(|(server, per_day)| Album::new(&world, organiser, &server, per_day));
        let session = Arc::downgrade(self);
        std::thread::Builder::new()
            .name("claim-judge".into())
            .spawn(move || loop {
                let Some(session) = session.upgrade() else {
                    return;
                };
                if lock(&session.work).closed {
                    return;
                }
                session.referee(&mut judge);
                drop(session);
                std::thread::sleep(JUDGE_EVERY);
            })
            .map_err(|error| error.to_string())?;
        Ok(())
    }

    fn referee(&self, judge: &mut Judge) {
        let outcome = judge.step();
        let mut pages = Vec::new();
        let heard = lock(&self.inner).referee.as_mut().map(std::mem::take);
        for claim in heard.into_iter().flatten() {
            judge.relay.repeat(&claim);
            if let Some(album) = &mut judge.album {
                pages.extend(album.hear(&claim));
            }
        }
        pages.extend(judge.album.iter_mut().flat_map(Album::news));
        for entry in outcome.as_deref().unwrap_or_default() {
            eprintln!(
                "glassworks_core: claim of {} found={} place={}",
                entry.claim.player.get(..8).unwrap_or_default(),
                entry.found,
                entry.place
            );
        }
        let ready = outcome.is_ok();
        let topic = {
            let mut inner = lock(&self.inner);
            inner.refereed = judge.relay.board().entries().len();
            inner.referee_trouble = outcome.err().unwrap_or_default();
            wire::topic(&inner.room.world, "board")
        };
        for page in pages {
            self.send(&lock(&self.inner), "board", page.clone());
            self.from_network(&topic, &page, true);
        }
        for _ in 0..JUDGE_BURST {
            let now = now_ms();
            let Some((n, bytes)) = judge.relay.verdict(now).filter(|_| ready) else {
                return;
            };
            self.send(&lock(&self.inner), "board", bytes.clone());
            self.from_network(&topic, &bytes, true);
            judge.relay.told(n, now);
        }
    }

    fn paid(&self, event: Event) {
        let mut inner = lock(&self.inner);
        match event {
            Event::Paid { item, fee } => {
                inner.tell(json!({"t": "paid", "item": item, "fee": fee}));
                inner.mark("claims", &item);
            }
            Event::Landed { item } => {
                inner.tell(json!({"t": "landed", "item": item}));
                inner.ask_soon(item);
            }
            Event::Final { item } => {
                inner.tell(json!({"t": "final", "item": item}));
                if !inner.judged.contains_key(&item) {
                    inner.ask_soon(item);
                }
            }
            Event::Waiting { item, why } => {
                inner.tell(json!({"t": "waiting", "item": item, "why": why}));
            }
            Event::Unsent { item, why } => {
                inner.posted.remove(&item);
                inner.tell(json!({"t": "unsent", "item": item, "why": why}));
                drop(inner);
                self.save();
            }
        }
    }

    pub fn sent_as(&self, packet: Packet, hash: &str) {
        let mut inner = lock(&self.inner);
        if inner.hunt.judge(&packet.bytes).is_some() {
            inner.hashes.push_back((hash.to_owned(), packet));
            if inner.hashes.len() > HASHES_KEEP {
                inner.hashes.pop_front();
            }
        }
    }

    pub fn lost(&self, hash: &str) {
        let packet = {
            let mut inner = lock(&self.inner);
            let at = inner.hashes.iter().position(|(sent, _)| sent == hash);
            at.and_then(|at| inner.hashes.remove(at))
        };
        if let Some((_, packet)) = packet {
            self.refused(&packet);
        }
    }

    pub fn refused(&self, packet: &Packet) {
        let mut inner = lock(&self.inner);
        if let Some(claim) = inner.hunt.judge(&packet.bytes) {
            let next = now_ms() + REFUSED_MS;
            for posted in inner.posted.values_mut() {
                if posted.key == claim.key {
                    posted.next = next;
                    posted.pause = RESEND_MS / 2;
                }
            }
            inner.resend_at = inner.resend_at.min(next);
        }
    }

    fn resend(&self, now: u64) {
        let due = lock(&self.inner).unanswered(now);
        for item in due {
            let Some(result) = lock(&self.work).done.get(&item).copied() else {
                continue;
            };
            let inner = lock(&self.inner);
            let claim = inner.hunt.claim(&inner.room.key, &result);
            self.hand_in(&inner, claim);
        }
    }

    fn save(&self) {
        let _saving = lock(&self.saving);
        let done: BTreeMap<String, String> = lock(&self.work)
            .done
            .iter()
            .map(|(item, result)| (item.clone(), hex::encode(result)))
            .collect();
        let state = {
            let inner = lock(&self.inner);
            let sent: BTreeSet<&String> = inner.posted.keys().chain(&inner.unsent).collect();
            json!({"treasure": inner.hunt.treasure, "name": inner.room.name, "done": done,
                "sent": sent, "judged": inner.judged, "prizes": inner.prizes, "won": inner.won})
        };
        if let Err(error) = write_private(&self.store, state.to_string().as_bytes()) {
            eprintln!("cannot save progress: {error}");
        }
    }

    fn run_work(&self) {
        let (world, seed, pow) = {
            let inner = lock(&self.inner);
            (
                inner.hunt.world.clone(),
                inner.hunt.seed.clone(),
                inner.hunt.pow.clone(),
            )
        };
        loop {
            let item = {
                let mut work = lock(&self.work);
                loop {
                    if work.closed {
                        return;
                    }
                    if let Some(item) = work.queue.front() {
                        break item.clone();
                    }
                    work = self.wake.wait(work).unwrap_or_else(|e| e.into_inner());
                }
            };
            let mut told = 0;
            let result = hunt::work(hunt::item_hash(&world, &seed, &item), &pow, |step| {
                let share = u64::from(step) * 100 / u64::from(pow.steps.max(1));
                if share > told {
                    told = share;
                    lock(&self.inner).tell(json!({"t": "work", "item": item, "share": share}));
                }
                !lock(&self.work).closed
            });
            let Some(result) = result else {
                return;
            };
            {
                let mut work = lock(&self.work);
                work.queue.retain(|q| *q != item);
                work.done.insert(item.clone(), result);
            }
            self.save();
            {
                let mut inner = lock(&self.inner);
                inner.mark("worked", &item);
                inner.tell(json!({"t": "done", "item": item, "state": inner.state(&item)}));
            }
        }
    }
}

impl Inner {
    fn hear(&mut self, heard: Heard, live: bool) {
        match heard {
            Heard::Nothing => {}
            Heard::Chat(line) => {
                if live {
                    self.live.said(&line, now_ms());
                }
                self.tell(json!({"t": "chat", "id": line.from, "who": line.name, "text": line.text, "old": !live}));
            }
            Heard::Move {
                id,
                name,
                path,
                times,
                seq,
                extra,
            } => {
                self.known.insert(id.clone());
                self.live.saw(&id, &name, &path, &times, now_ms());
                self.live.mates(&id, &extra, now_ms());
                self.tell(
                    json!({"t": "peer", "id": id, "name": name, "path": path, "times": times,
                    "seq": seq, "extra": extra}),
                );
            }
            Heard::Left(id) => {
                self.known.remove(&id);
                self.live.left(&id);
                self.tell(json!({"t": "left", "id": id}));
            }
        }
    }

    fn near(&mut self, sample: Sample, time: u64, now: u64) {
        let Inner {
            lan,
            fresh,
            room,
            shown,
            ..
        } = self;
        let Some((lan, socket)) = lan.as_ref().filter(|(lan, _)| lan.reach(now) > 0) else {
            fresh.clear();
            return;
        };
        let still =
            |(last, at): &(Sample, u64)| *last == sample && now.saturating_sub(*at) < STILL_MS;
        if fresh.is_empty() && shown.as_ref().is_some_and(still) {
            return;
        }
        fresh.retain(|(_, one, _)| one.to_string().len() <= NEAR_EXTRA);
        let (mut extra, mut size) = (Vec::new(), 0);
        for (mark, one, left) in fresh.iter_mut() {
            size += one.to_string().len() + 24;
            if size > NEAR_EXTRA + 24 {
                break;
            }
            extra.push((*mark, one.clone()));
            *left -= 1;
        }
        fresh.retain(|(_, _, left)| *left > 0);
        let seq = room.next_seq(now);
        for (to, bytes) in lan.pos(seq, time, sample, &room.name, extra, now) {
            let _ = socket.send_to(&bytes, to);
        }
        *shown = Some((sample, now));
    }

    fn tell(&self, message: Value) {
        if let Some(game) = &self.game {
            let _ = game.send(message);
        }
    }

    fn state(&self, item: &str) -> &'static str {
        match self.judged.get(item) {
            Some(true) if self.won.contains_key(item) => "prize",
            Some(true) => "treasure",
            Some(false) => "empty",
            None if self.posted.contains_key(item) => "sent",
            None => "worked",
        }
    }

    fn unanswered(&mut self, now: u64) -> Vec<String> {
        if now < self.resend_at {
            return Vec::new();
        }
        self.resend_at = now + RESEND_CHECK_MS;
        let mut due = Vec::new();
        for (item, posted) in &mut self.posted {
            if self.judged.contains_key(item)
                || self.payer.is_some() && !self.settled.contains(item)
            {
                continue;
            }
            if now >= posted.next {
                posted.pause = (posted.pause * 2).min(RESEND_MAX_MS);
                posted.next = now + posted.pause;
                due.push(item.clone());
            }
            self.resend_at = self.resend_at.min(posted.next);
        }
        due
    }

    fn repeat_says(&mut self, now: u64) {
        let Some((lan, socket)) = &self.lan else {
            return;
        };
        for (text, left) in &mut self.says {
            let seq = self.room.next_seq(now);
            for (to, bytes) in lan.say(seq, text, now) {
                let _ = socket.send_to(&bytes, to);
            }
            *left -= 1;
        }
        self.says.retain(|(_, left)| *left > 0);
    }

    fn compare(&mut self, time: u64, now: u64) {
        let apart = time.abs_diff(now);
        let shift = SHIFT.load(Ordering::Relaxed);
        if !self.solo || time == 0 || apart < CLOCK_MS && shift == self.shift {
            return;
        }
        if let Some((lan, _)) = &mut self.lan {
            lan.renew();
        }
        self.room.new_time();
        self.live.clear();
        self.shift = time as i64 - own_ms() as i64;
        SHIFT.store(self.shift, Ordering::Relaxed);
        self.begun = time;
        self.album_at = 0;
        self.shown = None;
        self.pending.clear();
        self.stamps.clear();
        self.mark = self.mark.max(time << 10);
        for posted in self.posted.values_mut() {
            posted.next = 0;
        }
        self.vouch_at = 0;
        self.resend_at = 0;
        self.anchor = 0;
        self.stamp = 0;
        eprintln!(
            "Glassworks: the clock of this computer is wrong by {} s. The game uses the time of the server.",
            apart / 1000
        );
    }

    fn complain(&mut self, why: &str) {
        if self.game.is_some() && self.told != why {
            why.clone_into(&mut self.told);
            eprintln!("Glassworks: {why}");
            self.tell(json!({"t": "trouble", "text": why}));
        }
    }

    fn explain(&mut self, now: u64) {
        let served = self.lan.as_ref().is_some_and(|(lan, _)| lan.served(now));
        if !self.solo || served {
            self.begun = now;
            if served && self.told.starts_with("No ") {
                self.told.clear();
            }
            return;
        }
        if now.saturating_sub(self.begun) < PATIENCE_MS {
            return;
        }
        let why = if self.trouble.is_empty() {
            format!(
                "No answer from the game server {}. Is UDP port {} open in the firewall?",
                self.dial,
                lan::PORT
            )
        } else {
            format!(
                "No game server: {}. Is the internet connection working?",
                self.trouble
            )
        };
        self.complain(&why);
    }

    fn vouched(&mut self, server: &str, feat: &str, at: u64, seen: (u64, u64, String), now: u64) {
        if self.feats.earned(feat) != Some(at) || seen.0 < album::LEAST_SECS {
            return;
        }
        let line = Line::new(
            &self.room.key,
            &self.room.world,
            &self.room.name,
            feat,
            at,
            seen,
        );
        if line.holds(&self.room.world, server) {
            self.feats.prove(server, line);
            self.vouch_at = now;
            self.album_at = now + VOUCH_MS;
            self.album_pause = ALBUM_MS;
        }
    }

    fn count(&mut self, stat: &str, n: u64) {
        let news = self.feats.count(stat, n, now_ms());
        self.tell_feats(&news);
    }

    fn mark(&mut self, stat: &str, what: &str) {
        let news = self.feats.mark(stat, what, now_ms());
        self.tell_feats(&news);
    }

    fn tell_feats(&self, news: &[&Feat]) {
        for one in news {
            self.tell(json!({"t": "feat", "id": one.id, "name": one.name, "text": one.text}));
        }
    }

    fn ask_soon(&mut self, item: String) {
        let next = now_ms() + ANSWER_MS;
        if let Some(posted) = self.posted.get_mut(&item) {
            posted.next = next;
            posted.pause = ANSWER_MS;
        }
        self.resend_at = self.resend_at.min(next);
        self.settled.insert(item);
    }

    fn look_for_place(&mut self, now: u64) {
        let Some(seek) = &self.seek else {
            return;
        };
        let hopeless = self.dial.is_empty() || !self.trouble.is_empty();
        if hopeless || seek.since.elapsed() >= PLACE_WAIT {
            self.placed(None);
        } else if let Some((lan, socket)) = &self.lan {
            if let Some((to, bytes)) = lan.place(seek.ask, now) {
                let _ = socket.send_to(&bytes, to);
            }
        }
    }

    fn placed(&mut self, told: Option<Place>) {
        if let Some(seek) = self.seek.take() {
            let at = told.or(seek.own).map(|place| place.at);
            self.tell(json!({"t": "place", "at": at, "server": told.is_some()}));
        }
    }

    fn sweep(&mut self, now: u64) {
        let here: BTreeSet<String> = self.room.peers(now).keys().cloned().collect();
        let gone: Vec<String> = self.known.difference(&here).cloned().collect();
        for id in gone {
            self.known.remove(&id);
            self.tell(json!({"t": "left", "id": id}));
        }
    }

    fn room_for_finder(&mut self, id: &str, place: u32) -> bool {
        if self.verdicts.contains_key(id) || self.verdicts.len() < 2 * NOTICES {
            return true;
        }
        let last = self
            .verdicts
            .iter()
            .filter(|(_, verdict)| verdict["mine"] == false)
            .max_by_key(|(_, verdict)| verdict["place"].as_u64())
            .filter(|(_, verdict)| verdict["place"].as_u64() > Some(u64::from(place)))
            .map(|(id, _)| id.clone());
        last.is_some_and(|last| self.verdicts.remove(&last).is_some())
    }

    fn judge(&mut self, bytes: &[u8], done: &BTreeMap<String, [u8; 32]>, server: Option<&str>) {
        let Some((signer, body)) = wire::open(bytes) else {
            return;
        };
        let Body::Verdict {
            world,
            hunt,
            player,
            key,
            found,
            place,
            salt,
        } = body
        else {
            return;
        };
        let mine = player == self.room.me();
        let which = if hunt == self.hunt.treasure {
            Some(0)
        } else {
            let n = self.prizes.iter().position(|one| *one == hunt);
            n.map(|n| n + 1)
        };
        let answer = Answer {
            salt,
            key: key.clone(),
        };
        if signer != self.organiser && server != Some(signer.as_str())
            || world != self.hunt.world
            || which.is_none()
            || found && answer.commitment() != hunt
            || !(mine || found && self.room_for_finder(&format!("{player}{key}"), place))
        {
            return;
        }
        let who = if mine {
            self.room.name.clone()
        } else {
            self.room
                .peers(now_ms())
                .get(&player)
                .map_or_else(|| player.chars().take(8).collect(), |p| p.name.clone())
        };
        let item = done
            .iter()
            .find(|(_, result)| mine && wire::public_hex(&hunt::item_key(result)) == key)
            .map(|(item, _)| item.clone());
        if let Some(item) = &item {
            self.judged.insert(item.clone(), found);
            if let Some(n) = which.filter(|n| found && *n > 0) {
                self.won.insert(item.clone(), n);
            }
        }
        let verdict = json!({"t": "verdict", "who": who, "mine": mine, "found": found, "place": place, "item": item, "prize": which});
        if self
            .verdicts
            .insert(format!("{player}{key}"), verdict.clone())
            .is_none()
        {
            self.tell(verdict);
        }
        if mine && found {
            self.mark("treasures", key.as_str());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::wire::PowParams;
    use std::sync::mpsc::{channel, Receiver};
    use std::time::Duration;

    const FAST: PowParams = PowParams {
        mem_kib: 64,
        steps: 4,
    };

    struct Player {
        session: Arc<Session>,
        game: Receiver<Value>,
        network: Receiver<Packet>,
    }

    fn item(n: u8) -> String {
        hex::encode([n; 32])
    }

    fn answer() -> Answer {
        let result = hunt::work(hunt::item_hash("w", "s", &item(7)), &FAST, |_| true).unwrap();
        Answer {
            salt: "5a".repeat(32),
            key: wire::public_hex(&hunt::item_key(&result)),
        }
    }

    fn hunt() -> Hunt {
        Hunt {
            world: "w".into(),
            seed: "s".into(),
            pow: FAST,
            treasure: answer().commitment(),
            hints: vec!["under glass".into()],
        }
    }

    fn organiser() -> SigningKey {
        SigningKey::from_bytes(&[9; 32])
    }

    fn folder(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("glassworks-{}-{name}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        dir
    }

    fn join(name: &str, dir: &Path) -> Player {
        let (network, sent) = channel();
        let session =
            Session::start(hunt(), wire::public_hex(&organiser()), name, dir, network).unwrap();
        let (game, heard) = channel();
        session.attach(game);
        Player {
            session,
            game: heard,
            network: sent,
        }
    }

    fn wait(from: &Receiver<Value>, kind: &str) -> Value {
        loop {
            let message = from.recv_timeout(Duration::from_secs(20)).expect(kind);
            if message["t"] == kind {
                return message;
            }
        }
    }

    fn deliver(from: &Player, to: &Player) {
        while let Ok(packet) = from.network.try_recv() {
            to.session.from_network(&packet.topic, &packet.bytes, true);
        }
    }

    #[test]
    fn a_feat_is_told_once_and_kept() {
        let dir = folder("feats");
        let a = join("Ada", &dir);
        a.session
            .from_game(&json!({"t": "count", "stat": "glass", "n": 3}));
        assert_eq!(wait(&a.game, "feat")["id"], "oops");
        a.session
            .from_game(&json!({"t": "count", "stat": "glass", "n": -3}));
        a.session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&a.game, "done");
        a.session.detach();
        a.session.close();
        std::fs::remove_file(dir.join("feats.json")).unwrap();
        let again = join("Ada", &dir);
        let stats = again.session.feats()["stats"].clone();
        let worked = stats
            .as_array()
            .unwrap()
            .iter()
            .find(|one| one["id"] == "worked");
        assert_eq!(worked.unwrap()["value"], 1);
    }

    #[test]
    fn two_players_meet_talk_and_part() {
        let (a, b) = (join("Ada", &folder("a")), join("Bruno", &folder("b")));
        let welcome = wait(&b.game, "welcome");
        assert_eq!(welcome["hints"][0], "under glass");
        a.session
            .from_game(&json!({"t": "pos", "at": [1.0, 0.0, 2.0, 0.5, 0, 1.0]}));
        a.session.from_game(&json!({"t": "chat", "text": "hello"}));
        deliver(&a, &b);
        let peer = wait(&b.game, "peer");
        assert_eq!(
            (&peer["name"], &peer["path"][0][2]),
            (&json!("Ada"), &json!(2.0))
        );
        assert_eq!(wait(&b.game, "chat")["text"], "hello");
        a.session.detach();
        deliver(&a, &b);
        assert_eq!(wait(&b.game, "left")["id"], peer["id"]);
    }

    fn free_ports() -> u16 {
        loop {
            let first = UdpSocket::bind("127.0.0.1:0").unwrap();
            let port = first.local_addr().unwrap().port();
            if port < u16::MAX && UdpSocket::bind(("127.0.0.1", port + 1)).is_ok() {
                return port;
            }
        }
    }

    fn neighbours(a: &Player, b: &Player) {
        let config = lan::Config {
            bind: ([127, 0, 0, 1], free_ports()).into(),
            span: 2,
            hello: vec![[127, 0, 0, 1].into()],
            loopback: true,
        };
        a.session.nearby(config.clone()).unwrap();
        b.session.nearby(config).unwrap();
        let end = std::time::Instant::now() + Duration::from_secs(10);
        while a.session.summary()["near"] != 1 || b.session.summary()["near"] != 1 {
            assert!(
                std::time::Instant::now() < end,
                "the players did not find each other"
            );
            std::thread::sleep(Duration::from_millis(20));
        }
    }

    fn walk(player: &Player, from: usize, steps: usize, extra: &dyn Fn(usize) -> Vec<Value>) {
        for n in from..from + steps {
            let at = json!([n as f32 * 0.1, 0.0, 2.0, 0.5, 0, 2.0]);
            player
                .session
                .from_game(&json!({"t": "pos", "at": at, "extra": extra(n)}));
            std::thread::sleep(Duration::from_millis(50));
        }
    }

    fn peers(player: &Player) -> Vec<Value> {
        std::thread::sleep(Duration::from_millis(200));
        std::iter::from_fn(|| player.game.try_recv().ok())
            .filter(|message| message["t"] == "peer")
            .collect()
    }

    fn all<'a>(messages: &'a [Value], field: &'a str) -> Vec<&'a Value> {
        let lists = messages
            .iter()
            .filter_map(|message| message[field].as_array());
        lists.flatten().collect()
    }

    #[test]
    fn positions_reach_a_neighbour_without_messaging_and_messaging_adds_nothing_twice() {
        let (a, b) = (
            join("Ada", &folder("near-a")),
            join("Bruno", &folder("near-b")),
        );
        neighbours(&a, &b);
        let stones = |n: usize| {
            if n % 10 == 3 {
                vec![json!({"k": "stone", "n": n})]
            } else {
                vec![]
            }
        };
        b.session
            .from_game(&json!({"t": "pos", "at": [0.0, 0.0, 0.0, 0.0, 0, 0.0], "feed": 50}));
        walk(&a, 0, 40, &stones);
        let fast = peers(&b);
        let times: Vec<u64> = all(&fast, "times")
            .iter()
            .filter_map(|t| t.as_u64())
            .collect();
        assert!(times.len() >= 36, "{} of 40 samples arrived", times.len());
        assert!(times.windows(2).all(|pair| pair[0] < pair[1]));
        assert!(fast
            .windows(2)
            .all(|pair| pair[0]["seq"].as_u64() < pair[1]["seq"].as_u64()));
        assert_eq!(all(&fast, "extra").len(), 4);
        assert_eq!(fast[0]["name"], "Ada");
        deliver(&a, &b);
        walk(&a, 40, 4, &|_| vec![]);
        let after = peers(&b);
        assert!(all(&after, "times").len() <= 4);
        assert_eq!(all(&after, "extra").len(), 0);
        let stats = b.session.summary()["samples"].clone();
        assert!(stats["repeated"].as_u64() >= Some(6), "{stats}");
        assert_eq!(
            stats["extras_repeated"].as_u64().map(|n| n >= 4),
            Some(true),
            "{stats}"
        );
        assert_eq!(stats["relayed"], 0);
        a.session.detach();
        assert_eq!(wait(&b.game, "left")["id"], fast[0]["id"]);
    }

    #[test]
    fn a_renamed_module_takes_over_the_player_and_the_work_of_the_former_one() {
        let data = folder("adopt");
        let (old, older) = (data.join("former/a1"), data.join("former/b2"));
        for (at, key) in [(&older, "older"), (&old, "newer")] {
            std::fs::create_dir_all(at).unwrap();
            std::fs::write(at.join("player.key"), key).unwrap();
            std::fs::write(at.join("w.json"), key).unwrap();
            std::thread::sleep(Duration::from_millis(30));
        }
        let store = data.join("now/c3");
        assert!(!Session::adopt(&store, "nobody").unwrap());
        assert!(Session::adopt(&store, "former").unwrap());
        for name in ["player.key", "w.json"] {
            assert_eq!(std::fs::read_to_string(store.join(name)).unwrap(), "newer");
        }
        std::fs::write(store.join("w.json"), "mine").unwrap();
        assert!(!Session::adopt(&store, "former").unwrap());
        assert_eq!(
            std::fs::read_to_string(store.join("w.json")).unwrap(),
            "mine"
        );
        assert!(old.join("player.key").exists());
    }

    fn server(seed: u8) -> u16 {
        let socket = UdpSocket::bind("127.0.0.1:0").unwrap();
        let port = socket.local_addr().unwrap().port();
        std::thread::spawn(move || {
            lan::serve(
                &socket,
                Lan::new(SigningKey::from_bytes(&[seed; 32]), "w", 9, false),
                crate::tally::Tally::default(),
                crate::desk::Desk::default(),
                now_ms,
            )
        });
        port
    }

    fn alone() -> lan::Config {
        lan::Config {
            bind: ([127, 0, 0, 1], 0).into(),
            span: 1,
            hello: vec![],
            loopback: false,
        }
    }

    fn sit(name: &str) -> (Arc<Session>, Receiver<Packet>) {
        let (network, sent) = channel();
        let organiser = wire::public_hex(&organiser());
        let session = Session::start(hunt(), organiser, name, &folder(name), network).unwrap();
        session.nearby(alone()).unwrap();
        (session, sent)
    }

    fn until(what: &str, mut holds: impl FnMut() -> bool) {
        let end = std::time::Instant::now() + Duration::from_secs(20);
        while !holds() {
            assert!(std::time::Instant::now() < end, "{what}");
            std::thread::sleep(Duration::from_millis(50));
        }
    }

    fn step(player: &Player, x: f32) {
        let at = json!([x, 0.1, 2.0, 0.5, 0, 2.0]);
        player.session.from_game(&json!({"t": "pos", "at": at}));
    }

    fn shown(view: &Value) -> Vec<&str> {
        let all = view["players"].as_array().unwrap();
        all.iter().filter_map(|one| one["name"].as_str()).collect()
    }

    fn player_at(hub: &str, name: &str) -> Player {
        let player = join(name, &folder(name));
        player.session.nearby(alone()).unwrap();
        player.session.dial(hub);
        assert_eq!(wait(&player.game, "near")["server"], true);
        player
    }

    #[test]
    fn a_watcher_sees_movement_chat_and_goodbye_and_nobody_sees_the_watcher() {
        let hub = format!("127.0.0.1:{}", server(11));
        let a = player_at(&hub, "live-ada");
        let (map, unsent) = sit("live-map");
        map.dial(&hub);
        assert_eq!(map.live(0, 30)["state"], "connecting");
        until("connected", || map.live(0, 30)["state"] == "connected");
        let (mut since, mut path, mut x) = (0, Vec::new(), 0.0);
        until("movement", || {
            x += 0.1;
            step(&a, x);
            let view = map.live(since, 30);
            assert!(view["n"].as_u64().unwrap() >= since);
            since = view["n"].as_u64().unwrap();
            for one in view["players"].as_array().unwrap() {
                assert_eq!(one["id"], lock(&a.session.inner).room.me());
                assert_eq!((&one["me"], &one["agent"]), (&json!(false), &json!(false)));
                path.extend(one["path"].as_array().unwrap().clone());
            }
            path.len() >= 10
        });
        let xs: Vec<f64> = path.iter().map(|one| one[1].as_f64().unwrap()).collect();
        let times: Vec<u64> = path.iter().map(|one| one[0].as_u64().unwrap()).collect();
        assert!(xs.windows(2).all(|pair| pair[0] < pair[1]), "{xs:?}");
        assert!(times.windows(2).all(|pair| pair[0] < pair[1]), "{times:?}");
        assert!(times.last().unwrap().abs_diff(now_ms()) < 1_000);
        a.session.from_game(&json!({"t": "chat", "text": "hello"}));
        let mut heard = Vec::new();
        until("chat", || {
            let view = map.live(since, 30);
            since = view["n"].as_u64().unwrap();
            heard.extend(view["says"].as_array().unwrap().clone());
            !heard.is_empty()
        });
        std::thread::sleep(Duration::from_millis(600));
        heard.extend(map.live(since, 30)["says"].as_array().unwrap().clone());
        assert_eq!(heard.len(), 1, "one line is told once");
        assert_eq!(
            (&heard[0]["text"], &heard[0]["name"]),
            (&json!("hello"), &json!("live-ada"))
        );
        step(&a, x);
        assert_eq!(a.session.summary()["near"], 0);
        assert_eq!(a.session.summary()["peers"], 0);
        a.session.detach();
        until("goodbye", || map.live(since, 30)["players"] == json!([]));
        let seen: Vec<Value> = a.game.try_iter().collect();
        assert!(seen
            .iter()
            .all(|one| one["t"] != "peer" && one["t"] != "left"));
        assert!(unsent.try_recv().is_err(), "the map sends no message");
    }

    #[test]
    fn the_map_stays_live_after_the_game_and_sleeps_when_it_is_closed() {
        let socket = UdpSocket::bind("127.0.0.1:0").unwrap();
        let (front, back) = (socket.local_addr().unwrap(), server(12));
        let count = Arc::new(std::sync::atomic::AtomicU64::new(0));
        let counted = Arc::clone(&count);
        std::thread::spawn(move || {
            let (mut buffer, mut home) = ([0u8; 2048], None);
            let back: SocketAddr = ([127, 0, 0, 1], back).into();
            while let Ok((size, from)) = socket.recv_from(&mut buffer) {
                if from == back {
                    let _ = home.map(|home| socket.send_to(&buffer[..size], home));
                } else {
                    home = Some(from);
                    counted.fetch_add(1, Ordering::Relaxed);
                    let _ = socket.send_to(&buffer[..size], back);
                }
            }
        });
        let b = player_at(&format!("127.0.0.1:{back}"), "after-bruno");
        let (map, _unsent) = sit("after-map");
        map.dial(&front.to_string());
        until("connected", || map.live(0, 30)["state"] == "connected");
        let me = lock(&map.inner).room.me();
        let (game, heard) = channel();
        map.attach(game);
        let a = Player {
            session: Arc::clone(&map),
            game: heard,
            network: channel().1,
        };
        assert_eq!(wait(&a.game, "welcome")["me"], me);
        let mut x = 0.0;
        until("both on the map while playing", || {
            x += 0.1;
            step(&a, x);
            step(&b, x + 50.0);
            shown(&map.live(0, 30)).len() == 2
        });
        let view = map.live(0, 30);
        let own = view["players"].as_array().unwrap();
        assert!(own.iter().any(|one| one["id"] == me && one["me"] == true));
        assert_eq!(wait(&b.game, "peer")["id"], me);
        map.detach();
        assert_eq!(wait(&b.game, "left")["id"], me);
        let since = map.live(0, 30)["n"].as_u64().unwrap();
        let mut moved = 0;
        until("the other still moves", || {
            x += 0.1;
            step(&b, x + 50.0);
            let view = map.live(since, 30);
            assert_eq!(shown(&view), ["after-bruno"]);
            moved = view["players"][0]["path"].as_array().unwrap().len();
            moved >= 10
        });
        assert!(b.game.try_iter().all(|one| one["t"] != "peer"));
        std::thread::sleep(crate::live::WATCH + Duration::from_millis(500));
        let quiet = count.load(Ordering::Relaxed);
        std::thread::sleep(Duration::from_millis(2_500));
        assert_eq!(count.load(Ordering::Relaxed), quiet, "the map is closed");
        until("the map opens again", || {
            x += 0.1;
            step(&b, x + 50.0);
            shown(&map.live(0, 30)) == ["after-bruno"]
        });
    }

    #[test]
    fn a_new_address_clears_the_map_and_moves_it_to_the_other_server() {
        let (one, two) = (server(13), server(14));
        let (one, two) = (format!("127.0.0.1:{one}"), format!("127.0.0.1:{two}"));
        let (a, b) = (player_at(&one, "move-ada"), player_at(&two, "move-bruno"));
        let (map, _unsent) = sit("move-map");
        for (hub, name) in [(&one, "move-ada"), (&two, "move-bruno"), (&one, "move-ada")] {
            map.dial(hub);
            let view = map.live(0, 30);
            assert_eq!(view["players"], json!([]));
            assert_eq!(view["state"], "connecting");
            let mut x = 0.0;
            until(name, || {
                x += 0.1;
                step(&a, x);
                step(&b, x);
                let view = map.live(0, 30);
                assert!(shown(&view).iter().all(|one| *one == name));
                !shown(&view).is_empty()
            });
        }
        map.dial("nowhere.invalid");
        until("no answer", || map.live(0, 30)["state"] == "no answer");
    }

    #[test]
    fn two_players_who_cannot_reach_each_other_meet_through_a_server() {
        let (a, b) = (
            join("Ada", &folder("hub-a")),
            join("Bruno", &folder("hub-b")),
        );
        let hub = format!("udp://localhost:{}/", server(9));
        for player in [&a, &b] {
            player.session.nearby(alone()).unwrap();
            player.session.dial(&hub);
            assert_eq!(wait(&player.game, "near")["server"], true);
        }
        b.session
            .from_game(&json!({"t": "pos", "at": [0.0, 0.0, 0.0, 0.0, 0, 0.0], "feed": 50}));
        walk(&a, 0, 40, &|_| vec![]);
        let heard = peers(&b);
        assert!(all(&heard, "times").len() >= 34, "{}", heard.len());
        assert_eq!(heard[0]["name"], "Ada");
        assert_eq!(b.session.summary()["near"], 1);
        a.session
            .from_game(&json!({"t": "chat", "text": "hello through the server"}));
        let line = wait(&b.game, "chat");
        assert_eq!(
            (&line["who"], &line["text"]),
            (&json!("Ada"), &json!("hello through the server"))
        );
        std::thread::sleep(Duration::from_millis(700));
        let again = b.game.try_iter().any(|one| one["t"] == "chat");
        assert!(!again, "one line is shown once");
        a.session.detach();
        assert_eq!(wait(&b.game, "left")["id"], heard[0]["id"]);
    }

    #[test]
    fn the_server_judges_claims_without_a_chain() {
        let (a, b, far) = (
            join("Ada", &folder("desk-a")),
            join("Bruno", &folder("desk-b")),
            join("Cleo", &folder("desk-c")),
        );
        let world = lock(&a.session.inner).room.world.clone();
        let state = folder("desk-server");
        std::fs::create_dir_all(&state).unwrap();
        std::fs::write(state.join("answer.json"), json!(answer()).to_string()).unwrap();
        let socket = UdpSocket::bind("127.0.0.1:0").unwrap();
        let hub = format!("127.0.0.1:{}", socket.local_addr().unwrap().port());
        let work = hunt::item_hash("w", "s", &item(8));
        let side = Answer {
            salt: "6b".repeat(32),
            key: wire::public_hex(&hunt::item_key(&hunt::work(work, &FAST, |_| true).unwrap())),
        };
        std::fs::write(state.join("prizes.json"), json!([side]).to_string()).unwrap();
        a.session.prizes(vec![side.commitment()]);
        b.session.prizes(vec![side.commitment()]);
        let desk = crate::desk::Desk::open(&state, hunt());
        std::thread::spawn(move || {
            let key = SigningKey::from_bytes(&[8; 32]);
            let tally = crate::tally::Tally::default();
            lan::serve(
                &socket,
                Lan::new(key, &world, 9, false),
                tally,
                desk,
                now_ms,
            )
        });
        for (player, x) in [(&a, 0.0), (&b, 5.0), (&far, 200.0)] {
            player.session.alone();
            player
                .session
                .nearby(lan::Config {
                    bind: ([127, 0, 0, 1], 0).into(),
                    span: 1,
                    hello: vec![],
                    loopback: false,
                })
                .unwrap();
            player.session.dial(&hub);
            assert_eq!(wait(&player.game, "near")["server"], true);
            player
                .session
                .from_game(&json!({"t": "pos", "at": [x, 0.0, 0.0, 0.0, 0, 0.0], "feed": 50}));
        }
        assert_eq!(wait(&a.game, "rules")["claims"], false);
        a.session.from_game(&json!({"t": "wallet"}));
        assert_eq!(wait(&a.game, "wallet")["error"], "claims are off");
        crate::desk::switch(&state, true).unwrap();
        assert_eq!(wait(&a.game, "rules")["claims"], true);
        for n in [6, 7, 8] {
            a.session
                .from_game(&json!({"t": "inspect", "item": item(n)}));
            wait(&a.game, "done");
        }
        for (n, found) in [(6, false), (8, true), (7, true)] {
            a.session
                .from_game(&json!({"t": "claim", "items": [item(n)]}));
            let verdict = wait(&a.game, "verdict");
            assert_eq!(
                (&verdict["found"], &verdict["item"]),
                (&json!(found), &json!(item(n)))
            );
            assert_eq!(verdict["prize"] == 1, n == 8);
        }
        let news = wait(&b.game, "verdict");
        assert_eq!(
            (&news["mine"], &news["found"]),
            (&json!(false), &json!(true))
        );
        assert!(a
            .network
            .try_iter()
            .all(|one| !one.topic.contains("claims")));
    }

    #[test]
    fn a_friend_named_in_the_game_is_found_without_any_announcement() {
        let (a, b) = (
            join("Ada", &folder("friend-a")),
            join("Bruno", &folder("friend-b")),
        );
        let config = lan::Config {
            bind: ([127, 0, 0, 1], free_ports()).into(),
            span: 2,
            hello: vec![],
            loopback: true,
        };
        a.session.nearby(config.clone()).unwrap();
        b.session.nearby(config).unwrap();
        std::thread::sleep(Duration::from_millis(600));
        assert_eq!(a.session.summary()["near"], 0);
        a.session.dial("127.0.0.1, nowhere.invalid");
        assert_eq!(wait(&a.game, "near")["n"], 1);
        assert_eq!(wait(&b.game, "near")["n"], 1);
        let trouble = a.session.summary()["trouble"].clone();
        assert_eq!(trouble, "cannot find nowhere.invalid");
    }

    #[test]
    fn a_game_that_asks_for_nothing_gets_five_samples_a_second_and_remote_players_the_same() {
        let (a, b) = (
            join("Ada", &folder("slow-a")),
            join("Bruno", &folder("slow-b")),
        );
        let c = join("Cleo", &folder("slow-c"));
        neighbours(&a, &b);
        b.session
            .from_game(&json!({"t": "pos", "at": [0.0, 0.0, 0.0, 0.0, 0, 0.0]}));
        walk(&a, 0, 60, &|n| {
            if n == 30 {
                vec![json!({"k": "stone"})]
            } else {
                vec![]
            }
        });
        let near = peers(&b);
        let shown = all(&near, "times").len();
        assert!((13..=16).contains(&shown), "{shown} samples in 3 s");
        assert_eq!(all(&near, "extra").len(), 1);
        while let Ok(packet) = a.network.try_recv() {
            c.session.from_network(&packet.topic, &packet.bytes, true);
            b.session.from_network(&packet.topic, &packet.bytes, true);
        }
        let far = peers(&c);
        let times: Vec<u64> = all(&far, "times")
            .iter()
            .filter_map(|t| t.as_u64())
            .collect();
        assert!(
            (12..=16).contains(&times.len()),
            "{} samples for the remote player",
            times.len()
        );
        assert!(
            times.windows(2).all(|pair| pair[1] - pair[0] >= 150),
            "{times:?}"
        );
        assert_eq!(all(&far, "extra").len(), 1);
        assert_eq!(all(&peers(&b), "extra").len(), 0);
        assert!(far
            .iter()
            .all(|message| message["path"].as_array().map(Vec::len) <= Some(16)));
    }

    fn verdict(player: &Player, claim: &hunt::Claim, salt: String) -> Value {
        let body = Body::Verdict {
            world: "w".into(),
            hunt: hunt().treasure,
            player: claim.player.clone(),
            key: claim.key.clone(),
            found: answer().wins(claim),
            place: 1,
            salt,
        };
        let bytes = wire::seal(&organiser(), &body);
        player
            .session
            .from_network(&wire::topic("w", "board"), &bytes, true);
        wait(&player.game, "verdict")
    }

    #[test]
    fn the_player_chooses_each_claim_and_learns_the_answer_only_from_the_verdict() {
        let dir = folder("post");
        let a = join("Ada", &dir);
        for n in [5, 6, 7] {
            a.session
                .from_game(&json!({"t": "inspect", "item": item(n)}));
            assert_eq!(wait(&a.game, "done")["state"], "worked");
        }
        assert!(a.network.try_recv().is_err());
        a.session
            .from_game(&json!({"t": "claim", "items": [item(6), item(7), item(9)]}));
        let claims: Vec<_> = (0..2)
            .map(|_| {
                let packet = a.network.recv_timeout(Duration::from_secs(5)).unwrap();
                hunt().judge(&packet.bytes).unwrap()
            })
            .collect();
        assert!(a.network.try_recv().is_err());
        a.session
            .from_game(&json!({"t": "claim", "items": [item(6)]}));
        assert!(a.network.try_recv().is_err());
        let rival = hunt::Claim {
            player: "ab".into(),
            key: answer().key,
        };
        assert_eq!(verdict(&a, &rival, answer().salt)["item"], Value::Null);
        assert_eq!(verdict(&a, &claims[0], String::new())["found"], false);
        let won = verdict(&a, &claims[1], answer().salt);
        assert_eq!(
            (&won["found"], &won["item"]),
            (&json!(true), &json!(item(7)))
        );
        a.session.close();
        let again = join("Ada", &dir);
        let done = wait(&again.game, "welcome")["done"].clone();
        let states: Vec<_> = (0..3).map(|i| done[i]["state"].as_str().unwrap()).collect();
        assert_eq!(states, ["worked", "empty", "treasure"]);
    }

    #[test]
    fn finished_work_survives_a_restart_and_stays_private() {
        use std::os::unix::fs::PermissionsExt;
        let dir = folder("save");
        let a = join("Ada", &dir);
        a.session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&a.game, "done");
        a.session.close();
        let again = join("Ada", &dir);
        assert_eq!(wait(&again.game, "welcome")["done"][0]["state"], "worked");
        for file in ["player.key", "w.json"] {
            let mode = std::fs::metadata(dir.join(file))
                .unwrap()
                .permissions()
                .mode();
            assert_eq!(mode & 0o777, 0o600);
        }
    }

    #[test]
    fn wrong_claims_of_others_cannot_crowd_out_verdicts() {
        let a = join("Ada", &folder("crowd"));
        let me = wait(&a.game, "welcome")["me"].as_str().unwrap().to_owned();
        let verdict = |player: &str, key: String, found, place| {
            let body = Body::Verdict {
                world: "w".into(),
                hunt: hunt().treasure,
                player: player.to_owned(),
                key,
                found,
                place,
                salt: if found { answer().salt } else { String::new() },
            };
            let bytes = wire::seal(&organiser(), &body);
            a.session
                .from_network(&wire::topic("w", "board"), &bytes, true);
        };
        for n in 0..300 {
            verdict("ab", n.to_string(), false, n);
        }
        verdict(&me, "cd".into(), false, 301);
        verdict("ab", answer().key, true, 1);
        assert_eq!(wait(&a.game, "verdict")["place"], 301);
        assert_eq!(wait(&a.game, "verdict")["found"], true);
        assert!(a.game.try_recv().is_err());
    }

    #[test]
    fn a_claim_is_sent_again_until_its_verdict_arrives() {
        let a = join("Ada", &folder("resend"));
        a.session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&a.game, "done");
        a.session
            .from_game(&json!({"t": "claim", "items": [item(7)]}));
        let claims = || {
            std::iter::from_fn(|| a.network.try_recv().ok())
                .filter(|packet| packet.topic == wire::topic("w", "claims"))
                .filter_map(|packet| hunt().judge(&packet.bytes))
                .collect::<Vec<_>>()
        };
        let start = now_ms();
        let claim = claims().remove(0);
        a.session.resend(start);
        assert_eq!(claims(), []);
        a.session.resend(start + 2 * RESEND_MS);
        assert_eq!(claims(), std::slice::from_ref(&claim));
        a.session.resend(start + 3 * RESEND_MS);
        assert_eq!(claims(), []);
        let body = Body::Verdict {
            world: "w".into(),
            hunt: hunt().treasure,
            player: claim.player,
            key: claim.key,
            found: false,
            place: 1,
            salt: String::new(),
        };
        a.session.from_network(
            &wire::topic("w", "board"),
            &wire::seal(&organiser(), &body),
            true,
        );
        a.session.resend(start + 100 * RESEND_MS);
        assert_eq!(claims(), []);
    }

    #[test]
    fn a_claim_the_network_refused_is_sent_again_soon() {
        let a = join("Ada", &folder("refused"));
        a.session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&a.game, "done");
        a.session
            .from_game(&json!({"t": "claim", "items": [item(7)]}));
        let first = a.network.try_recv().unwrap();
        let now = now_ms();
        a.session.resend(now);
        a.session.refused(&first);
        a.session.resend(now);
        assert!(a.network.try_recv().is_err());
        a.session.resend(now + 2 * REFUSED_MS);
        assert_eq!(a.network.try_recv().unwrap().bytes, first.bytes);
        a.session.resend(now + RESEND_MS / 2);
        assert!(a.network.try_recv().is_err());
    }

    #[test]
    fn a_lost_claim_is_sent_again_without_the_game() {
        let a = join("Ada", &folder("lost"));
        a.session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&a.game, "done");
        a.session
            .from_game(&json!({"t": "claim", "items": [item(7)]}));
        let packet = a.network.recv_timeout(Duration::from_secs(5)).unwrap();
        a.session.detach();
        a.session.sent_as(packet, "0x1");
        a.session.lost("0x1");
        let again = loop {
            let packet = a.network.recv_timeout(Duration::from_secs(15)).unwrap();
            if let Some(claim) = hunt().judge(&packet.bytes) {
                break claim;
            }
        };
        assert!(answer().wins(&again));
    }

    #[test]
    fn an_early_finder_is_kept_when_verdicts_are_full() {
        let a = join("Ada", &folder("full"));
        let topic = wire::topic("w", "board");
        let verdict = |n: u32| {
            let body = Body::Verdict {
                world: "w".into(),
                hunt: hunt().treasure,
                player: format!("player{n}"),
                key: answer().key,
                found: true,
                place: n,
                salt: answer().salt,
            };
            wire::seal(&organiser(), &body)
        };
        for n in 2..2 + 2 * NOTICES as u32 {
            a.session.from_network(&topic, &verdict(n), true);
        }
        a.session.from_network(&topic, &verdict(5000), true);
        a.session.from_network(&topic, &verdict(1), true);
        let (game, heard) = channel();
        a.session.attach(game);
        assert_eq!(wait(&heard, "verdict")["place"], 1);
        assert_eq!(lock(&a.session.inner).verdicts.len(), 2 * NOTICES);
    }

    #[test]
    fn only_the_organiser_with_the_right_answer_can_name_a_winner() {
        let a = join("Ada", &folder("verdict"));
        let body = |salt: String| Body::Verdict {
            world: "w".into(),
            hunt: hunt().treasure,
            player: "ab".into(),
            key: answer().key,
            found: true,
            place: 1,
            salt,
        };
        let topic = wire::topic("w", "board");
        let liar = SigningKey::from_bytes(&[3; 32]);
        for bytes in [
            wire::seal(&liar, &body(answer().salt)),
            wire::seal(&organiser(), &body("00".repeat(32))),
            wire::seal(&organiser(), &body(answer().salt)),
        ] {
            a.session.from_network(&topic, &bytes, true);
        }
        assert_eq!(wait(&a.game, "verdict")["found"], true);
        assert!(a.game.try_recv().is_err());
    }

    #[test]
    fn a_restart_sends_unjudged_claims_again_and_not_judged_ones() {
        let dir = folder("restart-post");
        let a = join("Ada", &dir);
        for n in [6, 7] {
            a.session
                .from_game(&json!({"t": "inspect", "item": item(n)}));
            wait(&a.game, "done");
        }
        a.session
            .from_game(&json!({"t": "claim", "items": [item(6), item(7)]}));
        let claims: Vec<_> = (0..2)
            .map(|_| {
                let packet = a.network.recv_timeout(Duration::from_secs(5)).unwrap();
                hunt().judge(&packet.bytes).unwrap()
            })
            .collect();
        verdict(&a, &claims[0], String::new());
        a.session.close();
        let again = join("Ada", &dir);
        let packet = again.network.recv_timeout(Duration::from_secs(5)).unwrap();
        assert_eq!(hunt().judge(&packet.bytes).unwrap(), claims[1]);
        assert!(again.network.try_recv().is_err());
    }

    #[test]
    fn with_a_wallet_claims_are_never_sent_as_messages_and_a_failed_one_can_be_sent_again() {
        let dir = folder("wallet");
        let first = join("Ada", &dir);
        first
            .session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&first.game, "done");
        let claim = json!({"t": "claim", "items": [item(7)]});
        first.session.from_game(&claim);
        first.session.close();
        drop(first);
        let again = join("Ada", &dir);
        again
            .session
            .pay_with(Box::new(|_, _| Err("The node is not running.".into())))
            .unwrap();
        assert_eq!(lock(&again.session.inner).state(&item(7)), "worked");
        again.session.from_game(&json!({"t": "wallet"}));
        assert_eq!(
            wait(&again.game, "wallet")["error"],
            "The node is not running."
        );
        again.session.from_game(&claim);
        assert_eq!(
            wait(&again.game, "unsent")["why"],
            "The node is not running."
        );
        assert_eq!(lock(&again.session.inner).state(&item(7)), "worked");
        again.session.resend(now_ms() + 100 * RESEND_MS);
        assert!(again.network.try_recv().is_err());
    }

    #[test]
    fn a_referee_answers_a_claim_it_reads_in_the_chain() {
        let (a, b) = (
            join("Ada", &folder("ref-a")),
            join("Bruno", &folder("ref-b")),
        );
        a.session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&a.game, "done");
        let result = lock(&a.session.work).done[&item(7)];
        let claim = hunt().claim(&lock(&a.session.inner).room.key, &result);
        a.session
            .from_game(&json!({"t": "inspect", "item": item(8)}));
        wait(&a.game, "done");
        let second = lock(&a.session.work).done[&item(8)];
        let side = Answer {
            salt: "6c".repeat(32),
            key: wire::public_hex(&hunt::item_key(&second)),
        };
        for one in [&a, &b] {
            one.session.prizes(vec![side.commitment()]);
        }
        let more = hunt().claim(&lock(&a.session.inner).room.key, &second);
        let call = move |method: &str, _: Value| {
            Ok(match method {
                "get_cryptarchia_info" => {
                    json!({"mode": "Online", "slot": 9, "tip": "b", "lib_slot": 9})
                }
                "get_blocks" => json!([{"transactions": [{"mantle_tx": {"ops": [
                    {"opcode": 17, "payload": {"inscription": hex::encode(&claim)}},
                    {"opcode": 17, "payload": {"inscription": hex::encode(&more)}}]}}]}]),
                _ => json!({"header": {"parent_block": "a", "slot": 9}}),
            })
        };
        let wrong = SigningKey::from_bytes(&[8; 32]);
        let never = Box::new(|_: &str, _: Value| Err(String::new()));
        assert!(b
            .session
            .judge_with(answer(), vec![], wrong, never, 0, 6, None)
            .is_err());
        b.session
            .judge_with(
                answer(),
                vec![side],
                organiser(),
                Box::new(call),
                0,
                6,
                None,
            )
            .unwrap();
        let packet = b.network.recv_timeout(Duration::from_secs(20)).unwrap();
        a.session.from_network(&packet.topic, &packet.bytes, true);
        let verdict = wait(&a.game, "verdict");
        assert_eq!(
            (&verdict["found"], &verdict["mine"]),
            (&json!(true), &json!(true))
        );
        let packet = b.network.recv_timeout(Duration::from_secs(20)).unwrap();
        a.session.from_network(&packet.topic, &packet.bytes, true);
        let other = wait(&a.game, "verdict");
        assert_eq!(
            (&other["found"], &other["place"]),
            (&json!(true), &json!(1))
        );
        let mut which = [verdict["prize"].as_u64(), other["prize"].as_u64()];
        which.sort_unstable();
        assert_eq!(which, [Some(0), Some(1)]);
        assert_eq!(b.session.summary()["referee"]["claims"], 2);
    }

    #[test]
    fn a_paid_claim_asks_for_its_answer_only_after_it_is_final() {
        let a = join("Ada", &folder("asks"));
        a.session
            .from_game(&json!({"t": "inspect", "item": item(7)}));
        wait(&a.game, "done");
        a.session
            .pay_with(Box::new(|_, _| Err("The node is not running.".into())))
            .unwrap();
        let result = lock(&a.session.work).done[&item(7)];
        lock(&a.session.inner)
            .posted
            .insert(item(7), Posted::new(&result, 0));
        let start = now_ms();
        a.session.resend(start + 100 * RESEND_MS);
        assert!(a.network.try_recv().is_err());
        lock(&a.session.inner).resend_at = 0;
        a.session.paid(Event::Final { item: item(7) });
        a.session.resend(now_ms() + 2 * ANSWER_MS);
        let packet = a.network.try_recv().unwrap();
        assert!(answer().wins(&hunt().judge(&packet.bytes).unwrap()));
        assert!(a.network.try_recv().is_err());
    }

    #[test]
    fn an_achievement_is_confirmed_by_the_server_and_written_by_the_organiser() {
        let (a, b) = (
            join("Ada", &folder("album-a")),
            join("Bruno", &folder("album-b")),
        );
        let (world, me) = {
            let inner = lock(&a.session.inner);
            (inner.room.world.clone(), inner.room.me().to_owned())
        };
        let seen = std::env::temp_dir().join(format!("glassworks-seen-{}", std::process::id()));
        std::fs::write(
            &seen,
            json!({me: {"ms": 90_000, "metres": 12.0}}).to_string(),
        )
        .unwrap();
        let tally = crate::tally::Tally::open(Some(seen));
        let socket = UdpSocket::bind("127.0.0.1:0").unwrap();
        let hub = format!("127.0.0.1:{}", socket.local_addr().unwrap().port());
        let key = SigningKey::from_bytes(&[9; 32]);
        let server = wire::public_hex(&key);
        std::thread::spawn(move || {
            lan::serve(
                &socket,
                Lan::new(key, &world, 9, false),
                tally,
                crate::desk::Desk::default(),
                now_ms,
            )
        });
        a.session
            .nearby(lan::Config {
                bind: ([127, 0, 0, 1], 0).into(),
                span: 1,
                hello: vec![],
                loopback: false,
            })
            .unwrap();
        a.session.dial(&hub);
        a.session
            .from_game(&json!({"t": "count", "stat": "glass", "n": 1}));
        assert_eq!(wait(&a.game, "feat")["id"], "oops");
        let chain = Arc::new(Mutex::new((1_000u64, Vec::<(u64, Value)>::new())));
        let node = Arc::clone(&chain);
        let call = move |method: &str, args: Value| {
            let mut chain = lock(&node);
            let slot = chain.0;
            Ok(match method {
                "get_cryptarchia_info" => {
                    json!({"mode": "Online", "slot": slot, "tip": "b", "lib_slot": slot})
                }
                "get_blocks" => {
                    let range = args[0].as_u64().unwrap()..=args[1].as_u64().unwrap();
                    let found = chain.1.iter().filter(|one| range.contains(&one.0));
                    Value::Array(
                        found
                            .map(|(slot, op)| {
                                json!({"header": {"slot": slot},
                        "transactions": [{"mantle_tx": {"ops": [op]}}]})
                            })
                            .collect(),
                    )
                }
                "get_channel_state" => return Err("No channel found".to_owned()),
                "wallet_get_known_addresses" => json!(["aa".repeat(32)]),
                "wallet_get_balance" => json!("9000"),
                "wallet_get_notes" => json!({"notes": [{"id": "01".repeat(32), "value": 9000}]}),
                "wallet_fund_tx" => {
                    let ask: Value = serde_json::from_str(args[0].as_str().unwrap()).unwrap();
                    let op = &ask["tx_builder"]["mantle_tx"]["ops"][0];
                    json!({"funded_tx": {"ops": [op, {"opcode": 0, "payload": {"inputs": ["01".repeat(32)],
                        "outputs": [{"value": 7000, "pk": "aa".repeat(32)}]}}]}, "transfer_proof": {}})
                }
                "submit_signed_transaction" => {
                    let tx: Value = serde_json::from_str(args[0].as_str().unwrap()).unwrap();
                    chain.0 += 500;
                    let at = chain.0;
                    chain.1.push((at, tx["mantle_tx"]["ops"][0].clone()));
                    json!("ok")
                }
                _ => json!({"header": {"parent_block": "a", "slot": 0}}),
            })
        };
        b.session
            .judge_with(
                answer(),
                vec![],
                organiser(),
                Box::new(call),
                0,
                6,
                Some((server, 10)),
            )
            .unwrap();
        let end = std::time::Instant::now() + Duration::from_secs(60);
        while a.session.feats()["list"][0]["written"] != true {
            assert!(std::time::Instant::now() < end, "never written");
            deliver(&a, &b);
            deliver(&b, &a);
            std::thread::sleep(Duration::from_millis(100));
        }
        let posted = lock(&chain).1.clone();
        assert_eq!(posted.len(), 1);
        let text = hex::decode(posted[0].1["payload"]["inscription"].as_str().unwrap()).unwrap();
        let (_, server, list) = album::read(&text, "w").unwrap();
        assert!(list[0].holds("w", &server));
        assert_eq!((list[0].name.as_str(), list[0].secs), ("Ada", 90));
        assert!(a.session.feats()["list"][1]["written"] == false);
    }
}
