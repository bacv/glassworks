use ed25519_dalek::SigningKey;
use glassworks_net::album::{self, Album, Line};
use glassworks_net::reader::Reader;
use glassworks_net::wire;
use serde_json::{json, Value};
use std::process::Command;
use std::time::{Duration, Instant};

fn node(method: &str, args: &Value) -> Result<Value, String> {
    let script = concat!(env!("CARGO_MANIFEST_DIR"), "/../../../tools/chain.sh");
    let words = args
        .as_array()
        .unwrap()
        .iter()
        .map(|a| a.as_str().map_or_else(|| a.to_string(), str::to_owned));
    let out = Command::new(script)
        .args(["call", method])
        .args(words)
        .output()
        .map_err(|e| e.to_string())?;
    let text = String::from_utf8_lossy(&out.stdout).into_owned();
    let line = text.lines().rev().find(|line| line.starts_with('{'));
    let reply: Value = serde_json::from_str(line.ok_or("no reply")?).map_err(|e| e.to_string())?;
    let result = &reply["result"];
    if result["success"] == true {
        Ok(result["value"].clone())
    } else {
        Err(result["error"].as_str().unwrap_or("refused").to_owned())
    }
}

fn key(n: u8) -> SigningKey {
    SigningKey::from_bytes(&[n; 32])
}

fn page(player: u8, feats: &[&str]) -> Vec<u8> {
    let id = wire::public_hex(&key(player));
    let lines: Vec<Line> = feats
        .iter()
        .map(|feat| {
            let seen = wire::sign(&key(50), &album::witness("w", &id, feat, 5, 900, 80));
            Line::new(&key(player), "w", "Gusto", feat, 5, (900, 80, seen))
        })
        .collect();
    album::page(&key(player), "w", &wire::public_hex(&key(50)), &lines)
}

#[test]
#[ignore = "needs a local chain: tools/chain.sh start"]
fn two_pages_land_in_one_channel_and_are_read_back() {
    let mut album = Album::new("w", key(9), &wire::public_hex(&key(50)), 10);
    let info = node("get_cryptarchia_info", &json!([])).unwrap();
    let info: Value = serde_json::from_str(info.as_str().unwrap()).unwrap();
    let from = info["slot"].as_u64().unwrap();
    let mut reader = Reader::new(Box::new(|method, args| node(method, &args)), from, 2);
    let start = Instant::now();
    album.hear(&page(1, &["oops", "clumsy"]));
    let mut fees = Vec::new();
    let mut second = false;
    while album.count() != (3, 0) {
        assert!(start.elapsed() < Duration::from_secs(1_500), "{fees:?}");
        match reader.step() {
            Ok(news) => {
                for one in news {
                    if album.found(&one.text, one.slot) {
                        assert_eq!(one.channel, album.channel());
                        println!("{:>4} s  read back", start.elapsed().as_secs());
                    }
                }
            }
            Err(why) => println!("{:>4} s  {why}", start.elapsed().as_secs()),
        }
        if album.count().0 == 2 && !second {
            second = true;
            album.hear(&page(2, &["oops"]));
        }
        match album.step(&|method, args| reader.ask(method, args)) {
            Ok(Some(fee)) => {
                println!("{:>4} s  posted, fee {fee}", start.elapsed().as_secs());
                fees.push(fee);
            }
            Ok(None) => {}
            Err(why) => println!("{:>4} s  waits: {why}", start.elapsed().as_secs()),
        }
        std::thread::sleep(Duration::from_secs(4));
    }
    assert_eq!(fees.len(), 2);
    let state = reader
        .ask("get_channel_state", json!([album.channel()]))
        .unwrap();
    println!("{state}");
    assert_eq!(state["accredited_keys"].as_array().map(Vec::len), Some(1));
}
