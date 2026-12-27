#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -z $(git status --porcelain -- game) ]] || { echo "commit the changes in game/ first"; exit 1; }
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
godot --headless --path game --import > "$out/log" 2>&1
git checkout -q -- game
godot --headless --path game --export-pack game "$out/game.pck" >> "$out/log" 2>&1
git checkout -q -- game
test -s "$out/game.pck"
[[ -z $(git status --porcelain -- game) ]]
sum=$(sha256sum "$out/game.pck" | cut -d' ' -f1)
file=game-${sum:0:12}.pck
mv "$out/game.pck" "$out/$file"
printf '{\n  "tree": "%s",\n  "file": "%s",\n  "sha256": "%s"\n}\n' "$(bash tools/tree.sh game tracked)" "$file" "$sum" > world.json
if command -v nix-store > /dev/null; then nix-store --add-fixed sha256 "$out/$file"; fi
if [[ ${1:-} == upload ]]; then
  repo=bacv/treasure-hunt
  gh release view world -R $repo > /dev/null 2>&1 || gh release create world -R $repo --prerelease --title "World files for the build" --notes "Exported once by tools/pack.sh, so that every system gets the same world. The build fetches them by checksum. To play, take the newest release instead."
  gh release upload world "$out/$file" -R $repo --clobber
fi
cat world.json
