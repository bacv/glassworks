use std::path::{Path, PathBuf};

pub const OPENGL: [&str; 2] = ["--rendering-method", "gl_compatibility"];
const FULL: &str = "1";
const SIMPLE: &str = "2";
const STAYS: [u64; 6] = [5, 10, 20, 30, 60, 120];
const STAY: u64 = 30;
const AGAIN: &str = "again";

pub fn data() -> Option<PathBuf> {
    let named = std::env::var_os("XDG_DATA_HOME").filter(|dir| !dir.is_empty());
    let place = if cfg!(target_os = "macos") {
        "Library/Application Support"
    } else {
        ".local/share"
    };
    let home = || std::env::var_os("HOME").map(|dir| Path::new(&dir).join(place));
    named.map(PathBuf::from).or_else(home)
}

pub fn folder(data: &Path) -> PathBuf {
    let engine = if cfg!(target_os = "macos") {
        "Godot"
    } else {
        "godot"
    };
    data.join(engine).join("app_userdata/Glassworks")
}

pub fn opengl(folder: &Path, otherwise: bool) -> bool {
    let text = std::fs::read_to_string(folder.join("settings.cfg")).unwrap_or_default();
    let picked = text.lines().find_map(|line| line.strip_prefix("renderer="));
    match picked.map(str::trim) {
        Some(FULL) => false,
        Some(SIMPLE) => true,
        _ => otherwise,
    }
}

pub fn stay(folder: &Path) -> u64 {
    let text = std::fs::read_to_string(folder.join("settings.cfg")).unwrap_or_default();
    let picked = text.lines().find_map(|line| line.strip_prefix("bubbles="));
    let picked = picked.and_then(|n| n.trim().parse::<usize>().ok());
    picked.map_or(STAY, |n| STAYS[n.min(STAYS.len() - 1)])
}

pub fn again(folder: &Path) -> bool {
    std::fs::remove_file(folder.join(AGAIN)).is_ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_choice_in_the_menu_decides_and_a_restart_is_asked_once() {
        let folder = std::env::temp_dir().join(format!("glassworks-engine-{}", std::process::id()));
        std::fs::create_dir_all(&folder).unwrap();
        assert!(opengl(&folder, true) && !opengl(&folder, false));
        for (value, wanted) in [("0", [true, false]), ("1", [false; 2]), ("2", [true; 2])] {
            let text = format!("[game]\n\nvolume=0.8\nrenderer={value}\nps1=false\n");
            std::fs::write(folder.join("settings.cfg"), text).unwrap();
            assert_eq!([opengl(&folder, true), opengl(&folder, false)], wanted);
        }
        assert_eq!(stay(&folder), 30);
        for (value, wanted) in [("0", 5), ("5", 120), ("9", 120), ("-1", 30)] {
            let text = format!("[game]\n\nbubbles={value}\n");
            std::fs::write(folder.join("settings.cfg"), text).unwrap();
            assert_eq!(stay(&folder), wanted);
        }
        assert!(!again(&folder));
        std::fs::write(folder.join(AGAIN), "").unwrap();
        assert!(again(&folder) && !again(&folder));
        std::fs::remove_dir_all(&folder).unwrap();
    }
}
