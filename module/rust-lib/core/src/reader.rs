use crate::pay::{decoded, number, ready, Call};
use serde_json::{json, Value};
use std::collections::BTreeMap;

const PAGE_SLOTS: u64 = 1_000;
const PAGES: u32 = 30;
const WALK: usize = 5_000;
const INSCRIBE: u64 = 0x11;

pub struct Found {
    pub text: Vec<u8>,
    pub channel: String,
    pub slot: u64,
}

struct Block {
    parent: String,
    slot: u64,
    found: Vec<Found>,
    read: bool,
}

pub struct Reader {
    call: Call,
    depth: usize,
    next: u64,
    behind: bool,
    blocks: BTreeMap<String, Block>,
}

fn inscriptions(block: &Value) -> Vec<Found> {
    let slot = number(&block["header"]["slot"]).unwrap_or(0);
    block["transactions"]
        .as_array()
        .into_iter()
        .flatten()
        .flat_map(|tx| tx["mantle_tx"]["ops"].as_array().into_iter().flatten())
        .filter(|op| op["opcode"] == INSCRIBE)
        .filter_map(|op| {
            let payload = &op["payload"];
            Some(Found {
                text: hex::decode(payload["inscription"].as_str()?).ok()?,
                channel: payload["channel_id"]
                    .as_str()
                    .unwrap_or_default()
                    .to_owned(),
                slot,
            })
        })
        .collect()
}

impl Reader {
    pub fn new(call: Call, from: u64, depth: usize) -> Self {
        Self {
            call,
            depth,
            next: from,
            behind: true,
            blocks: BTreeMap::new(),
        }
    }

    pub fn ask(&self, method: &str, args: Value) -> Result<Value, String> {
        (self.call)(method, args).map(decoded)
    }

    pub fn caught_up(&self) -> bool {
        !self.behind
    }

    pub fn step(&mut self) -> Result<Vec<Found>, String> {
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
                news.append(&mut inscriptions(block));
            }
            self.next = end + 1;
        }
        self.behind = self.next <= last_final;
        if self.behind {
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
                    found: inscriptions(&block),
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
            news.append(&mut block.found);
        }
        let next = self.next;
        self.blocks.retain(|_, block| block.slot + 1 >= next);
        Ok(news)
    }
}
