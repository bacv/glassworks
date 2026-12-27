use std::fs;
use std::io::Result;
use std::os::unix::fs::symlink;
use std::path::{Path, PathBuf};

const MAC: &str = "Godot.app";

fn place(from: &Path, to: &Path) -> Result<()> {
    if from.is_dir() {
        fs::create_dir_all(to)?;
        for one in fs::read_dir(from)? {
            let one = one?;
            place(&one.path(), &to.join(one.file_name()))?;
        }
        return Ok(());
    }
    fs::hard_link(from, to).or_else(|_| fs::copy(from, to).map(|_| ()))
}

pub fn set(game: &Path, pack: &Path, folder: &Path) -> Result<PathBuf> {
    let mac = game.join(MAC).is_dir();
    if folder.exists() {
        fs::remove_dir_all(folder)?;
    }
    fs::create_dir_all(folder)?;
    let name = if mac { MAC } else { "godot" };
    place(&game.join(name), &folder.join(name))?;
    let (engine, beside) = if mac {
        let inside = folder.join(MAC).join("Contents");
        (
            inside.join("MacOS/godot"),
            inside.join("Resources/godot.pck"),
        )
    } else {
        (folder.join("godot"), folder.join("godot.pck"))
    };
    symlink(fs::canonicalize(pack)?, beside)?;
    Ok(engine)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_engine_finds_the_world_beside_it() {
        let root = std::env::temp_dir().join(format!("glassworks-stage-{}", std::process::id()));
        for (kind, engine, world) in [
            ("linux", "godot", "godot.pck"),
            (
                "mac",
                "Godot.app/Contents/MacOS/godot",
                "Godot.app/Contents/Resources/godot.pck",
            ),
        ] {
            let game = root.join(kind);
            let source = game.join(engine);
            fs::create_dir_all(source.parent().unwrap()).unwrap();
            fs::create_dir_all(game.join(world).parent().unwrap()).unwrap();
            fs::write(&source, "engine").unwrap();
            let pack = root.join("game.pck");
            fs::write(&pack, kind).unwrap();
            let folder = root.join("run").join(kind);
            for _ in 0..2 {
                assert_eq!(set(&game, &pack, &folder).unwrap(), folder.join(engine));
            }
            assert_eq!(fs::read_to_string(folder.join(engine)).unwrap(), "engine");
            assert_eq!(fs::read_to_string(folder.join(world)).unwrap(), kind);
            assert!(!game.join(world).exists());
        }
        fs::remove_dir_all(root).unwrap();
    }
}
