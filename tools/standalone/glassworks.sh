#!/bin/sh
set -eu

base=${GLASSWORKS_BASE:-https://github.com/bacv/glassworks/releases/download/standalone}
quiet="-fsSL --retry 2 --connect-timeout 8"

say() {
  echo "Glassworks: $*"
  [ -t 1 ] && return 0
  case $system in
    macos) osascript -e "display notification \"$*\" with title \"Glassworks\"" > /dev/null 2>&1 || true ;;
    *) command -v notify-send > /dev/null 2>&1 && notify-send Glassworks "$*" || true ;;
  esac
}

stop() {
  say "$*"
  exit 1
}

sum() {
  if command -v sha256sum > /dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

wanted() {
  printf '%s\n' "$sums" | awk -v file="$1" '$2 == file { print $1 }'
}

system=unknown
case $(uname -s) in
  Darwin)
    system=macos
    root="$HOME/Library/Application Support/glassworks-app"
    [ "$(uname -m)" = arm64 ] || [ "$(sysctl -n hw.optional.arm64 2> /dev/null || echo 0)" = 1 ] || stop "this Mac has an Intel processor. The game needs Apple Silicon."
    name=macos-arm64
    ;;
  Linux)
    system=linux
    root="${XDG_DATA_HOME:-$HOME/.local/share}/glassworks-app"
    case $(uname -m) in
      x86_64 | amd64) name=linux-x86_64 ;;
      aarch64 | arm64) name=linux-arm64 ;;
      *) stop "there is no version for $(uname -m)." ;;
    esac
    ;;
  *) stop "there is no version for $(uname -s)." ;;
esac
command -v curl > /dev/null 2>&1 || stop "please install curl first."

file=glassworks-$name.tar.gz
mkdir -p "$root"

fetch() {
  rm -rf "$root/new" "$root/new.tar.gz"
  bar=$quiet
  [ -t 2 ] && bar="-fL --retry 2 --connect-timeout 8 --progress-bar"
  curl $bar -o "$root/new.tar.gz" "$base/$file" || return 1
  [ "$(sum "$root/new.tar.gz")" = "$1" ] || return 1
  mkdir "$root/new"
  tar -xzf "$root/new.tar.gz" -C "$root/new" || return 1
  rm -f "$root/new.tar.gz"
  [ -x "$root/new/glassworks/glassworks" ] || return 1
  rm -rf "$root/old"
  [ ! -d "$root/game" ] || mv "$root/game" "$root/old"
  mv "$root/new/glassworks" "$root/game"
  rm -rf "$root/old" "$root/new"
  echo "$1" > "$root/version"
}

renew() {
  new=$(wanted glassworks.sh)
  [ -n "$new" ] || return 0
  [ ! -f "$root/glassworks.sh" ] || [ "$(sum "$root/glassworks.sh")" != "$new" ] || return 0
  curl $quiet -o "$root/glassworks.next" "$base/glassworks.sh" || return 0
  if [ "$(sum "$root/glassworks.next")" = "$new" ]; then
    mv "$root/glassworks.next" "$root/glassworks.sh"
  else
    rm -f "$root/glassworks.next"
  fi
}

icon() {
  [ -f "$root/glassworks.sh" ] || return 0
  if [ $system = macos ]; then
    app="$HOME/Applications/Glassworks.app/Contents"
    grep -q NSMicrophone "$app/Info.plist" 2> /dev/null && return 0
    mkdir -p "$app/MacOS" "$app/Resources"
    cp "$root/game/engine/Godot.app/Contents/Resources/icon.icns" "$app/Resources/icon.icns"
    printf '#!/bin/sh\nexec /bin/sh "%s/glassworks.sh"\n' "$root" > "$app/MacOS/Glassworks"
    chmod 755 "$app/MacOS/Glassworks"
    cat > "$app/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Glassworks</string>
<key>CFBundleIdentifier</key><string>io.github.bacv.glassworks.launcher</string>
<key>CFBundleExecutable</key><string>Glassworks</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSUIElement</key><true/>
<key>NSMicrophoneUsageDescription</key><string>Players near you hear you while you hold V.</string>
</dict></plist>
PLIST
    say "Glassworks is in the Applications folder of your home now."
  else
    entry="${XDG_DATA_HOME:-$HOME/.local/share}/applications/glassworks.desktop"
    [ ! -f "$entry" ] || return 0
    mkdir -p "$(dirname "$entry")"
    cat > "$entry" << ENTRY
[Desktop Entry]
Type=Application
Name=Glassworks
Comment=A treasure hunt in an old glass factory
Exec=/bin/sh "$root/glassworks.sh"
Icon=$root/game/icon.png
Categories=Game;
ENTRY
    say "Glassworks is in your application menu now."
  fi
}

have=$(cat "$root/version" 2> /dev/null || true)
[ -x "$root/game/glassworks" ] || have=
if sums=$(curl $quiet "$base/SHA256SUMS" 2> /dev/null); then
  want=$(wanted "$file")
  if [ -n "$want" ] && [ "$want" != "$have" ]; then
    if [ -n "$have" ]; then say "downloading the new version"; else say "downloading the game"; fi
    if fetch "$want"; then
      say "ready"
    else
      rm -rf "$root/new" "$root/new.tar.gz"
      [ -x "$root/game/glassworks" ] || stop "the download failed. Please try again in a few minutes."
      say "the new version could not be downloaded. Starting the one you have."
    fi
  fi
  renew
elif [ -z "$have" ]; then
  stop "no connection to the download page."
else
  say "no connection to the download page. Starting the version you have."
fi
[ -x "$root/game/glassworks" ] || stop "there is no version for this computer yet."
icon
[ "${GLASSWORKS_UPDATE:-}" != only ] || exit 0
cd "$root/game"
exec ./glassworks "$@"
