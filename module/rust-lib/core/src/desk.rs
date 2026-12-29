use crate::hunt::{Answer, Claim, Hunt};
use crate::relay::Board;
use crate::session::write_private;
use crate::wire::{self, Body};
use ed25519_dalek::SigningKey;
use serde_json::{json, Value};
use std::io::Write;
use std::path::{Path, PathBuf};

const ANSWER: &str = "answer.json";
const PRIZES: &str = "prizes.json";
const SWITCH: &str = "claims";
const LEDGER: &str = "claims.jsonl";
const PER_PLAYER: usize = 256;
const ALL: usize = 20_000;
const LOOK_MS: u64 = 2_000;

#[derive(Default)]
pub struct Desk {
    folder: PathBuf,
    parts: Option<(Hunt, Vec<Answer>)>,
    won: Vec<Option<usize>>,
    board: Board,
    on: bool,
    looked: u64,
}

pub fn switch(folder: &Path, on: bool) -> std::io::Result<()> {
    write_private(&folder.join(SWITCH), if on { b"on\n" } else { b"off\n" })
}

impl Desk {
    pub fn open(folder: &Path, hunt: Hunt) -> Self {
        let answer = std::fs::read(folder.join(ANSWER))
            .ok()
            .and_then(|bytes| serde_json::from_slice::<Answer>(&bytes).ok())
            .filter(|answer| answer.fits(&hunt));
        let prizes = std::fs::read(folder.join(PRIZES))
            .ok()
            .and_then(|bytes| serde_json::from_slice::<Vec<Answer>>(&bytes).ok())
            .unwrap_or_default();
        let mut desk = Self {
            folder: folder.to_owned(),
            parts: answer.map(|answer| (hunt, [vec![answer], prizes].concat())),
            ..Self::default()
        };
        let ledger = std::fs::read_to_string(folder.join(LEDGER)).unwrap_or_default();
        for line in ledger.lines() {
            let Ok(one) = serde_json::from_str::<Value>(line) else {
                continue;
            };
            if let (Some(player), Some(key)) = (one["player"].as_str(), one["key"].as_str()) {
                let claim = Claim {
                    player: player.to_owned(),
                    key: key.to_owned(),
                };
                desk.add(claim);
            }
        }
        desk
    }

    pub fn on(&mut self, now: u64) -> bool {
        if self.looked == 0 || now.saturating_sub(self.looked) >= LOOK_MS {
            self.looked = now;
            let word = std::fs::read_to_string(self.folder.join(SWITCH)).unwrap_or_default();
            self.on = self.parts.is_some() && word.trim() == "on";
        }
        self.on
    }

    fn add(&mut self, claim: Claim) -> bool {
        let Some((_, answers)) = &self.parts else {
            return false;
        };
        let which = answers.iter().position(|answer| answer.wins(&claim));
        let fresh = self.board.add(claim, which.is_some()).is_some();
        if fresh {
            self.won.push(which);
        }
        fresh
    }

    pub fn claim(&mut self, key: &SigningKey, from: &str, bytes: &[u8]) -> Option<(Vec<u8>, bool)> {
        let claim = self.parts.as_ref()?.0.judge(bytes)?;
        if claim.player != from {
            return None;
        }
        let known = |one: &crate::relay::Entry| one.claim == claim;
        let mut fresh = false;
        if !self.board.entries().iter().any(known) {
            let own = |one: &&crate::relay::Entry| one.claim.player == claim.player;
            if self.board.entries().len() >= ALL
                || self.board.entries().iter().filter(own).count() >= PER_PLAYER
            {
                return None;
            }
            if let Err(error) = self.write(&claim) {
                eprintln!("cannot save a claim: {error}");
                return None;
            }
            fresh = self.add(claim.clone());
        }
        let n = self
            .board
            .entries()
            .iter()
            .position(|one| one.claim == claim)?;
        let found = self.board.entries()[n].found;
        Some((self.verdict(key, n)?, fresh && found))
    }

    pub fn first(&self, key: &SigningKey) -> Option<Vec<u8>> {
        let n = self.won.iter().position(|which| *which == Some(0))?;
        self.verdict(key, n)
    }

