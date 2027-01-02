use crate::album::Line;
use crate::session::write_private;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};
use std::sync::LazyLock;

const FILE: &str = "feats.json";
const STEP: u64 = 1_000;
const MARKS: usize = 200;
const MARK: usize = 60;

#[derive(Deserialize)]
struct Stat {
    id: String,
    label: String,
}

#[derive(Deserialize)]
pub struct Feat {
    pub id: String,
    pub name: String,
    pub text: String,
    stat: String,
    goal: u64,
}

#[derive(Deserialize)]
struct Book {
    stats: Vec<Stat>,
    feats: Vec<Feat>,
}

static BOOK: LazyLock<Book> = LazyLock::new(|| {
    serde_json::from_str(include_str!("feats.json")).expect("feats.json is checked by a test")
});

pub fn find(id: &str) -> Option<&'static Feat> {
    BOOK.feats.iter().find(|one| one.id == id)
}

#[derive(Default, Serialize, Deserialize)]
#[serde(default)]
struct Record {
    counts: BTreeMap<String, u64>,
    marks: BTreeMap<String, BTreeSet<String>>,
    earned: BTreeMap<String, u64>,
    proofs: BTreeMap<String, (String, Line)>,
    written: BTreeSet<String>,
}

pub struct Feats {
    path: PathBuf,
    record: Record,
    changed: bool,
}

impl Feats {
    pub fn open(folder: &Path) -> Self {
        let path = folder.join(FILE);
        let record = std::fs::read(&path)
            .ok()
            .and_then(|bytes| serde_json::from_slice(&bytes).ok())
            .unwrap_or_default();
        Self {
            path,
            record,
            changed: false,
        }
    }

    fn known(stat: &str) -> bool {
        BOOK.stats.iter().any(|one| one.id == stat) || BOOK.feats.iter().any(|one| one.stat == stat)
    }

    fn total(&self, stat: &str) -> u64 {
        let marks = self.record.marks.get(stat).map_or(0, BTreeSet::len) as u64;
        marks + self.record.counts.get(stat).copied().unwrap_or(0)
    }

    pub fn count(&mut self, stat: &str, n: u64, now: u64) -> Vec<&'static Feat> {
        if n == 0 || !Self::known(stat) {
            return Vec::new();
        }
        let total = self.record.counts.entry(stat.to_owned()).or_default();
        *total = total.saturating_add(n.min(STEP));
        self.changed = true;
        self.award(stat, now)
    }

    pub fn mark(&mut self, stat: &str, what: &str, now: u64) -> Vec<&'static Feat> {
        if !Self::known(stat) || what.is_empty() {
            return Vec::new();
        }
        let marks = self.record.marks.entry(stat.to_owned()).or_default();
        if marks.len() >= MARKS || !marks.insert(what.chars().take(MARK).collect()) {
            return Vec::new();
        }
        self.changed = true;
        self.award(stat, now)
    }

    fn award(&mut self, stat: &str, now: u64) -> Vec<&'static Feat> {
        let total = self.total(stat);
        let mut news = Vec::new();
        for feat in BOOK.feats.iter().filter(|one| one.stat == stat) {
            if total >= feat.goal && !self.record.earned.contains_key(&feat.id) {
                self.record.earned.insert(feat.id.clone(), now);
                news.push(feat);
            }
        }
        news
    }

    pub fn unseen(&self) -> Vec<(String, u64)> {
        let new = |(id, _): &(&String, &u64)| {
            !self.record.proofs.contains_key(*id) && !self.record.written.contains(*id)
        };
        let all = self.record.earned.iter().filter(new);
        all.map(|(id, at)| (id.clone(), *at)).collect()
    }

    pub fn earned(&self, id: &str) -> Option<u64> {
        self.record.earned.get(id).copied()
    }

    pub fn prove(&mut self, server: &str, line: Line) {
        self.changed = true;
        self.record
            .proofs
            .insert(line.feat.clone(), (server.to_owned(), line));
    }

    pub fn unwritten(&self) -> Vec<(String, Line)> {
        self.record.proofs.values().cloned().collect()
    }

    pub fn written(&mut self, id: &str) {
        self.record.proofs.remove(id);
        self.changed |= self.record.written.insert(id.to_owned());
    }

    pub fn save(&mut self) -> std::io::Result<()> {
        if std::mem::take(&mut self.changed) {
            write_private(&self.path, json!(self.record).to_string().as_bytes())?;
        }
        Ok(())
    }

    pub fn view(&self) -> Value {
        let stats: Vec<Value> = BOOK
            .stats
            .iter()
            .map(|one| json!({"id": one.id, "label": one.label, "value": self.total(&one.id)}))
            .collect();
        let list: Vec<Value> = BOOK
            .feats
            .iter()
            .map(|one| {
                json!({"id": one.id, "name": one.name, "text": one.text, "goal": one.goal,
                    "value": self.total(&one.stat).min(one.goal), "earned": self.record.earned.get(&one.id),
                    "written": self.record.written.contains(&one.id)})
            })
            .collect();
        json!({"stats": stats, "list": list})
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn folder(name: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("glassworks-feats-{}-{name}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn every_line_of_the_book_makes_sense() {
        let ids: BTreeSet<&String> = BOOK.feats.iter().map(|one| &one.id).collect();
        assert_eq!(ids.len(), BOOK.feats.len());
        assert!(BOOK
            .feats
            .iter()
            .all(|one| one.goal > 0 && !one.name.is_empty() && !one.text.is_empty()));
    }

    #[test]
    fn every_feat_has_its_picture() {
        let pictures =
            std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../../app/src/qml/feats");
        if !pictures.exists() {
            return;
        }
        let missing: Vec<&String> = BOOK
            .feats
            .iter()
            .map(|one| &one.id)
            .filter(|id| !pictures.join(format!("{id}.png")).exists())
            .collect();
        assert!(missing.is_empty(), "no picture for {missing:?}");
    }

    #[test]
    fn a_feat_is_earned_once_and_survives_a_restart() {
        let dir = folder("once");
        let mut feats = Feats::open(&dir);
        let first = feats.count("glass", 1, 5);
        assert_eq!(
            first.iter().map(|one| one.id.as_str()).collect::<Vec<_>>(),
            ["oops"]
        );
        assert_eq!(feats.count("glass", 200, 6).len(), 1);
        feats.save().unwrap();
        let mut again = Feats::open(&dir);
        assert!(again.count("glass", 1, 7).is_empty());
        assert_eq!(again.view()["stats"][0]["value"], 202);
        assert_eq!(again.view()["list"][0]["earned"], 5);
    }

    #[test]
    fn the_same_place_counts_once_and_unknown_things_never() {
        let mut feats = Feats::open(&folder("marks"));
        assert!(feats.mark("people", "lena", 1).is_empty());
        assert!(feats.mark("people", "lena", 1).is_empty());
        assert_eq!(feats.mark("people", "sefa", 1).len(), 1);
        assert!(feats.count("cheats", 5, 1).is_empty());
        assert!(feats.record.counts.is_empty());
    }

    #[test]
    fn a_damaged_file_starts_over() {
        let dir = folder("damaged");
        std::fs::write(dir.join(FILE), "{oops").unwrap();
        assert_eq!(Feats::open(&dir).total("glass"), 0);
    }
}
