use glassworks_net::desk::Desk;
use glassworks_net::hunt::{Hunt, DEFAULT_POW};
use glassworks_net::lan::{self, Lan};
use glassworks_net::session::{now_ms, Session};
use glassworks_net::tally::Tally;
use serde_json::{json, Value};
use std::sync::atomic::{AtomicI64, Ordering};
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

static APART: AtomicI64 = AtomicI64::new(0);

fn server_time() -> u64 {
    let own = SystemTime::now().duration_since(UNIX_EPOCH).unwrap();
    (own.as_millis() as u64).saturating_add_signed(APART.load(Ordering::Relaxed))
}

fn join(name: &str, hub: &str) -> (Arc<Session>, Receiver<Value>) {
    let hunt = Hunt {
        world: "w".into(),
        seed: "s".into(),
        pow: DEFAULT_POW,
        treasure: "00".repeat(32),
        hints: vec![],
    };
    let dir = std::env::temp_dir().join(format!("glassworks-clock-{}-{name}", server_time()));
    let session = Session::start(hunt, "00".repeat(32), name, &dir, channel().0).unwrap();
    session.alone();
    let bind = ([127, 0, 0, 1], 0).into();
    let config = lan::Config {
        bind,
        span: 1,
        hello: vec![],
        loopback: false,
    };
    session.nearby(config).unwrap();
    session.dial(hub);
    let (game, heard) = channel();
    session.attach(game);
    (session, heard)
}

#[test]
fn players_with_a_wrong_clock_follow_the_server_and_see_each_other() {
    for minutes in [123, -123] {
        APART.store(minutes * 60_000, Ordering::Relaxed);
        meet();
    }
}

fn meet() {
    let socket = std::net::UdpSocket::bind("127.0.0.1:0").unwrap();
    let hub = format!("127.0.0.1:{}", socket.local_addr().unwrap().port());
    std::thread::spawn(move || {
        let key = ed25519_dalek::SigningKey::from_bytes(&[8; 32]);
        let lan = Lan::new(key, "w", 9, false);
        lan::serve(&socket, lan, Tally::default(), Desk::default(), server_time)
    });
    let ((a, _own), (b, heard)) = (join("Ada", &hub), join("Bruno", &hub));
    let start = Instant::now();
    let mut seen = 0;
    while seen < 20 && start.elapsed() < Duration::from_secs(20) {
        let x = start.elapsed().as_secs_f32();
        for one in [&a, &b] {
            one.from_game(&json!({"t": "pos", "at": [x, 0.0, 0.0, 0.0, 0, 1.0], "feed": 50}));
        }
        let fixed = now_ms().abs_diff(server_time()) < 2_000;
        let news = heard.try_iter().filter(|one| one["t"] == "peer").count();
        seen += if fixed { news } else { 0 };
        std::thread::sleep(Duration::from_millis(50));
    }
    assert!(now_ms().abs_diff(server_time()) < 2_000);
    assert!(seen >= 20, "{seen}");
    println!("seen after {:?}", start.elapsed());
    a.close();
    b.close();
}
