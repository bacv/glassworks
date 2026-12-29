use glassworks_net::lan;
use glassworks_net::session::{self, Session};
use serde_json::{json, Value};
use std::sync::mpsc::{channel, Receiver};
use std::time::Duration;

fn wait(heard: &Receiver<Value>, kind: &str) -> Value {
    loop {
        let one = heard
            .recv_timeout(Duration::from_secs(90))
            .unwrap_or_else(|_| panic!("no {kind}"));
        if one["t"] == kind {
            return one;
        }
    }
}

#[test]
#[ignore = "needs the public game server with claims switched on"]
fn the_public_server_answers_a_claim() {
    let file = concat!(env!("CARGO_MANIFEST_DIR"), "/../../../game/hunt.json");
    let (hunt, organiser) = session::open_hunt(&std::fs::read_to_string(file).unwrap()).unwrap();
    let dir = std::env::temp_dir().join(format!("glassworks-claim-{}", std::process::id()));
    let (network, sent) = channel();
    let session = Session::start(hunt, organiser, "Test", &dir, network).unwrap();
    session.alone();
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
    assert_eq!(wait(&heard, "rules")["claims"], true);
    let item = "ab".repeat(32);
    session.from_game(&json!({"t": "inspect", "item": item}));
    wait(&heard, "done");
    session.from_game(&json!({"t": "claim", "items": [item]}));
    let verdict = loop {
        let one = wait(&heard, "verdict");
        if one["mine"] == true {
            break one;
        }
    };
    println!("{verdict}");
    assert_eq!(
        (&verdict["found"], &verdict["item"]),
        (&json!(false), &json!(item))
    );
    assert!(sent.try_iter().all(|one| !one.topic.contains("claims")));
    session.detach();
    session.close();
    let _ = std::fs::remove_dir_all(dir);
}

#[test]
#[ignore = "needs a game server and the key of one side treasure"]
fn a_side_treasure_is_won() {
    let file = concat!(env!("CARGO_MANIFEST_DIR"), "/../../../game/hunt.json");
    let text = std::fs::read_to_string(file).unwrap();
    let (hunt, organiser) = session::open_hunt(&text).unwrap();
    let dir = std::env::temp_dir().join(format!("glassworks-prize-{}", std::process::id()));
    let (network, _sent) = channel();
    let session = Session::start(hunt, organiser, "Test", &dir, network).unwrap();
    session.alone();
    session.prizes(session::open_prizes(&text));
    session
        .nearby(lan::Config {
            bind: ([0, 0, 0, 0], 0).into(),
            span: 1,
            hello: vec![],
            loopback: false,
        })
        .unwrap();
    session.dial(&std::env::var("PRIZE_SERVER").unwrap());
    let (game, heard) = channel();
    session.attach(game);
    assert_eq!(wait(&heard, "rules")["claims"], true);
    let list = std::env::var("PRIZE_ITEMS").unwrap();
    for (n, item) in list.split(',').enumerate() {
        session.from_game(&json!({"t": "inspect", "item": item}));
        wait(&heard, "done");
        session.from_game(&json!({"t": "claim", "items": [item]}));
        let verdict = wait(&heard, "verdict");
        assert_eq!(
            (&verdict["found"], &verdict["prize"]),
            (&json!(true), &json!(n + 1))
        );
    }
    session.detach();
    session.close();
    let _ = std::fs::remove_dir_all(dir);
}
