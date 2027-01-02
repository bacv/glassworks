use crate::feats;
use crate::pay::{cost, notes_of, number, richest, Refused};
use crate::post::Post;
use crate::wire::{self, Body};
use ed25519_dalek::SigningKey;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::{BTreeSet, VecDeque};

pub const PAGE: usize = 6;
pub const PAGE_FEE: u64 = 150_000;
pub const NAME_MAX: usize = 24;
pub const LEAST_SECS: u64 = 60;
const WAITING: usize = 2_000;
const SETTLED_SLOTS: u64 = 240;
const LOST_SLOTS: u64 = 1_800;
const DAY_SLOTS: u64 = 86_400;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Line {
    pub player: String,
    pub name: String,
    pub feat: String,
    pub at: u64,
    pub sig: String,
    pub secs: u64,
    pub metres: u64,
    pub seen: String,
}

fn claim(world: &str, player: &str, feat: &str, at: u64, name: &str) -> Body {
    Body::Feat {
        world: world.to_owned(),
        player: player.to_owned(),
        name: name.to_owned(),
        feat: feat.to_owned(),
        at,
    }
}

pub fn witness(world: &str, player: &str, feat: &str, at: u64, secs: u64, metres: u64) -> Body {
    Body::Seen {
        world: world.to_owned(),
        player: player.to_owned(),
        feat: feat.to_owned(),
        at,
        secs,
        metres,
    }
}

impl Line {
    pub fn new(
        key: &SigningKey,
        world: &str,
        name: &str,
        feat: &str,
        at: u64,
        seen: (u64, u64, String),
    ) -> Self {
        let player = wire::public_hex(key);
        let name: String = name.chars().take(NAME_MAX).collect();
        let sig = wire::sign(key, &claim(world, &player, feat, at, &name));
        let (secs, metres, seen) = seen;
        Self {
            player,
            name,
            feat: feat.to_owned(),
            at,
            sig,
            secs,
            metres,
            seen,
        }
    }

    pub fn holds(&self, world: &str, server: &str) -> bool {
        let own = claim(world, &self.player, &self.feat, self.at, &self.name);
        let seen = witness(
            world,
            &self.player,
            &self.feat,
            self.at,
            self.secs,
            self.metres,
        );
        self.name.chars().count() <= NAME_MAX
            && feats::find(&self.feat).is_some()
            && wire::signs(&self.player, &own, &self.sig)
            && wire::signs(server, &seen, &self.seen)
    }

    fn id(&self) -> (String, String) {
        (self.player.clone(), self.feat.clone())
    }
}

pub fn read(bytes: &[u8], world: &str) -> Option<(String, String, Vec<Line>)> {
    let (signer, body) = wire::open(bytes)?;
    let Body::Album {
        world: of,
        server,
        list,
    } = body
    else {
        return None;
    };
    (of == world && list.len() <= PAGE).then_some((signer, server, list))
}

pub fn page(key: &SigningKey, world: &str, server: &str, list: &[Line]) -> Vec<u8> {
    wire::seal(
        key,
        &Body::Album {
            world: world.to_owned(),
            server: server.to_owned(),
            list: list.to_vec(),
        },
    )
}

struct Sent {
    lines: Vec<Line>,
    tx: String,
    slot: u64,
}

pub struct Album {
    world: String,
    organiser: SigningKey,
    server: String,
    per_day: usize,
    written: BTreeSet<(String, String)>,
    pages: Vec<(u64, Vec<u8>)>,
    waiting: VecDeque<Line>,
    sent: Option<Sent>,
    paid: VecDeque<u64>,
    fresh: Vec<Vec<u8>>,
}

type Ask<'a> = &'a dyn Fn(&str, Value) -> Result<Value, String>;

impl Album {
    pub fn new(world: &str, organiser: SigningKey, server: &str, per_day: usize) -> Self {
        Self {
            world: world.to_owned(),
            organiser,
            server: server.to_owned(),
            per_day,
            written: BTreeSet::new(),
            pages: Vec::new(),
            waiting: VecDeque::new(),
            sent: None,
            paid: VecDeque::new(),
            fresh: Vec::new(),
        }
    }

    fn seed(&self) -> [u8; 32] {
        wire::tagged(b"glassworks/album/v1", &[&self.organiser.to_bytes()])
    }

    pub fn channel(&self) -> String {
        Post::new(b"", self.seed(), "").channel().to_owned()
    }

    pub fn count(&self) -> (usize, usize) {
        (self.written.len(), self.waiting.len())
    }

    pub fn hear(&mut self, bytes: &[u8]) -> Vec<Vec<u8>> {
        let Some((signer, server, list)) = read(bytes, &self.world) else {
            return Vec::new();
        };
        if server != self.server {
            return Vec::new();
        }
        let mut again = BTreeSet::new();
        for line in list {
            let id = line.id();
            if signer != line.player {
                continue;
            }
            if self.written.contains(&id) {
                again.extend(self.pages.iter().position(|(_, page)| {
                    read(page, &self.world)
                        .is_some_and(|(_, _, list)| list.iter().any(|one| one.id() == id))
                }));
                continue;
            }
            let busy = self.sent.as_ref().map_or(&[][..], |sent| &sent.lines);
            let known = self.waiting.iter().chain(busy).any(|one| one.id() == id);
            if !known
                && self.waiting.len() < WAITING
                && line.secs >= LEAST_SECS
                && line.holds(&self.world, &self.server)
            {
                self.waiting.push_back(line);
            }
        }
        again.iter().map(|n| self.pages[*n].1.clone()).collect()
    }

