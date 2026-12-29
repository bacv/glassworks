use crate::feats;
use crate::hunt::Hunt;
use crate::pay::{number, richest, Call};
use crate::reader::{Found, Reader};
use crate::session::now_ms;
use crate::wire::{self, Body};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::sync::{Arc, Mutex, PoisonError};
use std::time::Duration;

const DEPTH: usize = 1;
const FRESH: usize = 6;
const LISTED: usize = 20;
const PEOPLE: usize = 40;
const KEPT: usize = 2_000;
const EVERY_MS: u64 = 15_000;
const LONGEST_MS: u64 = 240_000;
const IDLE_MS: u64 = 20_000;

struct Seen {
    player: String,
    channel: String,
    slot: u64,
}

struct Entry {
    kind: &'static str,
    by: String,
    channel: String,
    slot: u64,
    detail: Value,
    text: String,
}

#[derive(Default)]
struct Person {
    name: String,
    feats: BTreeMap<String, Value>,
}

struct Shown {
    asked: u64,
    view: Value,
}

pub struct Watch {
    shown: Mutex<Shown>,
}

struct Watcher {
    hunt: Hunt,
    organiser: String,
    prizes: Vec<String>,
    home: Option<String>,
    log: Vec<Entry>,
    people: BTreeMap<String, Person>,
    reader: Reader,
    seen: Vec<Seen>,
    known: BTreeSet<(String, String)>,
}

impl Watcher {
    fn entry(&self, one: &Found) -> Option<Entry> {
        let (by, body) = wire::open(&one.text)?;
        let (kind, detail) = match body {
            Body::Claim { key, .. } => {
                self.hunt.judge(&one.text)?;
                ("claim", json!({"key": key}))
            }
            Body::Hunt { world, .. } if by == self.organiser => ("hunt", json!({"world": world})),
            Body::Verdict {
                world,
                hunt,
                player,
                found,
                place,
                ..
            } if by == self.organiser && world == self.hunt.world => {
                let n = if hunt == self.hunt.treasure {
                    self.prizes.len()
                } else {
                    self.prizes.iter().position(|one| *one == hunt)?
                };
                (
                    "verdict",
                    json!({"player": player, "found": found, "place": place, "treasure": n + 1}),
                )
            }
            Body::Album {
                world,
                server,
                list,
            } if by == self.organiser && world == self.hunt.world => {
                let good: Vec<Value> = list
                    .iter()
                    .filter(|line| line.holds(&world, &server))
                    .map(|line| {
                        let feat = feats::find(&line.feat);
                        json!({"player": line.player, "who": line.name, "id": line.feat,
                            "name": feat.map(|one| &one.name), "text": feat.map(|one| &one.text),
                            "at": line.at, "secs": line.secs, "metres": line.metres})
                    })
                    .collect();
                ("album", json!({"server": server, "list": good}))
            }
            _ => return None,
        };
        Some(Entry {
            kind,
            by,
            channel: one.channel.clone(),
            slot: one.slot,
            detail,
            text: String::from_utf8_lossy(&one.text).into_owned(),
        })
    }

    fn meet(&mut self, entry: &Entry) {
        for one in entry.detail["list"].as_array().into_iter().flatten() {
            let id = one["player"].as_str().unwrap_or_default();
            let person = self.people.entry(id.to_owned()).or_default();
            one["who"]
                .as_str()
                .unwrap_or_default()
                .clone_into(&mut person.name);
            let mut feat = one.clone();
            feat["slot"] = json!(entry.slot);
            let feat_id = one["id"].as_str().unwrap_or_default().to_owned();
            person.feats.entry(feat_id).or_insert(feat);
        }
    }

    fn people(&self, claims: &BTreeMap<&String, usize>) -> Value {
        let known: BTreeSet<&String> = self.people.keys().chain(claims.keys().copied()).collect();
        let mut all: Vec<(usize, usize, &String)> = known
            .into_iter()
            .map(|id| {
                let feats = self.people.get(id).map_or(0, |one| one.feats.len());
                (feats, claims.get(id).copied().unwrap_or(0), id)
            })
            .collect();
        all.sort_by(|a, b| b.cmp(a));
        all.iter()
            .take(PEOPLE)
            .map(|(_, claims, id)| {
                let one = self.people.get(*id);
                json!({"id": id, "name": one.map_or("", |one| &one.name), "claims": claims,
                    "feats": one.map(|one| one.feats.values().collect::<Vec<_>>()).unwrap_or_default()})
            })
            .collect()
    }

