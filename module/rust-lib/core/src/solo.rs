use glassworks_net::engine;
use glassworks_net::game::Game;
use glassworks_net::lan;
use glassworks_net::session::{self, Session};
use std::path::Path;
use std::process::Command;
use std::time::{Duration, Instant};

type Failure = Box<dyn std::error::Error>;

const SERVER: &str = "glassworks.voo.fm";
const ENGINE: &str = if cfg!(target_os = "macos") {
    "engine/Godot.app/Contents/MacOS/godot"
} else {
    "engine/godot"
};
const EARLY: Duration = Duration::from_secs(30);
const USAGE: &str =
    "usage: glassworks [--server=<name or address, with :port if needed>] [--fresh] [--x11] [--vulkan | --opengl] [game option]...";

fn first_settings(data: &Path) -> std::io::Result<()> {
    let folder = engine::folder(data);
    let file = folder.join("settings.cfg");
    if file.exists() {
        return Ok(());
    }
    std::fs::create_dir_all(&folder)?;
    let level = u8::from(cfg!(target_arch = "x86_64"));
    std::fs::write(file, format!("[game]\n\ngraphics={level}\nspeech=false\n"))
}

fn command(here: &Path, args: &[String], opengl: bool) -> Command {
    let has = |word: &str| args.iter().any(|one| one == word);
    let mut command = Command::new(here.join(ENGINE));
    if opengl {
        command.args(engine::OPENGL);
    }
    let wayland = std::env::var_os("WAYLAND_DISPLAY").is_some_and(|name| !name.is_empty());
    if wayland && !has("--x11") {
        command.args(["--display-driver", "wayland"]);
    }
    command.arg("--");
    let own = |one: &&String| {
        one.starts_with("--server=")
            || ["--x11", "--fresh", "--vulkan", "--opengl"].contains(&one.as_str())
    };
    command.args(args.iter().filter(|one| !own(one)));
    command
}

fn main() -> Result<(), Failure> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.iter().any(|one| one == "--help") {
        println!("{USAGE}");
        return Ok(());
    }
    let named = args.iter().find_map(|one| one.strip_prefix("--server="));
    let server = named.unwrap_or(SERVER);
    lan::addresses(server)?;
    let here = std::env::current_exe()?.canonicalize()?;
    let here = here.parent().ok_or("no folder")?;
    let hunt = std::fs::read_to_string(here.join("hunt.json"))?;
    let prizes = session::open_prizes(&hunt);
    let (hunt, organiser) =
        session::open_hunt(&hunt).ok_or("the hunt file is not signed by its organiser")?;
    let data = engine::data().ok_or("HOME is not set")?;
    first_settings(&data)?;
    let fresh = args.iter().any(|one| one == "--fresh");
    let store = data.join(if fresh {
        "glassworks-fresh"
    } else {
        "glassworks"
    });
    if fresh && store.exists() {
        std::fs::remove_dir_all(&store)?;
    }
    let (network, packets) = std::sync::mpsc::channel();
    std::thread::spawn(move || packets.into_iter().for_each(drop));
    let session = Session::start(hunt, organiser, "Guest", &store, network)?;
    session.link("server only");
    session.alone();
    session.prizes(prizes);
    let mut near = lan::Config::from_env().ok_or("GLASSWORKS_LAN is off")?;
    near.hello.clear();
    session.nearby(near)?;
    session.dial(server);
    println!("Glassworks, server {server}");
    let folder = engine::folder(&data);
    let has = |word: &str| args.iter().any(|one| one == word);
    let mut forced = match (has("--opengl"), has("--vulkan")) {
        (true, _) => Some(true),
        (_, true) => Some(false),
        _ => None,
    };
    engine::again(&folder);
    let good = loop {
        let opengl = forced.unwrap_or_else(|| engine::opengl(&folder, cfg!(target_os = "linux")));
        let begun = Instant::now();
        let mut game = Game::launch(command(here, &args, opengl), session.clone())?;
        let good = loop {
            if let Some(good) = game.exit() {
                break good;
            }
            std::thread::sleep(Duration::from_millis(200));
        };
        if engine::again(&folder) {
            forced = None;
        } else if !good && !opengl && begun.elapsed() < EARLY {
            println!("The full renderer does not work here. Starting with OpenGL.");
            forced = Some(true);
        } else {
            break good;
        }
    };
    println!("{}", session.summary());
    session.close();
    if good {
        Ok(())
    } else {
        Err("the game ended with an error".into())
    }
}
