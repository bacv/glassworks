use crate::hunt::Hunt;
use crate::pay::{number, richest, Call};
use crate::reader::Reader;
use crate::session::now_ms;
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::sync::{Arc, Mutex, PoisonError};
use std::time::Duration;

const DEPTH: usize = 1;
const FRESH: usize = 6;
const EVERY_MS: u64 = 15_000;
const LONGEST_MS: u64 = 240_000;
const IDLE_MS: u64 = 20_000;

struct Seen {
    player: String,
    channel: String,
    slot: u64,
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
    reader: Reader,
    seen: Vec<Seen>,
    known: BTreeSet<(String, String)>,
}

impl Watcher {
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
        Ok(view)
    }
}

impl Watch {
    pub fn start(hunt: Hunt, call: Call, from: u64) -> std::io::Result<Arc<Self>> {
        let watch = Arc::new(Self {
            shown: Mutex::new(Shown {
                asked: now_ms(),
                view: json!({"node": "asking"}),
            }),
        });
        let mut watcher = Watcher {
            hunt,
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
        if let Some(view) = view.as_object_mut() {
            view.remove("by_player");
        }
        view
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hunt::{item_hash, work};
    use crate::wire::{public_hex, PowParams};
    use ed25519_dalek::SigningKey;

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
        let watch = Watch::start(hunt(), Box::new(call), 0).unwrap();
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
        let watch = Watch::start(hunt(), Box::new(call), 0).unwrap();
        assert!(wait(&watch, "me", "missing")["why"]
            .as_str()
            .unwrap()
            .contains("gone"));
        std::thread::sleep(Duration::from_millis(1500));
        assert_eq!(*asked.lock().unwrap(), 1);
    }
}
