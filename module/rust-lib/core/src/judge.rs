use crate::hunt::{Answer, Hunt};
use crate::pay::{decoded, number, ready, Call};
use crate::relay::{Entry, Limits, Relay};
use ed25519_dalek::SigningKey;
use serde_json::{json, Value};
use std::collections::BTreeMap;

pub const DEPTH: usize = 6;
const PAGE_SLOTS: u64 = 1_000;
const PAGES: u32 = 30;
const WALK: usize = 5_000;
const INSCRIBE: u64 = 0x11;

struct Block {
    parent: String,
    slot: u64,
    claims: Vec<Vec<u8>>,
    read: bool,
}

pub struct Judge {
    pub relay: Relay,
    call: Call,
    depth: usize,
    next: u64,
    blocks: BTreeMap<String, Block>,
}

fn inscriptions(block: &Value) -> Vec<Vec<u8>> {
    block["transactions"]
        .as_array()
        .into_iter()
        .flatten()
        .flat_map(|tx| tx["mantle_tx"]["ops"].as_array().into_iter().flatten())
        .filter(|op| op["opcode"] == INSCRIBE)
        .filter_map(|op| hex::decode(op["payload"]["inscription"].as_str()?).ok())
        .collect()
}

impl Judge {
    pub fn new(
        hunt: Hunt,
        answer: Answer,
        organiser: SigningKey,
        call: Call,
        from: u64,
        depth: usize,
    ) -> Self {
        Self {
            relay: Relay::new(hunt, answer, organiser, Limits::default()),
            call,
            depth,
            next: from,
            blocks: BTreeMap::new(),
        }
    }

    fn ask(&self, method: &str, args: Value) -> Result<Value, String> {
        (self.call)(method, args).map(decoded)
    }

    fn count(&mut self, claims: &[Vec<u8>], news: &mut Vec<Entry>) {
        for claim in claims {
            news.extend(self.relay.finalized(claim).cloned());
        }
    }

