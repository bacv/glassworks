use crate::room::sane;
use crate::session::write_private;
use crate::wire::Sample;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::PathBuf;
use std::sync::mpsc::{channel, Sender};

const PLAYERS: usize = 10_000;
const SAVE_MS: u64 = 4_000;
const GONE_MS: u64 = 3_000;

#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Place {
    pub at: Sample,
    pub time: u64,
}

struct Here {
    heard: u64,
    before: Option<Place>,
}

#[derive(Default)]
pub struct Places {
    writer: Option<Sender<String>>,
    players: BTreeMap<String, Place>,
    here: BTreeMap<String, Here>,
    changed: Option<u64>,
}

impl Places {
    pub fn open(path: Option<PathBuf>) -> Self {
        let text = path.as_ref().and_then(|path| std::fs::read(path).ok());
        let saved: BTreeMap<String, Value> = text
            .and_then(|bytes| serde_json::from_slice(&bytes).ok())
            .unwrap_or_default();
        let players = saved.into_iter().filter_map(|(id, one)| {
            let place: Place = serde_json::from_value(one).ok()?;
            sane(&place.at).then_some((id, place))
        });
        let players = players.take(PLAYERS).collect();
        Self {
            writer: path.map(writer),
            players,
            ..Self::default()
        }
    }

    pub fn saw(&mut self, id: &str, at: &Sample, now: u64) {
        if !sane(at) {
            return;
        }
        let before = self.players.get(id).copied();
        if before.is_none() && self.players.len() >= PLAYERS {
            let oldest = self.players.iter().min_by_key(|(_, place)| place.time);
            if let Some(oldest) = oldest.map(|(id, _)| id.clone()) {
                self.players.remove(&oldest);
            }
        }
        let here = self.here.entry(id.to_owned());
        here.or_insert(Here { heard: now, before }).heard = now;
        if before.is_none_or(|place| place.at != *at) {
            self.changed.get_or_insert(now);
        }
        let place = Place { at: *at, time: now };
        self.players.insert(id.to_owned(), place);
    }

    pub fn before(&self, id: &str) -> Option<Place> {
        match self.here.get(id) {
            Some(here) => here.before,
            None => self.players.get(id).copied(),
        }
    }

    pub fn left(&mut self, id: &str) {
        if self.here.remove(id).is_some() {
            self.save();
        }
    }

    pub fn tick(&mut self, now: u64) {
        let count = self.here.len();
        self.here
            .retain(|_, here| now.saturating_sub(here.heard) < GONE_MS);
        let due = |since: u64| now.saturating_sub(since) >= SAVE_MS;
        if self.here.len() < count || self.changed.is_some_and(due) {
            self.save();
        }
    }

    fn save(&mut self) {
        self.changed = None;
        if let Some(writer) = &self.writer {
            let _ = writer.send(json!(self.players).to_string());
        }
    }
}

fn writer(path: PathBuf) -> Sender<String> {
    let (sender, texts) = channel::<String>();
    std::thread::spawn(move || {
        while let Ok(text) = texts.recv() {
            let text = texts.try_iter().last().unwrap_or(text);
            if let Err(error) = write_private(&path, text.as_bytes()) {
                eprintln!("cannot save where the players are: {error}");
            }
        }
    });
    sender
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::Path;

    const T: u64 = 1_000_000_000;

    fn at(x: f32) -> Sample {
        Sample(x, 0.1, 2.0, 0.5, 0, 1.0)
    }

    fn file(name: &str) -> PathBuf {
        let name = format!("glassworks-places-{}-{name}", std::process::id());
        let path = std::env::temp_dir().join(name);
        let _ = std::fs::remove_file(&path);
        path
    }

    fn until(path: &Path, id: &str, x: f32) {
        for _ in 0..200 {
            let place = Places::open(Some(path.to_owned())).before(id);
            if place.is_some_and(|place| place.at == at(x)) {
                return;
            }
            std::thread::sleep(std::time::Duration::from_millis(20));
        }
        panic!("{id} is not at {x}");
    }

    #[test]
    fn a_change_is_written_within_five_seconds_and_a_goodbye_or_silence_at_once() {
        let path = file("when");
        let mut places = Places::open(Some(path.clone()));
        for n in 0..50 {
            places.saw("a", &at(n as f32), T + n * 100);
            places.tick(T + n * 100);
        }
        until(&path, "a", 40.0);
        places.left("a");
        until(&path, "a", 49.0);
        places.saw("a", &at(60.0), T + 6_000);
        places.tick(T + 6_000 + GONE_MS - 1);
        assert_eq!(places.before("a").unwrap().at, at(49.0));
        places.tick(T + 6_000 + GONE_MS);
        until(&path, "a", 60.0);
        assert_eq!(places.before("a").unwrap().at, at(60.0));
    }

    #[test]
    fn a_damaged_file_or_entry_is_left_out() {
        let path = file("damaged");
        std::fs::write(&path, "{\"a\": {\"at\": [1").unwrap();
        let mut places = Places::open(Some(path.clone()));
        assert_eq!(places.before("a"), None);
        places.saw("a", &at(1.0), T);
        places.left("a");
        until(&path, "a", 1.0);
        let good = json!({"at": at(2.0), "time": T});
        let far = json!({"at": [5000.0, 0, 0, 0, 0, 0], "time": T});
        let text = json!({"a": good, "b": 7, "c": far}).to_string();
        std::fs::write(&path, text).unwrap();
        let places = Places::open(Some(path));
        assert_eq!(places.before("a").unwrap().at, at(2.0));
        assert_eq!((places.before("b"), places.before("c")), (None, None));
    }

    #[test]
    fn only_valid_places_count_and_the_oldest_makes_room() {
        let mut places = Places::default();
        for n in 0..PLAYERS as u64 {
            places.saw(&format!("{n:05}"), &at(1.0), T + n);
        }
        places.saw("00000", &at(f32::NAN), T + 20_000);
        places.saw("00000", &at(1000.5), T + 20_000);
        assert_eq!(places.players["00000"].time, T);
        places.saw("new", &at(3.0), T + 20_001);
        assert_eq!(places.players.len(), PLAYERS);
        assert!(!places.players.contains_key("00000") && places.players.contains_key("00001"));
    }
}
