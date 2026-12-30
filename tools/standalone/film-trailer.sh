#!/bin/bash
set -u

BASE=${GLASSWORKS_BASE:-https://github.com/bacv/glassworks/releases/download/standalone}
FIRST="roofs paint node puzzles sofa edge sea book windows leap sheets bottles rise"
TALKS="loop trust secret edgecase review strangers glass terminal wall rays tall kiln corner"
MORE="beams meadow bell swarm chase gap slide cat printer wizard wires cart tunnel arcade beam"
ALL="$TALKS $FIRST $MORE"
REVISION=3
CHANGED=""

usage() {
  echo "talks        conversations sun rays and hidden rooms, 13 scenes (the default)"
  echo "first        the 13 trailer scenes"
  echo "more         15 extra scenes"
  echo "everything   all 41"
  echo "or names of scenes: $ALL"
  echo "SIZE=2560x1440 FPS=60 in front of bash changes size and pictures per second"
}

revision() {
  local one
  for one in $CHANGED; do
    [ "${one%:*}" = "$1" ] && { echo "${one#*:}"; return; }
  done
  echo $REVISION
}

film() {
  SIZE=${SIZE:-1920x1080}
  FPS=${FPS:-30}
  MODE=${MODE:---rendering-method forward_plus}
  OUT=${OUT:-"$HOME/Movies/Glassworks trailer"}
  if [ "$(uname -s)" = Darwin ]; then
    APP=${APP:-"$HOME/Library/Application Support/glassworks-app"}
  else
    APP=${APP:-"${XDG_DATA_HOME:-$HOME/.local/share}/glassworks-app"}
  fi
  case "${1:-talks}" in
    talks) shots=$TALKS; name=talks ;;
    first) shots=$FIRST; name=trailer ;;
    more) shots=$MORE; name=more-scenes ;;
    everything) shots=$ALL; name=all-scenes ;;
    help | -h | --help) usage; exit 0 ;;
    *) shots=$*; name=some-scenes ;;
  esac
  for s in $shots; do
    case " $ALL " in *" $s "*) ;; *) echo "There is no scene called $s."; usage; exit 1 ;; esac
  done

  if launcher=$(curl -fsSL --retry 2 "$BASE/glassworks.sh"); then
    printf '%s\n' "$launcher" | GLASSWORKS_UPDATE=only sh || exit 1
  else
    echo "No connection. Using the version you have."
  fi
  [ -d "$APP/game/engine" ] || { echo "The game is not installed yet."; exit 1; }

  work="$OUT/scenes $SIZE $FPS"
  mkdir -p "$work"
  engine="$work/engine"
  rm -rf "$engine"
  cp -Rc "$APP/game/engine" "$engine" 2> /dev/null || { rm -rf "$engine"; cp -R "$APP/game/engine" "$engine"; }
  trap 'rm -rf "$engine"' EXIT
  trap 'exit 130' INT TERM
  bin="$engine/Godot.app/Contents/MacOS/godot"
  [ -x "$bin" ] || bin="$engine/godot"
  cat > "$(dirname "$bin")/override.cfg" << CFG
[display]
window/size/viewport_width=${SIZE%x*}
window/size/viewport_height=${SIZE#*x}
window/size/mode=0
[editor]
movie_writer/video_quality=0.95
CFG
  command -v caffeinate > /dev/null && { caffeinate -dis -w $$ & }

  for s in $shots; do
    want=$(revision "$s")
    if [ -f "$work/$s.done" ] && [ "$(cat "$work/$s.revision" 2> /dev/null || echo 1)" = "$want" ]; then
      echo "$s: already filmed"
      continue
    fi
    rm -f "$work/$s.done" "$work/$s.mp4" "$work/$s.avi"
    run=trailer
    case " $MORE " in *" $s "*) run=footage ;; esac
    case " $TALKS " in *" $s "*) run=whispers ;; esac
    echo "$s: filming. Please leave the game window visible."
    (cd "$(dirname "$bin")" && "$bin" $MODE --write-movie "$work/$s.avi" --fixed-fps "$FPS" --disable-vsync -- --quality=high --best=1 --run=$run --only="$s") > "$work/$s.log" 2>&1 < /dev/null
    code=$?
    start=$(sed -n "s/^FILM $s starts //p" "$work/$s.log" | tail -1)
    if [ $code != 0 ] || [ -z "$start" ] || [ ! -s "$work/$s.avi" ]; then
      echo "$s: failed (code $code). Please send this file: $work/$s.log"
      exit 1
    fi
    echo "$want" > "$work/$s.revision"
    echo "$start" > "$work/$s.done"
  done

  if ! command -v ffmpeg > /dev/null; then
    echo "All scenes are filmed. Joining them needs ffmpeg: brew install ffmpeg"
    echo "Then run the same command again. It keeps the scenes."
    exit 0
  fi

  rm -f "$work/list.txt"
  for s in $shots; do
    if [ ! -s "$work/$s.mp4" ]; then
      start=$(cat "$work/$s.done")
      ffmpeg -v error -y -i "$work/$s.avi" -vf "trim=start_frame=$start,setpts=PTS-STARTPTS" -af "atrim=start=$(awk "BEGIN { print $start / $FPS }"),asetpts=PTS-STARTPTS" -c:v libx264 -crf 16 -preset slow -pix_fmt yuv420p -c:a aac -b:a 192k "$work/part.mp4" < /dev/null || { echo "$s: could not be converted"; exit 1; }
      mv "$work/part.mp4" "$work/$s.mp4"
    fi
    echo "file '$s.mp4'" >> "$work/list.txt"
  done
  result="$OUT/glassworks-$name-$SIZE.mp4"
  ffmpeg -v error -y -f concat -safe 0 -i "$work/list.txt" -c copy -movflags +faststart "$result" < /dev/null || exit 1
  echo "Done: $result"
  echo "Each scene as its own file: $work"
  command -v open > /dev/null && open -R "$result"
  exit 0
}

film "$@"
