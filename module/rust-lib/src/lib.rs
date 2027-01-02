mod chain;
mod node;
mod stage;

use ed25519_dalek::SigningKey;
use glassworks_net::feats::Feats;
use glassworks_net::game::Game;
use glassworks_net::judge::DEPTH;
use glassworks_net::session::{self, Packet, Session};
use glassworks_net::watch::Watch;
use glassworks_net::{engine, lan, live, wire};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;

pub trait GlassworksCoreModule: Send + 'static {
    fn launch(&mut self) -> String;
    fn status(&mut self) -> String;
    fn quit(&mut self) -> bool;
    fn dial(&mut self, address: String) -> String;
    fn live(&mut self, since: u64) -> String;
    fn judge(&mut self, folder: String) -> String;
    fn wake(&mut self, config: String, deployment: String) -> String;
    fn on_context_ready(&mut self, _context: &RustModuleContext) {}
}

include!(concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/generated/provider_gen.rs"
));

const SERVER: &str = "glassworks.voo.fm";

#[derive(Default)]
struct GlassworksCore {
    address: Option<String>,
    session: Option<Arc<Session>>,
    packets: Option<Receiver<Packet>>,
    game: Option<Game>,
    watch: Option<Arc<Watch>>,
    me: Option<String>,
}

fn shared(module: &Path) -> PathBuf {
    [
        module.join("assets/lidl/game"),
        module.join("../share/logos/game"),
    ]
    .into_iter()
    .find(|dir| dir.join("game.pck").is_file())
    .unwrap_or_else(|| module.join("game"))
}

fn command(module: &Path, store: &Path) -> Result<Command, String> {
    let pack = shared(module).join("game.pck");
    let engine = stage::set(&module.join("game"), &pack, &store.join("engine"))
        .map_err(|e| format!("cannot prepare the game: {e}"))?;
    let mut command = Command::new(engine);
    command
        .env_remove("LD_LIBRARY_PATH")
        .env_remove("LD_PRELOAD");
    if let Some(path) = std::env::var_os("GLASSWORKS_LIBRARY_PATH") {
        command.env("LD_LIBRARY_PATH", path);
    }
    let folder = engine::data().map(|data| engine::folder(&data));
    if folder.is_some_and(|folder| engine::opengl(&folder, false)) {
        command.args(engine::OPENGL);
    }
    command.arg("--");
    if let Ok(extra) = std::env::var("GLASSWORKS_GAME_ARGS") {
        command.args(extra.split_whitespace());
    }
    Ok(command)
}

fn secret(path: &Path) -> Result<String, String> {
    use std::os::unix::fs::PermissionsExt;
    let explain = |why: &dyn std::fmt::Display| format!("{}: {why}", path.display());
    let mode = std::fs::metadata(path).map_err(|e| explain(&e))?.permissions().mode();
    if mode & 0o077 != 0 {
        return Err(explain(&"other users can read this secret, use chmod 600"));
    }
    std::fs::read_to_string(path).map_err(|e| explain(&e))
}

fn referee(session: &Arc<Session>, folder: &Path) -> Result<(), String> {
    let answer = serde_json::from_str(&secret(&folder.join("answer.json"))?)
        .map_err(|e| format!("answer.json: {e}"))?;
    let key = hex::decode(secret(&folder.join("organiser"))?.trim())
        .ok()
        .and_then(|bytes| <[u8; 32]>::try_from(bytes).ok())
        .ok_or("organiser: expected 32 bytes of hex")?;
    let text = std::fs::read_to_string(folder.join("judge.json")).unwrap_or_default();
    let setup: serde_json::Value = serde_json::from_str(&text).unwrap_or_default();
    let from = setup["from_slot"].as_u64().ok_or("judge.json: from_slot is missing")?;
    let depth = setup["depth"].as_u64().map_or(DEPTH, |depth| depth as usize);
    let album = setup["album"]["server"].as_str().map(|server| {
        let per_day = setup["album"]["per_day"].as_u64().unwrap_or(50);
        (server.to_owned(), per_day as usize)
    });
    let more = folder.join("prizes.json");
    let others = if more.exists() {
        serde_json::from_str(&secret(&more)?).map_err(|e| format!("prizes.json: {e}"))?
    } else {
        Vec::new()
    };
    session.judge_with(answer, others, SigningKey::from_bytes(&key), chain::caller(), from, depth, album)
}

