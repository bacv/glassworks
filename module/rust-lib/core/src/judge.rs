use crate::album::Album;
use crate::hunt::{Answer, Hunt};
use crate::pay::Call;
use crate::reader::Reader;
use crate::relay::{Entry, Limits, Relay};
use ed25519_dalek::SigningKey;

pub const DEPTH: usize = 6;

pub struct Judge {
    pub relay: Relay,
    pub album: Option<Album>,
    reader: Reader,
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
            album: None,
            reader: Reader::new(call, from, depth),
        }
    }

    pub fn step(&mut self) -> Result<Vec<Entry>, String> {
        let found = self.reader.step()?;
        if let Some(album) = &mut self.album {
            for one in &found {
                album.found(&one.text, one.slot);
            }
            if self.reader.caught_up() {
                match album.step(&|method, args| self.reader.ask(method, args)) {
                    Ok(Some(fee)) => eprintln!("glassworks_core: achievements posted, fee {fee}"),
                    Ok(None) => {}
                    Err(why) => eprintln!("glassworks_core: achievements wait: {why}"),
                }
            }
        }
        let judged = found
            .iter()
            .filter_map(|one| self.relay.finalized(&one.text).cloned());
        Ok(judged.collect())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hunt::{item_hash, item_key, work};
    use crate::wire::{public_hex, PowParams};
    use serde_json::{json, Value};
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
