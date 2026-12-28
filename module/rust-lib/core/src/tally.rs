use crate::album;
use crate::feats;
use crate::room::Sample;
use crate::session::write_private;
use crate::wire;
use ed25519_dalek::SigningKey;
use serde::{Deserialize, Serialize};
use serde_json::json;
use std::collections::BTreeMap;
use std::path::PathBuf;

const GAP_MS: u64 = 3_000;
const FASTEST: f64 = 12.0;
const PLAYERS: usize = 10_000;
const AHEAD_MS: u64 = 120_000;
const SAVE_MS: u64 = 60_000;

#[derive(Default, Serialize, Deserialize)]
struct Seen {
    ms: u64,
    metres: f64,
    #[serde(skip)]
    last: Option<(u64, f64, f64)>,
}

#[derive(Default)]
pub struct Tally {
    path: Option<PathBuf>,
    players: BTreeMap<String, Seen>,
    changed: bool,
    saved: u64,
}

impl Tally {
    pub fn open(path: Option<PathBuf>) -> Self {
        let players = path
            .as_ref()
            .and_then(|path| std::fs::read(path).ok())
            .and_then(|bytes| serde_json::from_slice(&bytes).ok())
            .unwrap_or_default();
        Self {
            path,
            players,
            ..Self::default()
        }
    }

    pub fn saw(&mut self, id: &str, at: &Sample, now: u64) {
        if self.players.len() >= PLAYERS && !self.players.contains_key(id) {
            return;
        }
        let here = json!(at);
        let (Some(x), Some(z)) = (here[0].as_f64(), here[2].as_f64()) else {
            return;
        };
        let one = self.players.entry(id.to_owned()).or_default();
        if let Some((then, a, b)) = one.last {
            let gap = now.saturating_sub(then);
            if gap < GAP_MS {
                one.ms += gap;
                let far = (x - a).hypot(z - b);
                if far <= FASTEST * gap as f64 / 1000.0 {
                    one.metres += far;
                }
            }
        }
        one.last = Some((now, x, z));
        self.changed = true;
    }

    pub fn apart(&self, a: &str, b: &str) -> Option<f64> {
        let at = |id: &str| self.players.get(id)?.last;
        let ((_, ax, az), (_, bx, bz)) = (at(a)?, at(b)?);
        Some((ax - bx).hypot(az - bz))
    }

    pub fn vouch(
        &self,
        key: &SigningKey,
        world: &str,
        id: &str,
        feat: &str,
        at: u64,
        now: u64,
    ) -> Option<(u64, u64, String)> {
        let one = self.players.get(id)?;
        if feats::find(feat).is_none() || at > now + AHEAD_MS {
            return None;
        }
        let (secs, metres) = (one.ms / 1000, one.metres as u64);
        let body = album::witness(world, id, feat, at, secs, metres);
        Some((secs, metres, wire::sign(key, &body)))
    }

    pub fn save(&mut self, now: u64) {
        if !self.changed || now.saturating_sub(self.saved) < SAVE_MS {
            return;
        }
        self.saved = now;
        self.changed = false;
        if let Some(path) = &self.path {
            if let Err(error) = write_private(path, json!(self.players).to_string().as_bytes()) {
                eprintln!("cannot save what was seen: {error}");
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn at(x: f32) -> Sample {
        serde_json::from_value(json!([x, 0.0, 0.0, 0.0, 0, 1.0])).unwrap()
    }

    #[test]
    fn only_time_and_steps_that_were_seen_count() {
        let mut tally = Tally::default();
        for n in 0..=100u16 {
            tally.saw("a", &at(f32::from(n) * 0.2), 1_000 + u64::from(n) * 100);
        }
        tally.saw("a", &at(900.0), 11_100);
        tally.saw("a", &at(901.0), 60_000);
        let key = SigningKey::from_bytes(&[7; 32]);
        let (secs, metres, sig) = tally.vouch(&key, "w", "a", "oops", 5, 60_000).unwrap();
        assert_eq!((secs, (19..=20).contains(&metres)), (10, true), "{metres}");
        let body = album::witness("w", "a", "oops", 5, secs, metres);
        assert!(wire::signs(&wire::public_hex(&key), &body, &sig));
        assert!(tally.vouch(&key, "w", "b", "oops", 5, 60_000).is_none());
        assert!(tally.vouch(&key, "w", "a", "nonsense", 5, 60_000).is_none());
        assert!(tally
            .vouch(&key, "w", "a", "oops", 900_000, 60_000)
            .is_none());
    }
}