impl GlassworksCore {
    fn try_watch(&mut self) -> Result<Arc<Watch>, String> {
        if let Some(watch) = &self.watch {
            return Ok(Arc::clone(watch));
        }
        let context = context().ok_or("the module has no context yet")?;
        let file = Path::new(&context.module_path).join("game/hunt.json");
        let text = std::fs::read_to_string(&file).map_err(|e| format!("{}: {e}", file.display()))?;
        let (hunt, organiser) = session::open_hunt(&text).ok_or("the hunt is not signed")?;
        let setup: serde_json::Value = serde_json::from_str(&text).unwrap_or_default();
        let from = setup["from_slot"].as_u64().unwrap_or(0);
        let watch = Watch::start(hunt, organiser, session::open_prizes(&text), chain::caller(), from).map_err(|e| e.to_string())?;
        self.watch = Some(Arc::clone(&watch));
        Ok(watch)
    }

    fn me(&mut self) -> Option<&str> {
        if self.me.is_none() {
            let store = PathBuf::from(context()?.instance_persistence_path);
            if store.join("player.key").exists() {
                let key = session::player_key(&store).ok()?;
                self.me = Some(wire::public_hex(&key));
            }
        }
        self.me.as_deref()
    }

    fn try_judge(&mut self, folder: &str) -> Result<(), String> {
        let session = self.online()?;
        referee(&session, Path::new(folder.trim()))?;
        let context = context().ok_or("the module has no context yet")?;
        let file = Path::new(&context.instance_persistence_path).join("judge.txt");
        std::fs::write(file, folder.trim()).map_err(|e| format!("cannot save the folder: {e}"))
    }

    fn address(&mut self) -> String {
        if let Some(address) = &self.address {
            return address.clone();
        }
        let Some(context) = context() else {
            return SERVER.to_owned();
        };
        let file = Path::new(&context.instance_persistence_path).join("server.txt");
        let saved = std::fs::read_to_string(file).map(|text| text.trim().to_owned());
        let address = saved.unwrap_or_else(|_| SERVER.to_owned());
        self.address = Some(address.clone());
        address
    }

    fn try_dial(&mut self, address: &str) -> Result<(), String> {
        let address = address.trim();
        lan::addresses(address).map_err(|one| format!("\"{one}\" is not an address"))?;
        if self.address() == address {
            return Ok(());
        }
        let context = context().ok_or("the module has no context yet")?;
        let folder = Path::new(&context.instance_persistence_path);
        std::fs::create_dir_all(folder)
            .and_then(|()| std::fs::write(folder.join("server.txt"), address))
            .map_err(|e| format!("cannot save the address: {e}"))?;
        self.address = Some(address.to_owned());
        if let Some(session) = &self.session {
            session.dial(address);
        }
        Ok(())
    }

    fn session(&mut self) -> Result<Arc<Session>, String> {
        if let Some(session) = &self.session {
            return Ok(Arc::clone(session));
        }
        let context = context().ok_or("the module has no context yet")?;
        let file = Path::new(&context.module_path).join("game/hunt.json");
        let text = std::fs::read_to_string(&file).map_err(|e| format!("{}: {e}", file.display()))?;
        let (hunt, organiser) =
            session::open_hunt(&text).ok_or("the hunt is not signed by its organiser")?;
        let (network, packets) = channel();
        let store = Path::new(&context.instance_persistence_path);
        Session::adopt(store, "treasure_hunt")
            .map_err(|e| format!("cannot take over the earlier save: {e}"))?;
        let session = Session::start(hunt, organiser, "Explorer", store, network)
            .map_err(|e| format!("cannot open the save folder: {e}"))?;
        session.prizes(session::open_prizes(&text));
        session
            .pay_with(chain::caller())
            .map_err(|e| format!("cannot read the payments: {e}"))?;
        if let Some(Err(error)) = lan::Config::from_env().map(|config| session.nearby(config)) {
            eprintln!("glassworks_core: no local network path: {error}");
        }
        if std::env::var_os("GLASSWORKS_FRIENDS").is_none() {
            session.dial(&self.address());
        }
        self.packets = Some(packets);
        self.session = Some(Arc::clone(&session));
        Ok(session)
    }

