#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -z "${DISPLAY:-}" ]; then
  echo "needs a display (Xvfb works)" >&2
  exit 1
fi
out=$PWD/app/src/qml/map
sheet=$PWD/.work/map
rm -rf "$out" "$sheet"
mkdir -p "$out" "$sheet"
godot --headless --path game --import > /dev/null 2>&1
godot --path game --rendering-method gl_compatibility --audio-driver Dummy --resolution 320x200 --script ../tools/map.gd -- --run=map --quality=high --out="$out" --sheet="$sheet"
inputs=()
chain=
joined=
i=0
for image in "$sheet"/*.png; do
  inputs+=(-i "$image")
  chain+="[$i:v]scale=480:480:force_original_aspect_ratio=decrease,pad=480:480:-1:-1,setsar=1[v$i];"
  joined+="[v$i]"
  i=$((i + 1))
done
ffmpeg -v error -y "${inputs[@]}" -filter_complex "$chain${joined}concat=n=$i:v=1:a=0,tile=5x$(((i + 4) / 5))" -frames:v 1 "$sheet/sheet.jpg"
echo "$(du -cb "$out"/* | tail -1 | cut -f1) bytes in $out, contact sheet in $sheet/sheet.jpg"