    pub fn step(&mut self) -> Result<Vec<Entry>, String> {
        let info = ready(&|method, args| self.ask(method, args))?;
        let last_final = number(&info["lib_slot"]).ok_or("the node names no final slot")?;
        let tip = info["tip"].as_str().ok_or("the node names no tip")?;
        let mut news = Vec::new();
        for _ in 0..PAGES {
            if self.next > last_final {
                break;
            }
            let end = last_final.min(self.next + PAGE_SLOTS - 1);
            let blocks = self.ask("get_blocks", json!([self.next, end]))?;
            for block in blocks.as_array().ok_or("the node sent no blocks")? {
                self.count(&inscriptions(block), &mut news);
            }
            self.next = end + 1;
        }
        if self.next <= last_final {
            return Ok(news);
        }
        let mut chain = Vec::new();
        let mut at = tip.to_owned();
        while chain.len() < WALK {
            if !self.blocks.contains_key(&at) {
                let block = self.ask("get_block", json!([at]))?;
                let header = &block["header"];
                let (Some(parent), Some(slot)) =
                    (header["parent_block"].as_str(), number(&header["slot"]))
                else {
                    return Err("the node does not know a block of its own chain".to_owned());
                };
                let one = Block {
                    parent: parent.to_owned(),
                    slot,
                    claims: inscriptions(&block),
                    read: false,
                };
                self.blocks.insert(at.clone(), one);
            }
            let block = &self.blocks[&at];
            if block.slot < self.next {
                break;
            }
            let parent = block.parent.clone();
            chain.push(std::mem::replace(&mut at, parent));
        }
        for id in chain.iter().skip(self.depth).rev() {
            let Some(block) = self.blocks.get_mut(id).filter(|block| !block.read) else {
                continue;
            };
            block.read = true;
            let claims = std::mem::take(&mut block.claims);
            self.count(&claims, &mut news);
        }
        let next = self.next;
        self.blocks.retain(|_, block| block.slot + 1 >= next);
        Ok(news)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hunt::{item_hash, item_key, work};
    use crate::wire::{public_hex, PowParams};
    use std::sync::{Arc, Mutex};

    const FAST: PowParams = PowParams {
        mem_kib: 64,
        steps: 4,
    };

    fn solve(item: &str) -> [u8; 32] {
        work(item_hash("w", "s", item), &FAST, |_| true).unwrap()
    }

    fn answer() -> Answer {
        Answer {
            salt: "5a".repeat(32),
            key: public_hex(&item_key(&solve("vase"))),
        }
    }

    fn hunt() -> Hunt {
        Hunt {
            world: "w".into(),
            seed: "s".into(),
            pow: FAST,
            treasure: answer().commitment(),
            hints: vec![],
        }
    }

    #[derive(Default)]
    struct Chain {
        blocks: Vec<(String, String, u64, Vec<Vec<u8>>)>,
        tip: String,
        lib: u64,
    }

    impl Chain {
        fn add(&mut self, id: &str, parent: &str, slot: u64, claims: Vec<Vec<u8>>) {
            self.blocks
                .push((id.to_owned(), parent.to_owned(), slot, claims));
            self.tip = id.to_owned();
        }

        fn block(one: &(String, String, u64, Vec<Vec<u8>>)) -> Value {
            let ops: Vec<Value> = one
                .3
                .iter()
                .map(|claim| json!({"opcode": 17, "payload": {"inscription": hex::encode(claim)}}))
                .collect();
            json!({"header": {"parent_block": one.1, "slot": one.2},
                "transactions": [{"mantle_tx": {"ops": ops}}]})
        }

        fn answer(&self, method: &str, args: &Value) -> Result<Value, String> {
            let slot = self.blocks.iter().find(|one| one.0 == self.tip).unwrap().2;
            Ok(match method {
                "get_cryptarchia_info" => {
                    json!({"mode": "Online", "slot": slot, "tip": self.tip, "lib_slot": self.lib})
                }
                "get_block" => {
                    let id = args[0].as_str().unwrap();
                    Self::block(self.blocks.iter().find(|one| one.0 == id).ok_or("none")?)
                }
                "get_blocks" => {
                    let range = args[0].as_u64().unwrap()..=args[1].as_u64().unwrap();
                    let found = self.blocks.iter().filter(|one| range.contains(&one.2));
                    Value::Array(found.map(Self::block).collect())
                }
                _ => return Err("no such method".to_owned()),
            })
        }
    }

    fn judge(chain: &Arc<Mutex<Chain>>, from: u64) -> Judge {
        let chain = Arc::clone(chain);
        Judge::new(
            hunt(),
            answer(),
            SigningKey::from_bytes(&[9; 32]),
            Box::new(move |method, args| chain.lock().unwrap().answer(method, &args)),
            from,
            2,
        )
    }

    fn claim(player: u8, item: u32) -> Vec<u8> {
        let key = SigningKey::from_bytes(&[player; 32]);
        hunt().claim(&key, &solve(if item == 7 { "vase" } else { "crate" }))
    }

    #[test]
    fn a_claim_counts_once_it_is_deep_enough_and_only_once() {
        let chain = Arc::new(Mutex::new(Chain::default()));
        chain.lock().unwrap().add("0", "", 0, vec![]);
        chain.lock().unwrap().add("a", "0", 10, vec![]);
        chain.lock().unwrap().add("b", "a", 20, vec![claim(1, 7)]);
        let mut judge = judge(&chain, 5);
        assert!(judge.step().unwrap().is_empty());
        chain.lock().unwrap().add("c", "b", 30, vec![claim(2, 7)]);
        assert!(judge.step().unwrap().is_empty());
        chain.lock().unwrap().add("d", "c", 40, vec![]);
        let news = judge.step().unwrap();
        assert_eq!((news.len(), news[0].found, news[0].place), (1, true, 1));
        assert!(judge.step().unwrap().is_empty());
        chain.lock().unwrap().add("e", "d", 50, vec![claim(1, 7)]);
        chain.lock().unwrap().lib = 50;
        let news = judge.step().unwrap();
        assert_eq!((news.len(), news[0].place), (1, 2));
        assert!(judge.step().unwrap().is_empty());
    }

    #[test]
    fn a_claim_on_a_fork_that_loses_does_not_count() {
        let chain = Arc::new(Mutex::new(Chain::default()));
        chain.lock().unwrap().add("0", "", 0, vec![]);
        chain.lock().unwrap().add("a", "0", 10, vec![]);
        chain.lock().unwrap().add("x", "a", 20, vec![claim(1, 7)]);
        let mut judge = judge(&chain, 10);
        judge.step().unwrap();
        for (id, parent, slot) in [
            ("b", "a", 21),
            ("c", "b", 30),
            ("d", "c", 40),
            ("e", "d", 50),
        ] {
            chain.lock().unwrap().add(id, parent, slot, vec![]);
            assert!(judge.step().unwrap().is_empty());
        }
    }

    #[test]
    fn a_restart_reads_the_same_places_from_the_chain() {
        let chain = Arc::new(Mutex::new(Chain::default()));
        chain.lock().unwrap().add("0", "", 0, vec![]);
        chain.lock().unwrap().add("a", "0", 10, vec![claim(3, 6)]);
        chain.lock().unwrap().add("b", "a", 20, vec![claim(1, 7)]);
        chain.lock().unwrap().add("c", "b", 30, vec![claim(2, 7)]);
        chain.lock().unwrap().add("d", "c", 40, vec![]);
        chain.lock().unwrap().add("e", "d", 50, vec![]);
        let places = |judge: &mut Judge| -> Vec<(bool, u32)> {
            let news = judge.step().unwrap();
            news.iter().map(|one| (one.found, one.place)).collect()
        };
        let first = places(&mut judge(&chain, 0));
        chain.lock().unwrap().lib = 20;
        let second = places(&mut judge(&chain, 0));
        assert_eq!(first, second);
        assert_eq!(first, [(false, 1), (true, 1), (true, 2)]);
    }
}