    fn channel(&self) -> Value {
        let Some(home) = &self.home else {
            return Value::Null;
        };
        let mut out = json!({"id": home, "entries": self.log.iter().filter(|one| &one.channel == home).count()});
        if let Ok(state) = self.reader.ask("get_channel_state", json!([home])) {
            out["keys"] = json!(state["accredited_keys"].as_array().map(Vec::len));
            out["tip_slot"] = json!(number(&state["tip_slot"]));
        }
        out
    }

    fn look(&mut self) -> Result<Value, String> {
        let info = self.reader.ask("get_cryptarchia_info", json!([]))?;
        let slot = number(&info["slot"]);
        let mut view = json!({"node": "online", "height": number(&info["height"]), "slot": slot,
            "final_slot": number(&info["lib_slot"])});
        if let Ok((wallet, balance)) = richest(|method, args| self.reader.ask(method, args)) {
            view["wallet"] = json!(wallet);
            view["balance"] = json!(balance);
        }
        match self.reader.step() {
            Ok(news) => {
                for one in news {
                    let twin = |old: &Entry| {
                        old.slot == one.slot
                            && old.channel == one.channel
                            && old.text.as_bytes() == one.text
                    };
                    if self.log.iter().rev().any(twin) {
                        continue;
                    }
                    if let Some(entry) = self.entry(&one) {
                        if entry.by == self.organiser && self.home.is_none() {
                            self.home = Some(entry.channel.clone());
                        }
                        if entry.kind == "album" {
                            self.meet(&entry);
                        }
                        self.log.push(entry);
                        if self.log.len() > KEPT {
                            self.log.remove(0);
                        }
                    }
                    let Some(claim) = self.hunt.judge(&one.text) else {
                        continue;
                    };
                    if self.known.insert((claim.player.clone(), claim.key)) {
                        self.seen.push(Seen {
                            player: claim.player,
                            channel: one.channel,
                            slot: one.slot,
                        });
                    }
                }
                view["read"] = json!(self.reader.caught_up());
            }
            Err(why) if why.contains("syncing") => view["node"] = json!("syncing"),
            Err(why) => return Err(why),
        }
        let players: BTreeSet<&String> = self.seen.iter().map(|one| &one.player).collect();
        let mut each: BTreeMap<&String, usize> = BTreeMap::new();
        for one in &self.seen {
            *each.entry(&one.player).or_default() += 1;
        }
        view["claims"] = json!(self.seen.len());
        view["players"] = json!(players.len());
        view["fresh"] = self
            .seen
            .iter()
            .rev()
            .take(FRESH)
            .map(|one| {
                json!({"player": one.player, "channel": one.channel,
                    "ago": slot.map(|now| now.saturating_sub(one.slot))})
            })
            .collect();
        view["by_player"] = json!(each);
        view["people"] = self.people(&each);
        view["organiser"] = json!(self.organiser);
        view["channel"] = self.channel();
        view["log"] = self
            .log
            .iter()
            .rev()
            .take(LISTED)
            .map(|one| {
                json!({"kind": one.kind, "by": one.by, "channel": one.channel, "slot": one.slot,
                    "detail": one.detail, "text": one.text,
                    "final": number(&info["lib_slot"]).is_some_and(|last| one.slot <= last),
                    "ago": slot.map(|now| now.saturating_sub(one.slot))})
            })
            .collect();
        Ok(view)
    }
}

