use glassworks_net::game::Game;
use glassworks_net::lan;
use glassworks_net::session::{now_ms, open_hunt, Session};
use serde_json::Value;
use std::net::UdpSocket;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::mpsc::channel;
use std::sync::Arc;
use std::time::Duration;

const LATE_MS: u64 = 1_500;

struct Seen {
    time: u64,
    at: [f64; 3],
}

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn sit(name: &str, dir: &Path, hub: &str) -> Arc<Session> {
    let text = std::fs::read_to_string(root().join("game/hunt.json")).unwrap();
    let (hunt, organiser) = open_hunt(&text).unwrap();
    let session = Session::start(hunt, organiser, name, &dir.join(name), channel().0).unwrap();
    let config = lan::Config {
        bind: ([127, 0, 0, 1], 0).into(),
        span: 1,
        hello: vec![],
        loopback: false,
    };
    session.nearby(config).unwrap();
    session.dial(hub);
    session
}

fn point(text: &str) -> Option<[f64; 3]> {
    let inside = text.split_once('(')?.1.split_once(')')?.0;
    let all: Vec<f64> = inside.split(", ").filter_map(|n| n.parse().ok()).collect();
    all.try_into().ok()
}

fn far(a: &[f64; 3], b: &[f64; 3]) -> f64 {
    let sum: f64 = a.iter().zip(b).map(|(a, b)| (a - b).powi(2)).sum();
    sum.sqrt()
}

fn take(view: &Value, agent: bool, into: &mut Vec<Seen>) {
    let players = view["players"].as_array().unwrap();
    for one in players.iter().filter(|one| one["agent"] == agent) {
        for step in one["path"].as_array().unwrap() {
            let number = |n: usize| step[n].as_f64().unwrap();
            into.push(Seen {
                time: step[0].as_u64().unwrap(),
                at: [number(1), number(2), number(3)],
            });
        }
    }
}

#[test]
#[ignore = "needs Godot and about half an hour: GODOT=godot"]
fn the_feed_follows_an_agent_through_the_factory() {
    let dir = std::env::temp_dir().join(format!("glassworks-live-agent-{}", now_ms()));
    std::fs::create_dir_all(&dir).unwrap();
    let hub = UdpSocket::bind("127.0.0.1:0")
        .unwrap()
        .local_addr()
        .unwrap();
    let hub = hub.to_string();
    let mut server = Command::new(env!("CARGO_BIN_EXE_glassworks-cli"))
        .arg("serve")
        .arg(root().join("game/hunt.json"))
        .arg(&hub)
        .stdout(Stdio::null())
        .spawn()
        .unwrap();
    let (host, map) = (sit("host", &dir, &hub), sit("map", &dir, &hub));
    let log = dir.join("game.log");
    let mut command = Command::new(std::env::var("GODOT").unwrap_or("godot".into()));
    command
        .args(["--headless", "--max-fps", "60", "--path"])
        .arg(root().join("game"))
        .args(["--", "--run=climb"])
        .stdout(std::fs::File::create(&log).unwrap());
    let mut game = Game::launch(command, Arc::clone(&host)).unwrap();

    let (mut since, mut read, mut told) = (0, 0, Vec::new());
    let (mut agent, mut player) = (Vec::new(), Vec::new());
    while game.exit().is_none() {
        std::thread::sleep(Duration::from_millis(200));
        let view = map.live(since, 30);
        since = view["n"].as_u64().unwrap();
        take(&view, true, &mut agent);
        take(&view, false, &mut player);
        let text = std::fs::read_to_string(&log).unwrap_or_default();
        let whole = text.rfind('\n').map_or(0, |end| end + 1);
        for line in text[read..whole].lines() {
            told.push((now_ms(), line.to_owned()));
        }
        read = whole;
    }
    let _ = server.kill();
    let _ = server.wait();

    let near = |all: &[Seen], time: u64, at: &[f64; 3]| {
        let close = all.iter().filter(|one| one.time.abs_diff(time) < LATE_MS);
        close
            .map(|one| far(&one.at, at))
            .fold(f64::INFINITY, f64::min)
    };
    let (mut walks, mut follows, mut lost) = (0, 0, 0);
    for (time, line) in &told {
        if let Some((_, rest)) = line.split_once(", now ") {
            let off = near(&agent, *time, &point(rest).unwrap());
            walks += 1;
            lost += usize::from(off > 0.5);
            println!("go_to   {off:5.2} m  {line}");
        } else if let Some((_, rest)) = line.split_once(", teammate ") {
            let (first, second) = rest.split_once(", agent ").unwrap();
            let host = near(&player, *time, &point(first).unwrap());
            let mate = near(&agent, *time, &point(second).unwrap());
            follows += 1;
            lost += usize::from(host > 0.5 || mate > 0.5);
            println!("follow  {host:5.2} m, {mate:5.2} m  {line}");
        } else if line.starts_with("FAIL") || line.starts_with("CLIMB") {
            println!("{line}");
        }
    }
    let mut gaps: Vec<u64> = Vec::new();
    let (mut quick, mut ordered) = (0, true);
    for pair in agent.windows(2) {
        let gap = pair[1].time.saturating_sub(pair[0].time);
        ordered &= pair[0].time < pair[1].time;
        quick += usize::from(far(&pair[0].at, &pair[1].at) > 1.5);
        gaps.push(gap);
    }
    gaps.sort_unstable();
    let share = |n: usize| gaps[(gaps.len() - 1) * n / 100];
    let highest = agent.iter().map(|one| one.at[1]).fold(0.0, f64::max);
    println!(
        "{} samples, gaps ms median {} p95 {} p99 {} worst {}, highest {highest:.1} m, {quick} steps over 1.5 m",
        agent.len(), share(50), share(95), share(99), share(100)
    );
    println!("{walks} walks, {follows} times followed, {lost} not in the feed");
    assert!(ordered && walks > 20 && follows >= 7 && lost == 0);
    assert!(share(95) <= 200 && highest > 27.0);
}
