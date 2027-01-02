use crate::room::{clip, sane, Line, Sample, PATH_MAX as EXTRA_PATH, STEP_MS};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::time::{Duration, Instant};

pub const WATCH: Duration = Duration::from_secs(5);
const PATIENCE: Duration = Duration::from_secs(12);
const SILENCE_MS: u64 = 16_000;
const PATH_MS: u64 = 10_000;
const PATH_MAX: usize = 600;
const SAYS_MS: u64 = 120_000;
const SAYS_MAX: usize = 100;
const JUMP_MS: u64 = 30_000;
const MATE: &str = " (agent)";
const MATE_NAME: usize = 16;
const MATES: usize = 40;

struct Step {
    n: u64,
    time: u64,
    at: [f64; 3],
}

struct One {
    name: String,
    lag: i64,
    last: u64,
    heard: u64,
    path: VecDeque<Step>,
}

struct Said {
    n: u64,
    at: u64,
    id: String,
    line: Line,
}

#[derive(Default)]
pub struct Live {
    n: u64,
    people: BTreeMap<String, One>,
    says: VecDeque<Said>,
    asked: Option<Instant>,
    lost: Option<Instant>,
}

fn mate(one: &Value, on: u64) -> Option<(String, Vec<Sample>, Vec<u64>)> {
    if one["k"] != "mate" {
        return None;
    }
    let path: Vec<Sample> = one["path"]
        .as_array()?
        .iter()
        .map(step)
        .collect::<Option<_>>()?;
    if path.is_empty() || path.len() > EXTRA_PATH {
        return None;
    }
    let named = one["name"].as_str().unwrap_or("Agent");
    let name = clip(named.trim_end_matches(MATE), MATE_NAME) + MATE;
    let told = one["times"].as_array().into_iter().flatten();
    let told: Vec<u64> = told
        .filter_map(Value::as_f64)
        .filter(|time| *time >= 0.0)
        .map(|time| time as u64)
        .collect();
    let timed = told.len() == path.len()
        && one["times"].as_array().map(Vec::len) == Some(path.len())
        && told.windows(2).all(|pair| pair[0] < pair[1]);
    let last = path.len() as u64 - 1;
    let guess = (0..=last).map(|n| on.saturating_sub((last - n) * STEP_MS));
    let times = if timed { told } else { guess.collect() };
    Some((name, path, times))
}

fn step(raw: &Value) -> Option<Sample> {
    let raw: Vec<f64> = raw
        .as_array()?
        .iter()
        .map(Value::as_f64)
        .collect::<Option<_>>()?;
    let [x, y, z, yaw, state, speed] = raw[..] else {
        return None;
    };
    let [x, y, z, yaw, speed] = [x, y, z, yaw, speed].map(|one| one as f32);
    let sample = Sample(x, y, z, yaw, state as u8, speed);
    (sane(&sample) && state.abs() <= 1000.0).then_some(sample)
}

fn metres(value: f32) -> f64 {
    (f64::from(value) * 1000.0).round() / 1000.0
}

pub fn nobody(now: u64, stay: u64) -> Value {
    json!({"n": 0, "now": now, "state": "no answer", "stay": stay, "players": [], "says": []})
}

impl Live {
    pub fn saw(&mut self, id: &str, name: &str, path: &[Sample], times: &[u64], now: u64) {
        self.walked(id, name, path, times, now, now);
    }

    pub fn mates(&mut self, host: &str, extra: &[Value], now: u64) {
        let Some(on) = self.people.get(host).and_then(|one| one.path.back()) else {
            return;
        };
        let on = on.time;
        for one in extra.iter().take(MATES) {
            if let Some((name, path, times)) = mate(one, on) {
                self.walked(&format!("{host}+"), &name, &path, &times, on, now);
            }
        }
    }

    fn walked(&mut self, id: &str, name: &str, path: &[Sample], times: &[u64], on: u64, now: u64) {
        let Some(newest) = times.last() else {
            return;
        };
        let lag = on as i64 - *newest as i64;
        let one = self.people.entry(id.to_owned()).or_insert(One {
            name: String::new(),
            lag,
            last: 0,
            heard: now,
            path: VecDeque::new(),
        });
        if lag.abs_diff(one.lag) > JUMP_MS {
            one.lag = lag;
            one.last = 0;
        }
        one.lag = lag.min(one.lag);
        if !one.path.is_empty() && *newest <= one.last {
            return;
        }
        name.clone_into(&mut one.name);
        one.heard = now;
        for (at, time) in path.iter().zip(times) {
            if !one.path.is_empty() && *time <= one.last {
                continue;
            }
            one.last = *time;
            let after = one.path.back().map_or(0, |last| last.time + 1);
            self.n += 1;
            one.path.push_back(Step {
                n: self.n,
                time: time.saturating_add_signed(one.lag).max(after),
                at: [metres(at.0), metres(at.1), metres(at.2)],
            });
        }
        let old = |step: &Step| step.time + PATH_MS < now;
        while one.path.len() > PATH_MAX || one.path.len() > 1 && old(&one.path[0]) {
            one.path.pop_front();
        }
    }