impl Watch {
    pub fn start(
        hunt: Hunt,
        organiser: String,
        prizes: Vec<String>,
        call: Call,
        from: u64,
    ) -> std::io::Result<Arc<Self>> {
        let watch = Arc::new(Self {
            shown: Mutex::new(Shown {
                asked: now_ms(),
                view: json!({"node": "asking"}),
            }),
        });
        let mut watcher = Watcher {
            hunt,
            organiser,
            prizes,
            home: None,
            log: Vec::new(),
            people: BTreeMap::new(),
            reader: Reader::new(call, from, DEPTH),
            seen: Vec::new(),
            known: BTreeSet::new(),
        };
        let held = Arc::downgrade(&watch);
        std::thread::Builder::new()
            .name("chain-watch".into())
            .spawn(move || {
                let mut pause = EVERY_MS;
                let mut next = 0;
                loop {
                    let Some(watch) = held.upgrade() else {
                        return;
                    };
                    let now = now_ms();
                    let wanted = now.saturating_sub(watch.shown().asked) < IDLE_MS;
                    if wanted && now >= next {
                        let view = match watcher.look() {
                            Ok(view) => {
                                pause = if view["read"] == false {
                                    1_000
                                } else {
                                    EVERY_MS
                                };
                                view
                            }
                            Err(why) => {
                                pause = (pause.max(EVERY_MS) * 2).min(LONGEST_MS);
                                json!({"node": "missing", "why": why})
                            }
                        };
                        watch.shown().view = view;
                        next = now_ms() + pause;
                    }
                    drop(watch);
                    std::thread::sleep(Duration::from_millis(500));
                }
            })?;
        Ok(watch)
    }

