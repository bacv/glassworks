use glassworks_net::pay::Call;
use logos_rust_sdk::LogosModuleSDK;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::sync::{Mutex, MutexGuard, PoisonError};
use std::time::Duration;

const LIMIT: Duration = Duration::from_secs(15);
const START_LIMIT: Duration = Duration::from_secs(15 * 60);

#[derive(Clone, Default, PartialEq)]
pub enum Wake {
    #[default]
    Idle,
    Starting,
    Started,
    Failed(String),
}

static WAKE: Mutex<Wake> = Mutex::new(Wake::Idle);

fn state() -> MutexGuard<'static, Wake> {
    WAKE.lock().unwrap_or_else(PoisonError::into_inner)
}

pub fn caller() -> Call {
    Box::new(|method, args| {
        if *state() == Wake::Starting {
            return Err("the blockchain node is starting".to_owned());
        }
        call(method, &args, LIMIT)
    })
}

fn call(method: &str, args: &Value, limit: Duration) -> Result<Value, String> {
    let node = LogosModuleSDK::new().plugin("blockchain_module");
    node.call_json_with_timeout(method, args, limit)
        .map_err(|error| format!("the blockchain module does not answer: {error}"))
        .and_then(crate::node::opened)
}

fn found(config: &str, store: &Path) -> Option<PathBuf> {
    let named = Path::new(config);
    if !config.is_empty() && named.is_file() {
        return Some(named.to_owned());
    }
    let modules = store.parent()?.parent()?;
    let mut kept: Vec<PathBuf> = std::fs::read_dir(modules.join("blockchain_module"))
        .ok()?
        .flatten()
        .map(|one| one.path().join("user_config.yaml"))
        .filter(|path| path.is_file())
        .collect();
    match kept.len() {
        1 => kept.pop(),
        _ => None,
    }
}

fn plain(why: String) -> String {
    if why.contains("object_unavailable") {
        "The Blockchain module is not loaded. Install Blockchain in Basecamp, or open it once, and try again.".to_owned()
    } else {
        format!("The node did not start: {why}")
    }
}

pub fn wake(config: &str, deployment: &str, store: &Path) -> Result<(), String> {
    let mut now = state();
    if *now == Wake::Starting {
        return Ok(());
    }
    let config = found(config.trim(), store)
        .ok_or("No node is set up yet. Open the Blockchain app once to create one, then start it here.")?;
    *now = Wake::Starting;
    drop(now);
    let args = json!([config.to_string_lossy(), deployment.trim()]);
    std::thread::spawn(move || {
        let result = call("start", &args, START_LIMIT);
        *state() = match result {
            Ok(_) => Wake::Started,
            Err(why) if why.contains("already running") => Wake::Started,
            Err(why) => Wake::Failed(plain(why)),
        };
    });
    Ok(())
}

pub fn woken() -> Wake {
    let mut now = state();
    let seen = now.clone();
    if seen == Wake::Started {
        *now = Wake::Idle;
    }
    seen
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_missing_module_is_said_in_plain_words() {
        let said = plain("call failed: {\"code\":\"object_unavailable\"}".to_owned());
        assert!(said.starts_with("The Blockchain module is not loaded."));
        assert!(plain("bad config".to_owned()).contains("bad config"));
    }

    #[test]
    fn only_a_node_that_is_set_up_is_started() {
        let root = std::env::temp_dir().join(format!("glassworks-wake-{}", std::process::id()));
        let store = root.join("glassworks_core/one");
        let node = root.join("blockchain_module/two");
        std::fs::create_dir_all(&store).unwrap();
        std::fs::create_dir_all(&node).unwrap();
        assert_eq!(found("", &store), None);
        assert_eq!(found("/nowhere/user_config.yaml", &store), None);
        let config = node.join("user_config.yaml");
        std::fs::write(&config, "").unwrap();
        assert_eq!(found("", &store), Some(config.clone()));
        let other = root.join("mine.yaml");
        std::fs::write(&other, "").unwrap();
        assert_eq!(found(other.to_str().unwrap(), &store), Some(other));
        let third = root.join("blockchain_module/three");
        std::fs::create_dir_all(&third).unwrap();
        std::fs::write(third.join("user_config.yaml"), "").unwrap();
        assert_eq!(found("", &store), None);
        std::fs::remove_dir_all(root).unwrap();
    }
}