    pub fn found(&mut self, bytes: &[u8], slot: u64) -> bool {
        let Some((signer, server, list)) = read(bytes, &self.world) else {
            return false;
        };
        if signer != wire::public_hex(&self.organiser) {
            return false;
        }
        for line in list.iter().filter(|line| line.holds(&self.world, &server)) {
            self.written.insert(line.id());
        }
        let written = &self.written;
        self.waiting.retain(|one| !written.contains(&one.id()));
        let landed = |sent: &Sent| sent.lines.iter().all(|one| written.contains(&one.id()));
        let ours = self.sent.as_ref().is_some_and(landed);
        if ours {
            self.sent = None;
            self.fresh.push(bytes.to_vec());
        }
        if !self.pages.iter().any(|(_, page)| page == bytes) {
            self.pages.push((slot, bytes.to_vec()));
            if !ours {
                self.paid.push_back(slot);
            }
        }
        true
    }

    pub fn news(&mut self) -> Vec<Vec<u8>> {
        std::mem::take(&mut self.fresh)
    }

    pub fn step(&mut self, ask: Ask) -> Result<Option<u64>, String> {
        let info = ask("get_cryptarchia_info", json!([]))?;
        let now = number(&info["slot"]).ok_or("the node names no slot")?;
        if let Some(sent) = &self.sent {
            if now.saturating_sub(sent.slot) < LOST_SLOTS {
                let _ = ask("submit_signed_transaction", json!([sent.tx]));
                return Ok(None);
            }
            let sent = self.sent.take().expect("just seen");
            for line in sent.lines.into_iter().rev() {
                self.waiting.push_front(line);
            }
        }
        self.paid
            .retain(|slot| now.saturating_sub(*slot) < DAY_SLOTS);
        if self.waiting.is_empty() || self.paid.len() >= self.per_day {
            return Ok(None);
        }
        let parent = match ask("get_channel_state", json!([self.channel()])) {
            Ok(state) => {
                let tip = state["tip_message"]
                    .as_str()
                    .ok_or("the channel has no tip")?;
                let slot = number(&state["tip_slot"]).ok_or("the channel names no slot")?;
                if now.saturating_sub(slot) < SETTLED_SLOTS {
                    return Ok(None);
                }
                tip.to_ascii_lowercase()
            }
            Err(why) if why.starts_with("No channel found") => "00".repeat(32),
            Err(why) => return Err(why),
        };
        let (wallet, _) = richest(|method, args| ask(method, args))?;
        let lines: Vec<Line> = self.waiting.iter().take(PAGE).cloned().collect();
        let text = page(&self.organiser, &self.world, &self.server, &lines);
        let post = Post::after(&text, self.seed(), &wallet, &parent);
        let notes = notes_of(ask, &wallet)?;
        let funded = ask(
            "wallet_fund_tx",
            json!([post.fund_request(PAGE_FEE).to_string()]),
        )?;
        let tx = post.sign(&funded)?;
        let (fee, _) = cost(&tx, &notes, PAGE_FEE).map_err(Refused::why)?;
        self.waiting.drain(..lines.len());
        self.paid.push_back(now);
        let tx = tx.to_string();
        let taken = ask("submit_signed_transaction", json!([tx]));
        self.sent = Some(Sent {
            lines,
            tx,
            slot: now,
        });
        taken.map(|_| Some(fee))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::RefCell;

    fn key(n: u8) -> SigningKey {
        SigningKey::from_bytes(&[n; 32])
    }

    fn line(player: u8, feat: &str, secs: u64) -> Line {
        let id = wire::public_hex(&key(player));
        let seen = wire::sign(&key(50), &witness("w", &id, feat, 5, secs, 80));
        Line::new(&key(player), "w", "Gusto", feat, 5, (secs, 80, seen))
    }

    fn album() -> Album {
        Album::new("w", key(9), &wire::public_hex(&key(50)), 2)
    }

    fn ask(player: u8, list: &[Line]) -> Vec<u8> {
        page(&key(player), "w", &wire::public_hex(&key(50)), list)
    }

    #[test]
    fn a_changed_line_no_longer_holds() {
        let server = wire::public_hex(&key(50));
        let good = line(1, "oops", 90);
        assert!(good.holds("w", &server));
        assert!(!good.holds("other", &server));
        assert!(!good.holds("w", &wire::public_hex(&key(51))));
        for change in [
            |one: &mut Line| one.secs = 9_000,
            |one: &mut Line| one.feat = "clumsy".into(),
            |one: &mut Line| one.name = "Anna".into(),
            |one: &mut Line| one.player = wire::public_hex(&key(2)),
        ] {
            let mut bad = good.clone();
            change(&mut bad);
            assert!(!bad.holds("w", &server), "{bad:?}");
        }
    }

    #[test]
    fn only_own_confirmed_achievements_wait_and_only_once() {
        let mut album = album();
        album.hear(&ask(1, &[line(1, "oops", 90)]));
        album.hear(&ask(1, &[line(1, "oops", 95)]));
        album.hear(&ask(2, &[line(1, "oops", 90)]));
        album.hear(&ask(3, &[line(3, "oops", 10)]));
        album.hear(&ask(3, &[line(3, "nonsense", 90)]));
        assert_eq!(album.count(), (0, 1));
    }

    #[test]
    fn a_full_page_fits_into_one_message() {
        let mut one = line(1, "oops", u64::from(u32::MAX));
        one.name = "\u{1F600}".repeat(NAME_MAX);
        one.at = u64::MAX;
        one.metres = u64::from(u32::MAX);
        one.feat = "x".repeat(24);
        let bytes = ask(1, &vec![one; PAGE]);
        assert!(bytes.len() <= wire::MAX_WIRE, "{}", bytes.len());
        assert!(read(&bytes, "w").is_some());
    }

    #[test]
    fn a_page_is_posted_once_and_the_next_follows_the_tip() {
        let slot = RefCell::new(1_000u64);
        let tip = RefCell::new(None::<(String, u64)>);
        let sent = RefCell::new(Vec::<Value>::new());
        let node = |method: &str, args: Value| -> Result<Value, String> {
            Ok(match method {
                "get_cryptarchia_info" => json!({"slot": *slot.borrow()}),
                "get_channel_state" => match &*tip.borrow() {
                    Some((id, at)) => json!({"tip_message": id, "tip_slot": at}),
                    None => return Err("No channel found".into()),
                },
                "wallet_get_known_addresses" => json!(["aa"]),
                "wallet_get_balance" => json!("9000"),
                "wallet_get_notes" => json!({"notes": [{"id": "01".repeat(32), "value": 9000}]}),
                "wallet_fund_tx" => {
                    let request: Value = serde_json::from_str(args[0].as_str().unwrap()).unwrap();
                    let op = &request["tx_builder"]["mantle_tx"]["ops"][0];
                    json!({"funded_tx": {"ops": [op, {"opcode": 0, "payload": {
                        "inputs": ["01".repeat(32)], "outputs": [{"value": 7000, "pk": "aa".repeat(32)}]}}]},
                        "transfer_proof": {}})
                }
                _ => {
                    sent.borrow_mut()
                        .push(serde_json::from_str(args[0].as_str().unwrap()).unwrap());
                    json!("ok")
                }
            })
        };
        let node = |method: &str, args: Value| {
            if method == "wallet_get_known_addresses" {
                return Ok(json!(["aa".repeat(32)]));
            }
            node(method, args)
        };
        let mut album = album();
        album.hear(&ask(1, &[line(1, "oops", 90), line(1, "clumsy", 90)]));
        assert_eq!(album.step(&node).unwrap(), Some(2_000));
        let op = sent.borrow()[0]["mantle_tx"]["ops"][0]["payload"].clone();
        assert_eq!(op["parent"], "00".repeat(32));
        assert_eq!(op["channel_id"], album.channel());
        assert_eq!(album.step(&node).unwrap(), None);
        let text = hex::decode(op["inscription"].as_str().unwrap()).unwrap();
        *tip.borrow_mut() = Some(("ab".repeat(32), 1_010));
        assert!(album.found(&text, 1_010));
        assert!(album.found(&text, 1_010));
        assert_eq!(album.pages.len(), 1);
        assert_eq!(album.count(), (2, 0));
        assert_eq!(album.news(), std::slice::from_ref(&text));
        assert_eq!(album.hear(&ask(1, &[line(1, "oops", 90)])), [text]);
        album.hear(&ask(2, &[line(2, "oops", 90)]));
        *slot.borrow_mut() = 1_100;
        assert_eq!(album.step(&node).unwrap(), None);
        *slot.borrow_mut() = 1_400;
        assert_eq!(album.step(&node).unwrap(), Some(2_000));
        let last = sent.borrow().last().unwrap()["mantle_tx"]["ops"][0]["payload"].clone();
        assert_eq!(last["parent"], "ab".repeat(32));
        assert!(!album.found(&ask(1, &[line(1, "striker", 90)]), 1_400));
        album.hear(&ask(3, &[line(3, "oops", 90)]));
        *slot.borrow_mut() = 5_000;
        assert_eq!(album.step(&node).unwrap(), None, "two pages a day at most");

        let mut again = self::album();
        for (slot, page) in &album.pages {
            again.found(page, *slot);
        }
        again.found(&ask(9, &[line(4, "oops", 90)]), 4_000);
        again.hear(&ask(3, &[line(3, "oops", 90)]));
        assert_eq!(again.count().1, 1);
        assert_eq!(
            again.step(&node).unwrap(),
            None,
            "a restart does not reset the day"
        );
    }
}