    fn online(&mut self) -> Result<Arc<Session>, String> {
        let session = self.session()?;
        let context = context().ok_or("the module has no context yet")?;
        let Some(packets) = self.packets.take() else {
            return Ok(session);
        };
        let store = Path::new(&context.instance_persistence_path);
        if let Ok(folder) = std::fs::read_to_string(store.join("judge.txt")) {
            if let Err(error) = referee(&session, Path::new(folder.trim())) {
                eprintln!("glassworks_core: cannot judge: {error}");
            }
        }
        let joined = Arc::clone(&session);
        std::thread::spawn(move || {
            if let Err(error) = node::connect(&joined, packets) {
                joined.link(&format!("offline: {error}"));
            }
        });
        Ok(session)
    }

    fn try_launch(&mut self) -> Result<&'static str, String> {
        if self.game.as_mut().is_some_and(|game| game.exit().is_none()) {
            return Ok("already running");
        }
        let session = self.online()?;
        let context = context().ok_or("the module has no context yet")?;
        let module = Path::new(&context.module_path);
        self.game = Some(
            Game::launch(command(module, Path::new(&context.instance_persistence_path))?, session)
                .map_err(|e| format!("cannot start the game: {e}"))?,
        );
        Ok("started")
    }
}

impl GlassworksCoreModule for GlassworksCore {
    fn launch(&mut self) -> String {
        match self.try_launch() {
            Ok(state) => state.to_owned(),
            Err(error) => error,
        }
    }

    fn status(&mut self) -> String {
        let game = match self.game.as_mut() {
            None => "not started".to_owned(),
            Some(game) => match (game.exit(), game.adapter()) {
                (Some(_), _) => "closed".to_owned(),
                (None, Some(adapter)) => format!("running on {adapter}"),
                (None, None) => "starting".to_owned(),
            },
        };
        let hunt = self.session.as_ref().filter(|_| self.packets.is_none());
        let hunt = hunt.map(|s| s.summary());
        let feats = match (&self.session, context()) {
            (Some(session), _) => session.feats(),
            (None, Some(context)) => {
                Feats::open(Path::new(&context.instance_persistence_path)).view()
            }
            _ => serde_json::Value::Null,
        };
        let woken = chain::woken();
        if woken == chain::Wake::Started {
            self.watch = None;
        }
        let mut chain = match self.try_watch() {
            Ok(watch) => watch.view(self.me()),
            Err(why) => serde_json::json!({"node": "missing", "why": why}),
        };
        match woken {
            chain::Wake::Starting => chain["node"] = "starting".into(),
            chain::Wake::Failed(why) => chain["trouble"] = why.into(),
            _ => {}
        }
        serde_json::json!({"game": game, "hunt": hunt, "address": self.address(), "feats": feats, "chain": chain})
            .to_string()
    }

    fn quit(&mut self) -> bool {
        self.game.take().is_some()
    }

    fn dial(&mut self, address: String) -> String {
        self.try_dial(&address).err().unwrap_or_default()
    }

    fn live(&mut self, since: u64) -> String {
        let folder = engine::data().map(|data| engine::folder(&data));
        let stay = engine::stay(&folder.unwrap_or_default());
        match self.session() {
            Ok(session) => session.live(since, stay),
            Err(_) => live::nobody(session::now_ms(), stay),
        }
        .to_string()
    }

    fn judge(&mut self, folder: String) -> String {
        self.try_judge(&folder).err().unwrap_or_else(|| "judging".to_owned())
    }

    fn wake(&mut self, config: String, deployment: String) -> String {
        let Some(context) = context() else {
            return "the module has no context yet".to_owned();
        };
        let store = Path::new(&context.instance_persistence_path);
        chain::wake(&config, &deployment, store).err().unwrap_or_default()
    }
}

#[no_mangle]
pub extern "Rust" fn logos_module_install() {
    install::<GlassworksCore>();
}
