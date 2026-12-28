use glassworks_net::game::Game;
use glassworks_net::lan;
use glassworks_net::session::{self, Session};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::Duration;

type Failure = Box<dyn std::error::Error>;

const SERVER: &str = "glassworks.voo.fm";
const ENGINE: &str = if cfg!(target_os = "macos") {
    "engine/Godot.app/Contents/MacOS/godot"
} else {
    "engine/godot"
};
const USAGE: &str =
    "usage: glassworks [--server=<name or address, with :port if needed>] [--x11] [--vulkan] [game option]...";

fn data() -> Result<PathBuf, Failure> {
    let named = std::env::var_os("XDG_DATA_HOME").filter(|dir| !dir.is_empty());
    let place = if cfg!(target_os = "macos") {
        "Library/Application Support"
    } else {
        ".local/share"
    };
    let home = || std::env::var_os("HOME").map(|dir| Path::new(&dir).join(place));
    Ok(named
        .map(PathBuf::from)
        .or_else(home)
        .ok_or("HOME is not set")?)
}

fn first_settings(data: &Path) -> std::io::Result<()> {
    let engine = if cfg!(target_os = "macos") {
        "Godot"
    } else {
        "godot"
    };
    let folder = data.join(engine).join("app_userdata/Glassworks");
    let file = folder.join("settings.cfg");
    if file.exists() {
        return Ok(());
    }
    std::fs::create_dir_all(&folder)?;
    let level = u8::from(cfg!(target_arch = "x86_64"));
    std::fs::write(file, format!("[game]\n\ngraphics={level}\nspeech=false\n"))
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
    let (hunt, organiser) =
        session::open_hunt(&hunt).ok_or("the hunt file is not signed by its organiser")?;
    let data = data()?;
    first_settings(&data)?;
    let (network, packets) = std::sync::mpsc::channel();
    std::thread::spawn(move || packets.into_iter().for_each(drop));
    let session = Session::start(hunt, organiser, "Guest", &data.join("glassworks"), network)?;
    session.link("server only");
    let mut near = lan::Config::from_env().ok_or("GLASSWORKS_LAN is off")?;
    near.hello.clear();
    session.nearby(near)?;
    session.dial(server);
    println!("Glassworks, server {server}");
    let mut command = Command::new(here.join(ENGINE));
    if !args.iter().any(|one| one == "--vulkan") {
        command.args(["--rendering-method", "gl_compatibility"]);
    }
    let wayland = std::env::var_os("WAYLAND_DISPLAY").is_some_and(|name| !name.is_empty());
    if wayland && !args.iter().any(|one| one == "--x11") {
        command.args(["--display-driver", "wayland"]);
    }
    command.arg("--");
    let own = |one: &&String| one.starts_with("--server=") || *one == "--x11" || *one == "--vulkan";
    command.args(args.iter().filter(|one| !own(one)));
    let mut game = Game::launch(command, session.clone())?;
    let good = loop {
        if let Some(good) = game.exit() {
            break good;
        }
        std::thread::sleep(Duration::from_millis(200));
    };
    println!("{}", session.summary());
    session.close();
    if good {
        Ok(())
    } else {
        Err("the game ended with an error".into())
    }
}
