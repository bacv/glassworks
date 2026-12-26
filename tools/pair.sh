#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
target=${CARGO_TARGET_DIR:-$PWD/.work/target}
local=$target/debug/glassworks-local
[[ -x $local ]] || cargo build --manifest-path module/rust-lib/core/Cargo.toml --bins
work=$(mktemp -d "${TMPDIR:-/tmp}/pair.XXXXXX")
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$work"' EXIT
export GLASSWORKS_LAN=loopback
play() {
  XDG_DATA_HOME=$work/$1-data "$local" game/hunt.json "$work/$1" "$1" - \
    godot --headless --path game --audio-driver Dummy --max-fps 60 -- --quality=low --run=pair --role="$1" > "$work/$1.log" 2>&1
}
play early &
sleep "${LATER:-10}"
play late &
wait || true
grep -hE "^(PASS|FAIL|PAIR)|SCRIPT ERROR" "$work/early.log" "$work/late.log"
grep -q "^PAIR early OK" "$work/early.log" && grep -q "^PAIR late OK" "$work/late.log"