    fn speaker(&self, line: &Line) -> String {
        let mate = format!("{}+", line.from);
        let named = line.name.ends_with("(agent)");
        if self.people.contains_key(&mate) && (named || !self.people.contains_key(&line.from)) {
            mate
        } else {
            line.from.clone()
        }
    }

    pub fn said(&mut self, line: &Line, now: u64) {
        let id = self.speaker(line);
        self.n += 1;
        self.says.push_back(Said {
            n: self.n,
            at: now,
            id,
            line: line.clone(),
        });
        if self.says.len() > SAYS_MAX {
            self.says.pop_front();
        }
    }

    pub fn left(&mut self, id: &str) {
        self.people.remove(id);
        self.people.remove(&format!("{id}+"));
    }

    pub fn clear(&mut self) {
        self.people.clear();
        self.says.clear();
        self.lost = None;
    }

    pub fn ask(&mut self) -> bool {
        self.asked.replace(Instant::now()).is_none()
    }

    pub fn watched(&self) -> bool {
        self.asked.is_some()
    }

    pub fn forgotten(&mut self) -> bool {
        let over = self.asked.is_some_and(|asked| asked.elapsed() >= WATCH);
        if over {
            self.asked = None;
            self.lost = None;
        }
        over
    }

    pub fn state(&mut self, connected: bool, hopeless: bool) -> &'static str {
        if connected {
            self.lost = None;
            return "connected";
        }
        let lost = self.lost.get_or_insert_with(Instant::now);
        if hopeless || lost.elapsed() >= PATIENCE {
            "no answer"
        } else {
            "connecting"
        }
    }

    pub fn view(&mut self, since: u64, me: &str, state: &str, stay: u64, now: u64) -> Value {
        let since = if since > self.n { 0 } else { since };
        self.people
            .retain(|_, one| now.saturating_sub(one.heard) < SILENCE_MS);
        let hosts: BTreeSet<String> = self.people.keys().cloned().collect();
        let hosted = |id: &str| id.strip_suffix('+').is_none_or(|host| hosts.contains(host));
        self.people.retain(|id, _| hosted(id));
        self.says
            .retain(|said| now.saturating_sub(said.at) < SAYS_MS);
        let players = self.people.iter().map(|(id, one)| {
            let fresh = one.path.iter().filter(|step| step.n > since);
            let path: Vec<Value> = fresh
                .map(|step| json!([step.time, step.at[0], step.at[1], step.at[2]]))
                .collect();
            json!({"id": id, "name": one.name, "me": id == me, "agent": id.ends_with('+'), "path": path})
        });
        let players: Vec<Value> = players.collect();
        let fresh = self.says.iter().filter(|said| said.n > since);
        let says: Vec<Value> = fresh
            .map(|said| {
                json!({"n": said.n, "id": said.id, "name": said.line.name,
                    "text": said.line.text, "at": said.at})
            })
            .collect();
        json!({"n": self.n, "now": now, "state": state, "stay": stay, "players": players, "says": says})
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const T: u64 = 1_000_000_000;

    fn at(x: f32) -> Sample {
        Sample(x, 0.1, 0.0, 0.0, 0, 1.0)
    }

    fn line(text: &str) -> Line {
        Line {
            from: "a".into(),
            name: "Ada".into(),
            seq: 1,
            text: text.into(),
        }
    }

    fn times(view: &Value) -> Vec<u64> {
        let path = view["players"][0]["path"].as_array().unwrap();
        path.iter().map(|step| step[0].as_u64().unwrap()).collect()
    }

    #[test]
    fn only_what_is_new_is_told_and_everybody_present_is_listed() {
        let mut live = Live::default();
        live.saw("a", "Ada", &[at(1.0), at(1.1)], &[T, T + 200], T + 200);
        live.said(&line("hello"), T + 200);
        let all = live.view(0, "a", "connected", 30, T + 300);
        assert_eq!(
            all["players"][0]["path"],
            json!([[T, 1.0, 0.1, 0.0], [T + 200, 1.1, 0.1, 0.0]])
        );
        assert_eq!(
            (&all["n"], &all["players"][0]["me"]),
            (&json!(3), &json!(true))
        );
        assert_eq!(
            all["says"],
            json!([{"n": 3, "id": "a", "name": "Ada", "text": "hello", "at": T + 200}])
        );
        let none = live.view(3, "b", "connected", 30, T + 400);
        assert_eq!(
            none["players"],
            json!([{"id": "a", "name": "Ada", "me": false, "agent": false, "path": []}])
        );
        assert_eq!(none["says"], json!([]));
        assert_eq!(
            times(&live.view(99, "b", "connected", 30, T + 400)).len(),
            2
        );
        live.left("a");
        let gone = live.view(3, "b", "connected", 30, T + 400);
        assert_eq!(gone["players"], json!([]));
    }

    #[test]
    fn times_of_a_wrong_clock_are_moved_to_ours_and_stay_in_order() {
        let mut live = Live::default();
        let wrong = T + 90_000;
        for (n, delay) in [(0, 80), (1, 30), (2, 60), (3, 30)] {
            let sent = n * 200;
            live.saw("a", "Ada", &[at(1.0)], &[wrong + sent], T + sent + delay);
        }
        let seen = times(&live.view(0, "", "connected", 30, T + 700));
        assert_eq!(seen, [T + 80, T + 230, T + 430, T + 630]);
        live.saw("a", "Ada", &[at(1.0)], &[T + 1000], T + 1020);
        let seen = times(&live.view(0, "", "connected", 30, T + 1020));
        assert_eq!(seen.last(), Some(&(T + 1020)));
    }

    fn walks(path: Value, times: Value) -> Value {
        json!({"k": "mate", "name": "Robin", "path": path, "times": times})
    }

    fn agent(view: &Value) -> Option<&Value> {
        let all = view["players"].as_array().unwrap();
        all.iter().find(|one| one["agent"] == true)
    }

    fn on(x: f64) -> Value {
        json!([x, 0.1, 0, 0.5, 0, 2.6])
    }

    #[test]
    fn an_agent_walks_while_its_host_stands_still() {
        let mut live = Live::default();
        let mut first = 0;
        for n in 0..50 {
            let (now, own) = (T + n * 200, 5_000 + n * 200);
            live.saw("a", "Ada", &[at(1.0)], &[now - 40], now);
            let path = json!([on(n as f64), on(n as f64 + 0.5)]);
            let late = if n % 5 == 2 { 90 } else { 0 };
            let extra = walks(path, json!([own - 110 - late, own - 10 - late]));
            live.mates("a", &[json!({"k": "stone"}), extra], now);
            first = if n == 9 { live.n } else { first };
        }
        let view = live.view(first, "a", "connected", 30, T + 9_800);
        let (host, mate) = (&view["players"][0], agent(&view).unwrap());
        assert_eq!(
            (&mate["id"], &mate["name"]),
            (&json!("a+"), &json!("Robin (agent)"))
        );
        assert_eq!(
            (&host["agent"], &mate["me"]),
            (&json!(false), &json!(false))
        );
        let still = |one: &Value| one[1] == 1.0;
        assert!(host["path"].as_array().unwrap().iter().all(still));
        let path = mate["path"].as_array().unwrap();
        assert_eq!(path.len(), 80);
        for pair in path.windows(2) {
            let gap = pair[1][0].as_u64().unwrap() - pair[0][0].as_u64().unwrap();
            assert!((10..=190).contains(&gap), "{gap}");
            assert_eq!(
                pair[1][1].as_f64().unwrap() - pair[0][1].as_f64().unwrap(),
                0.5
            );
        }
        assert_eq!(
            path[79][0],
            host["path"].as_array().unwrap().last().unwrap()[0]
        );
    }

    #[test]
    fn a_repeated_damaged_or_oversized_extra_changes_nothing() {
        let mut live = Live::default();
        let good = walks(json!([on(1.0), on(2.0)]), json!([500, 600]));
        live.mates("a", &[good.clone()], T);
        assert!(live.people.is_empty(), "an agent without a host");
        live.saw("a", "Ada", &[at(1.0)], &[T], T);
        live.mates("a", &[good.clone()], T);
        live.saw("a", "Ada", &[at(1.0)], &[T + 100], T + 100);
        let before = live.view(0, "", "connected", 30, T + 100);
        assert_eq!(agent(&before).unwrap()["path"].as_array().unwrap().len(), 2);
        let bad = [
            good,
            walks(json!([on(5.0)]), json!([550])),
            walks(json!([on(1000.5)]), json!([900])),
            walks(json!([[1, 2, 3]]), json!([900])),
            walks(json!([["x", 0, 0, 0, 0, 0]]), json!([900])),
            walks(json!([on(1.0), null]), json!([900, 901])),
            walks(
                json!(vec![on(1.0); 17]),
                json!((900..917).collect::<Vec<_>>()),
            ),
            walks(json!([]), json!([])),
            walks(json!("far"), json!([900])),
            json!({"k": "mate"}),
            json!(["mate"]),
            json!(null),
        ];
        live.mates("a", &bad, T + 100);
        assert_eq!(live.view(0, "", "connected", 30, T + 100), before);
        let many: Vec<Value> = (0..90)
            .map(|n| walks(json!([on(1.0)]), json!([700 + n])))
            .collect();
        live.mates("a", &many, T + 100);
        let after = live.view(0, "", "connected", 30, T + 100);
        let path = agent(&after).unwrap()["path"].as_array().unwrap();
        assert_eq!(path.len(), 2 + MATES);
        assert!(path
            .windows(2)
            .all(|pair| pair[0][0].as_u64() < pair[1][0].as_u64()));
    }

    #[test]
    fn words_go_to_the_agent_or_to_its_host() {
        let mut live = Live::default();
        let say = |live: &mut Live, name: &str| {
            let name = name.to_owned();
            live.said(
                &Line {
                    name,
                    ..line("hello")
                },
                T,
            );
            let view = live.view(live.n - 1, "", "connected", 30, T);
            view["says"][0]["id"].as_str().unwrap().to_owned()
        };
        live.saw("a", "Ada", &[at(1.0)], &[T], T);
        assert_eq!(say(&mut live, "Robin (agent)"), "a");
        live.mates("a", &[walks(json!([on(1.0)]), json!([500]))], T);
        assert_eq!(say(&mut live, "Robin (agent)"), "a+");
        assert_eq!(say(&mut live, "Ada"), "a");
        live.people.remove("a");
        assert_eq!(say(&mut live, "Ada"), "a+");
    }

    #[test]
    fn an_agent_leaves_with_its_host_or_after_a_silence() {
        let mut live = Live::default();
        let here = |live: &mut Live, now: u64| {
            live.view(0, "", "connected", 30, now)["players"]
                .as_array()
                .unwrap()
                .len()
        };
        let walk = |live: &mut Live, now: u64, own: u64| {
            live.saw("a", "Ada", &[at(1.0)], &[now], now);
            live.mates("a", &[walks(json!([on(1.0)]), json!([own]))], now);
        };
        walk(&mut live, T, 50_000);
        assert_eq!(here(&mut live, T), 2);
        live.left("a");
        assert_eq!(here(&mut live, T), 0);
        walk(&mut live, T, 50_000);
        live.saw("a", "Ada", &[at(1.0)], &[T + SILENCE_MS], T + SILENCE_MS);
        assert_eq!(here(&mut live, T + SILENCE_MS), 1);
        walk(&mut live, T + 20_000, 70_000);
        walk(&mut live, T + 20_100, 100);
        walk(&mut live, T + 20_200, 200);
        let view = live.view(0, "", "connected", 30, T + 20_200);
        assert_eq!(agent(&view).unwrap()["path"].as_array().unwrap().len(), 3);
        assert_eq!(here(&mut live, T + 20_200 + SILENCE_MS), 0);
    }

    #[test]
    fn the_silent_and_the_old_are_forgotten() {
        let mut live = Live::default();
        for n in 0..1000 {
            live.saw("a", "Ada", &[at(1.0)], &[T + n * 50], T + n * 50);
            live.said(&line("again"), T + n * 50);
        }
        let now = T + 999 * 50;
        let all = live.view(0, "", "connected", 30, now);
        assert!((200..=202).contains(&times(&all).len()));
        assert_eq!(all["says"].as_array().unwrap().len(), SAYS_MAX);
        let later = live.view(0, "", "connected", 30, now + SILENCE_MS);
        assert_eq!(later["players"], json!([]));
        let later = live.view(0, "", "connected", 30, now + SAYS_MS);
        assert_eq!(later["says"], json!([]));
    }

    #[test]
    fn a_server_that_cannot_be_found_is_told_at_once_and_a_silent_one_after_a_while() {
        let mut live = Live::default();
        assert_eq!(live.state(false, false), "connecting");
        assert_eq!(live.state(false, true), "no answer");
        live.lost = Instant::now().checked_sub(PATIENCE);
        assert_eq!(live.state(false, false), "no answer");
        assert_eq!(live.state(true, true), "connected");
        assert_eq!(live.state(false, false), "connecting");
        assert!(live.ask() && !live.ask() && !live.forgotten());
        live.asked = Instant::now().checked_sub(WATCH);
        assert!(live.forgotten() && !live.watched() && live.ask());
    }
}