    fn shown(&self) -> std::sync::MutexGuard<'_, Shown> {
        self.shown.lock().unwrap_or_else(PoisonError::into_inner)
    }

    pub fn view(&self, me: Option<&str>) -> Value {
        let mut shown = self.shown();
        shown.asked = now_ms();
        let mut view = shown.view.clone();
        drop(shown);
        view["mine"] = me.map_or(json!(0), |me| match &view["by_player"][me] {
            Value::Null => json!(0),
            n => n.clone(),
        });
        for one in view["fresh"].as_array_mut().into_iter().flatten() {
            one["mine"] = json!(me.is_some() && one["player"].as_str() == me);
        }
        for one in view["people"].as_array_mut().into_iter().flatten() {
            one["mine"] = json!(me.is_some() && one["id"].as_str() == me);
        }
        for one in view["log"].as_array_mut().into_iter().flatten() {
            let player = if one["kind"] == "verdict" {
                &one["detail"]["player"]
            } else {
                &one["by"]
            };
            one["mine"] = json!(me.is_some() && player.as_str() == me);
        }
        if let Some(view) = view.as_object_mut() {
            view.remove("by_player");
        }
        view
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::album;
    use crate::hunt::{item_hash, work};
    use crate::wire::{public_hex, PowParams};
    use ed25519_dalek::SigningKey;

    const ORGANISER: &str = "nobody";

    #[test]
    fn the_explorer_lists_only_true_entries_and_finds_the_channel_of_the_organiser() {
        let (player, organiser) = (
            SigningKey::from_bytes(&[1; 32]),
            SigningKey::from_bytes(&[2; 32]),
        );
        let done = work(item_hash("w", "s", "vase"), &hunt().pow, |_| true).unwrap();
        let server = SigningKey::from_bytes(&[3; 32]);
        let seen = album::witness("w", &public_hex(&player), "oops", 5, 90, 12);
        let seen = (90, 12, wire::sign(&server, &seen));
        let line = album::Line::new(&player, "w", "Ada", "oops", 5, seen);
        let mut bad = line.clone();
        bad.feat = "marathon".into();
        let verdict = |key: &SigningKey| {
            wire::seal(
                key,
                &Body::Verdict {
                    world: "w".into(),
                    hunt: hunt().treasure,
                    player: public_hex(&player),
                    key: "k".into(),
                    found: false,
                    place: 1,
                    salt: String::new(),
                },
            )
        };
        let op = |channel: &str, text: Vec<u8>| json!({"opcode": 17, "payload": {"channel_id": channel, "inscription": hex::encode(text)}});
        let ops = json!([
            op("fake", hunt().seal(&player)),
            op("fake", verdict(&player)),
            op("home", hunt().seal(&organiser)),
            op("c1", hunt().claim(&player, &done)),
            op("home", verdict(&organiser)),
            op("home", verdict(&organiser)),
            op(
                "home",
                album::page(&organiser, "w", &public_hex(&server), &[line.clone(), bad])
            )
        ]);
        let call = move |method: &str, _: Value| {
            Ok(match method {
                "get_cryptarchia_info" => {
                    json!({"mode": "Online", "slot": 109, "height": 4, "tip": "b", "lib_slot": 9})
                }
                "get_channel_state" => json!({"accredited_keys": ["a"], "tip_slot": 9}),
                "get_blocks" => {
                    json!([{"header": {"slot": 9}, "transactions": [{"mantle_tx": {"ops": ops}}]}])
                }
                _ => json!({"header": {"parent_block": "a", "slot": 9}}),
            })
        };
        let watch = Watch::start(hunt(), public_hex(&organiser), vec![], Box::new(call), 0).unwrap();
        let view = wait(&watch, &public_hex(&player), "online");
        let kinds: Vec<_> = view["log"]
            .as_array()
            .unwrap()
            .iter()
            .map(|one| (one["kind"].as_str().unwrap(), one["mine"] == true))
            .collect();
        assert_eq!(
            kinds,
            [
                ("album", false),
                ("verdict", true),
                ("claim", true),
                ("hunt", false)
            ]
        );
        assert_eq!(
            view["channel"],
            json!({"id": "home", "entries": 3, "keys": 1, "tip_slot": 9})
        );
        assert_eq!(view["log"][0]["final"], true);
        let people = view["people"].as_array().unwrap();
        assert_eq!(people.len(), 1);
        assert_eq!(
            (&people[0]["name"], &people[0]["claims"], &people[0]["mine"]),
            (&json!("Ada"), &json!(1), &json!(true))
        );
        assert_eq!(people[0]["feats"].as_array().unwrap().len(), 1);
        assert_eq!(people[0]["feats"][0]["name"], "Oops");
    }

    fn hunt() -> Hunt {
        Hunt {
            world: "w".into(),
            seed: "s".into(),
            pow: PowParams {
                mem_kib: 64,
                steps: 4,
            },
            treasure: "00".repeat(32),
            hints: vec![],
        }
    }

    fn wait(watch: &Watch, me: &str, node: &str) -> Value {
        for _ in 0..200 {
            let view = watch.view(Some(me));
            if view["node"] == node {
                return view;
            }
            std::thread::sleep(Duration::from_millis(50));
        }
        panic!("never {node}: {}", watch.view(Some(me)));
    }

    #[test]
    fn a_player_without_any_secret_sees_the_claims_of_the_hunt() {
        let key = SigningKey::from_bytes(&[1; 32]);
        let done = work(item_hash("w", "s", "vase"), &hunt().pow, |_| true).unwrap();
        let claim = hunt().claim(&key, &done);
        let ops = json!([{"opcode": 17, "payload": {"channel_id": "c1", "inscription": hex::encode(&claim)}},
            {"opcode": 17, "payload": {"channel_id": "c2", "inscription": hex::encode("something else")}}]);
        let call = move |method: &str, _: Value| {
            Ok(match method {
                "get_cryptarchia_info" => {
                    json!({"mode": "Online", "slot": 109, "height": 4, "tip": "b", "lib_slot": 9})
                }
                "wallet_get_known_addresses" => json!(["w1"]),
                "wallet_get_balance" => json!("500"),
                "get_blocks" => {
                    json!([{"header": {"slot": 9}, "transactions": [{"mantle_tx": {"ops": ops}}]}])
                }
                _ => json!({"header": {"parent_block": "a", "slot": 9}}),
            })
        };
        let watch = Watch::start(hunt(), ORGANISER.into(), vec![], Box::new(call), 0).unwrap();
        let me = public_hex(&key);
        let view = wait(&watch, &me, "online");
        assert_eq!(
            (&view["claims"], &view["players"], &view["mine"]),
            (&json!(1), &json!(1), &json!(1))
        );
        assert_eq!(
            (&view["balance"], &view["height"]),
            (&json!(500), &json!(4))
        );
        assert_eq!(
            (&view["fresh"][0]["ago"], &view["fresh"][0]["mine"]),
            (&json!(100), &json!(true))
        );
        assert_eq!(view["fresh"][0]["channel"], "c1");
        assert!(view.get("by_player").is_none());
    }

    #[test]
    fn a_missing_node_is_said_and_not_asked_all_the_time() {
        let asked = Arc::new(Mutex::new(0));
        let count = Arc::clone(&asked);
        let call = move |_: &str, _: Value| {
            *count.lock().unwrap() += 1;
            Err("the blockchain module does not answer: gone".to_owned())
        };
        let watch = Watch::start(hunt(), ORGANISER.into(), vec![], Box::new(call), 0).unwrap();
        assert!(wait(&watch, "me", "missing")["why"]
            .as_str()
            .unwrap()
            .contains("gone"));
        std::thread::sleep(Duration::from_millis(1500));
        assert_eq!(*asked.lock().unwrap(), 1);
    }
}