    fn verdict(&self, key: &SigningKey, n: usize) -> Option<Vec<u8>> {
        let (hunt, answers) = self.parts.as_ref()?;
        let one = &self.board.entries()[n];
        let which = self.won[n];
        let answer = &answers[which.unwrap_or(0)];
        let place = which.map_or(one.place, |_| {
            let before = self.won[..=n].iter().filter(|other| **other == which);
            u32::try_from(before.count()).unwrap_or(u32::MAX)
        });
        let body = Body::Verdict {
            world: hunt.world.clone(),
            hunt: answer.commitment(),
            player: one.claim.player.clone(),
            key: one.claim.key.clone(),
            found: one.found,
            place,
            salt: if one.found {
                answer.salt.clone()
            } else {
                String::new()
            },
        };
        Some(wire::seal(key, &body))
    }

    fn write(&self, claim: &Claim) -> std::io::Result<()> {
        let line = json!({"player": claim.player, "key": claim.key});
        let mut file = std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(self.folder.join(LEDGER))?;
        writeln!(file, "{line}")
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hunt::{item_hash, item_key, work};
    use crate::wire::PowParams;

    const FAST: PowParams = PowParams {
        mem_kib: 64,
        steps: 4,
    };

    fn solve(item: &str) -> [u8; 32] {
        work(item_hash("w", "s", item), &FAST, |_| true).unwrap()
    }

    fn key(n: u8) -> SigningKey {
        SigningKey::from_bytes(&[n; 32])
    }

    #[test]
    fn claims_are_judged_kept_and_switched_without_a_restart() {
        let folder = std::env::temp_dir().join(format!("desk-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&folder);
        std::fs::create_dir_all(&folder).unwrap();
        let answer = Answer {
            salt: "5a".repeat(32),
            key: wire::public_hex(&item_key(&solve("vase"))),
        };
        let hunt = Hunt {
            world: "w".into(),
            seed: "s".into(),
            pow: FAST,
            treasure: answer.commitment(),
            hints: vec![],
        };
        assert!(!Desk::open(&folder, hunt.clone()).on(1));
        std::fs::write(folder.join(ANSWER), json!(answer).to_string()).unwrap();
        let mut desk = Desk::open(&folder, hunt.clone());
        assert!(!desk.on(1));
        switch(&folder, true).unwrap();
        assert!(desk.on(1 + LOOK_MS));
        let id = |n: u8| wire::public_hex(&key(n));
        let read = |bytes: &[u8]| match wire::open(bytes).unwrap() {
            (
                signer,
                Body::Verdict {
                    found, place, salt, ..
                },
            ) => (signer == id(9), found, place, salt.is_empty()),
            _ => panic!("not a verdict"),
        };
        let wrong = hunt.claim(&key(1), &solve("crate"));
        let right = hunt.claim(&key(2), &solve("vase"));
        let (bytes, news) = desk.claim(&key(9), &id(1), &wrong).unwrap();
        assert_eq!((read(&bytes), news), ((true, false, 1, true), false));
        assert!(desk.claim(&key(9), &id(3), &right).is_none());
        let (bytes, news) = desk.claim(&key(9), &id(2), &right).unwrap();
        assert_eq!((read(&bytes), news), ((true, true, 1, false), true));
        assert!(!desk.claim(&key(9), &id(2), &right).unwrap().1);
        let side = Answer {
            salt: "6b".repeat(32),
            key: wire::public_hex(&item_key(&solve("lamp"))),
        };
        std::fs::write(folder.join(PRIZES), json!([side]).to_string()).unwrap();
        let mut both = Desk::open(&folder, hunt.clone());
        let lamp = hunt.claim(&key(5), &solve("lamp"));
        let (extra, news) = both.claim(&key(9), &id(5), &lamp).unwrap();
        assert_eq!((read(&extra), news), ((true, true, 1, false), true));
        let Body::Verdict { hunt: which, .. } = wire::open(&extra).unwrap().1 else {
            panic!("not a verdict");
        };
        assert_eq!(which, side.commitment());
        std::fs::remove_file(folder.join(PRIZES)).unwrap();
        let mut again = Desk::open(&folder, hunt.clone());
        assert_eq!(again.first(&key(9)), Some(bytes));
        let late = hunt.claim(&key(4), &solve("vase"));
        let (bytes, _) = again.claim(&key(9), &id(4), &late).unwrap();
        assert_eq!(read(&bytes).2, 2);
        switch(&folder, false).unwrap();
        assert!(!desk.on(9 * LOOK_MS));
        std::fs::remove_dir_all(&folder).unwrap();
    }
}
