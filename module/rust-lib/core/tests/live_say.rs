use glassworks_net::lan;
use glassworks_net::session::{self, Session};
use serde_json::{json, Value};
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;
use std::time::{Duration, Instant};

fn join(name: &str) -> (Arc<Session>, Receiver<Value>) {
    let file = concat!(env!("CARGO_MANIFEST_DIR"), "/../../../game/hunt.json");
    let (hunt, organiser) = session::open_hunt(&std::fs::read_to_string(file).unwrap()).unwrap();
    let dir = std::env::temp_dir().join(format!("glassworks-say-{}-{name}", std::process::id()));
    let (network, _) = channel();
    let session = Session::start(hunt, organiser, name, &dir, network).unwrap();
    session
        .nearby(lan::Config {
            bind: ([0, 0, 0, 0], 0).into(),
            span: 1,
            hello: vec![],
            loopback: false,
        })
        .unwrap();
    session.dial("glassworks.voo.fm");
    let (game, heard) = channel();
    session.attach(game);
    (session, heard)
}

#[test]
#[ignore = "needs the public game server"]
fn two_players_talk_and_see_each_other_through_the_public_server() {
    let ((a, _own), (b, heard)) = (join("Test A"), join("Test B"));
    let (mut line, mut moved) = (None, false);
    let start = Instant::now();
    let mut said = false;
    while (line.is_none() || !moved) && start.elapsed() < Duration::from_secs(40) {
        for one in [&a, &b] {
            one.from_game(&json!({"t": "pos", "at": [900.0, 0.1, start.elapsed().as_secs_f32(), 0.0, 0, 1.0], "feed": 50}));
        }
        if !said && start.elapsed() > Duration::from_secs(5) {
            said = true;
            a.from_game(&json!({"t": "chat", "text": "(test of the chat, please ignore)"}));
        }
        for one in heard.try_iter() {
            moved |= one["t"] == "peer" && one["name"] == "Test A";
            if one["t"] == "chat" && one["who"] == "Test A" {
                line = Some(one);
            }
        }
        std::thread::sleep(Duration::from_millis(50));
    }
    println!("{line:?} {}", b.summary());
    a.detach();
    b.detach();
    assert!(moved && line.is_some());
}
