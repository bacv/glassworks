use glassworks_net::desk::Desk;
use glassworks_net::hunt::{Hunt, DEFAULT_POW};
use glassworks_net::lan::{self, Frame, Lan};
use glassworks_net::places::Places;
use glassworks_net::session::{now_ms, player_key, Session};
use glassworks_net::tally::Tally;
use serde_json::{json, Value};
use std::net::{SocketAddr, UdpSocket};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;
use std::time::{Duration, Instant};

struct Server(Child);

impl Drop for Server {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

fn folder(name: &str) -> PathBuf {
    let name = format!("glassworks-placed-{}-{name}", std::process::id());
    let dir = std::env::temp_dir().join(name);
    let _ = std::fs::remove_dir_all(&dir);
    dir
}

fn hunt_file() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../../game/hunt.json")
}

fn hunt() -> Hunt {
    let text = std::fs::read_to_string(hunt_file()).unwrap();
    glassworks_net::session::open_hunt(&text).unwrap().0
}

fn free() -> String {
    let socket = UdpSocket::bind("127.0.0.1:0").unwrap();
    socket.local_addr().unwrap().to_string()
}

fn serve(hub: &str, folder: &Path) -> Server {
    let mut command = Command::new(env!("CARGO_BIN_EXE_glassworks-cli"));
    command.arg("serve").arg(hunt_file()).arg(hub).arg(folder);
    Server(command.stdout(Stdio::null()).spawn().unwrap())
}

fn old_server(seed: u8) -> String {
    let socket = UdpSocket::bind("127.0.0.1:0").unwrap();
    let hub = socket.local_addr().unwrap().to_string();
    let key = ed25519_dalek::SigningKey::from_bytes(&[seed; 32]);
    std::thread::spawn(move || {
        let lan = Lan::new(key, &hunt().world, 9, false);
        lan::serve(&socket, lan, Tally::default(), Desk::default(), now_ms)
    });
    hub
}

fn sit(name: &str, dir: &Path, hub: &str) -> Arc<Session> {
    let hunt = Hunt {
        pow: DEFAULT_POW,
        ..hunt()
    };
    let session = Session::start(hunt, "00".repeat(32), name, dir, channel().0).unwrap();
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

fn play(session: &Session) -> Receiver<Value> {
    let (game, heard) = channel();
    session.attach(game);
    heard
}

fn wait(heard: &Receiver<Value>, kind: &str) -> Value {
    loop {
        let message = heard.recv_timeout(Duration::from_secs(20)).expect(kind);
        if message["t"] == kind {
            return message;
        }
    }
}

fn walk(session: &Session, x: f64, time: Duration) {
    let start = Instant::now();
    while start.elapsed() < time {
        session.from_game(&json!({"t": "pos", "at": [x, 0.5, 2.0, 0.25, 0, 1.0], "feed": 50}));
        std::thread::sleep(Duration::from_millis(50));
    }
}

fn x(message: &Value) -> Option<f64> {
    message["at"][0].as_f64()
}

const SHORT: Duration = Duration::from_millis(400);

#[test]
fn a_player_gets_the_own_place_back_after_a_goodbye_and_a_hard_kill_of_the_server() {
    let (state, hub) = (folder("server"), free());
    let server = serve(&hub, &state);
    let (ada, bruno) = (folder("ada"), folder("bruno"));
    let a = sit("Same", &ada, &hub);
    let b = sit("Same", &bruno, &hub);
    let (one, two) = (play(&a), play(&b));
    assert_eq!(
        wait(&one, "place"),
        json!({"t": "place", "at": null, "server": false})
    );
    wait(&two, "place");
    walk(&a, 11.0, SHORT);
    walk(&b, 22.0, SHORT);
    let seen = wait(&two, "peer")["id"].clone();
    a.detach();
    assert_eq!(wait(&two, "left")["id"], seen);
    let own = ada.join(format!("{}.place.json", hunt().world));
    let text = std::fs::read_to_string(&own).unwrap();
    assert_eq!(serde_json::from_str::<Value>(&text).unwrap()["at"][0], 11.0);
    std::fs::write(&own, text.replace("11.0", "99.0")).unwrap();
    walk(&b, 33.0, Duration::from_millis(5_200));
    drop(server);
    b.close();
    a.close();
    let _server = serve(&hub, &state);
    for (name, dir, wanted) in [("Same", &ada, 11.0), ("Same", &bruno, 33.0)] {
        let session = sit(name, dir, &hub);
        let heard = play(&session);
        walk(&session, 77.0, Duration::from_millis(100));
        let message = wait(&heard, "place");
        assert_eq!(
            (x(&message), &message["server"]),
            (Some(wanted), &json!(true))
        );
        assert_eq!(message["at"][3], 0.25);
        session.detach();
        session.close();
    }
}

#[test]
fn without_an_answer_the_own_copy_is_used_after_two_seconds() {
    let (dir, old) = (folder("old"), old_server(21));
    for hub in [old, free(), String::new()] {
        let _ = std::fs::remove_dir_all(&dir);
        let session = sit("Ada", &dir, &hub);
        let heard = play(&session);
        assert_eq!(x(&wait(&heard, "place")), None);
        walk(&session, 44.0, SHORT);
        session.detach();
        session.close();
        let session = sit("Ada", &dir, &hub);
        let heard = play(&session);
        let start = Instant::now();
        let message = wait(&heard, "place");
        let waited = start.elapsed();
        assert!(waited < Duration::from_millis(2_500), "{waited:?}");
        assert_eq!(
            hub.is_empty(),
            waited < Duration::from_secs(1),
            "{waited:?}"
        );
        assert_eq!(
            (x(&message), &message["server"]),
            (Some(44.0), &json!(false))
        );
        session.detach();
        session.close();
    }
}

#[test]
fn a_stranger_gets_no_answer_and_an_old_game_ignores_one() {
    let world = hunt().world;
    let key = ed25519_dalek::SigningKey::from_bytes(&[31; 32]);
    let dir = folder("stranger");
    let hub = free();
    let _server = serve(&hub, &folder("stranger-server"));
    let session = sit("Ada", &dir, &hub);
    let heard = play(&session);
    wait(&heard, "place");
    walk(&session, 55.0, SHORT);
    let to: SocketAddr = hub.parse().unwrap();
    let socket = UdpSocket::bind("127.0.0.1:0").unwrap();
    socket.set_read_timeout(Some(SHORT)).unwrap();
    let ask = Frame::Place { sid: 5, ask: 7 };
    let mut buffer = [0u8; 2048];
    for key in [&key, &player_key(&dir).unwrap()] {
        socket.send_to(&lan::seal(key, &world, &ask), to).unwrap();
        assert!(socket.recv_from(&mut buffer).is_err(), "no answer");
    }

    #[derive(serde::Deserialize)]
    #[serde(tag = "t", rename_all = "lowercase")]
    enum Old {
        Verdict {},
    }
    let answer = Frame::Placed {
        sid: 1,
        ask: 7,
        place: Places::default().before("nobody"),
    };
    let text = serde_json::to_string(&answer).unwrap();
    assert!(serde_json::from_str::<Old>(&text).is_err());
    assert!(matches!(
        serde_json::from_str("{\"t\":\"verdict\"}"),
        Ok(Old::Verdict {})
    ));
}
