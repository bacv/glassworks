#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=${1:?usage: tools/standalone/build.sh <empty folder>}
core=module/rust-lib/core/Cargo.toml
target=${CARGO_TARGET_DIR:-module/rust-lib/core/target}
world=https://github.com/bacv/glassworks/releases/download/world
read -r file sum < <(python3 -c 'import json; w = json.load(open("world.json")); print(w["file"], w["sha256"])')
[[ $(bash tools/tree.sh game tracked) == $(python3 -c 'import json; print(json.load(open("world.json"))["tree"])') ]] || { echo "game/ has changed since world.json was written: run tools/pack.sh"; exit 1; }
mkdir -p "$out/parts"
export RUSTFLAGS="--remap-path-prefix=$HOME=/build"
get() {
  [[ -f $out/parts/$1 ]] || curl -fsSL -o "$out/parts/$1" "$world/$1"
  echo "$2  $out/parts/$1" | sha256sum -c --quiet
}
engine_sum() { grep "file = \"$1\"" flake.nix | sed -E 's/.*sha256 = "([0-9a-f]+)".*/\1/'; }
get "$file" "$sum"
for one in linux-x86_64:x86_64-unknown-linux-musl:linux_release.x86_64 linux-arm64:aarch64-unknown-linux-musl:linux_release.arm64 macos-arm64:aarch64-apple-darwin:macos_release.arm64; do
  IFS=: read -r name triple engine <<< "$one"
  cargo zigbuild --release --target "$triple" --manifest-path $core --bin glassworks
  get "godot-4.8-stable-$engine" "$(engine_sum "$engine")"
  to=$out/$name/glassworks
  mkdir -p "$to/engine"
  cp "$target/$triple/release/glassworks" game/hunt.json "$to/"
  cp tools/standalone/README.txt app/src/icons/icon.png "$to/"
  if [[ $name == macos-* ]]; then
    app=$to/engine/Godot.app/Contents
    mkdir -p "$app/MacOS" "$app/Resources"
    cp "$out/parts/godot-4.8-stable-$engine" "$app/MacOS/godot"
    cp tools/mac/Info.plist "$app/"
    cp tools/mac/icon.icns "$app/Resources/"
    ln "$out/parts/$file" "$app/Resources/godot.pck"
    chmod 755 "$app/MacOS/godot"
  else
    cp "$out/parts/godot-4.8-stable-$engine" "$to/engine/godot"
    ln "$out/parts/$file" "$to/engine/godot.pck"
    chmod 755 "$to/engine/godot"
  fi
  chmod 644 "$out/parts/$file"
  tar --owner=0 --group=0 --hard-dereference -C "$out/$name" -czf "$out/glassworks-$name.tar.gz" glassworks
  rm -rf "${out:?}/$name"
done
cp tools/standalone/glassworks.sh tools/standalone/film-trailer.sh "$out/"
(cd "$out" && sha256sum glassworks-*.tar.gz glassworks.sh film-trailer.sh > SHA256SUMS && cat SHA256SUMS)
