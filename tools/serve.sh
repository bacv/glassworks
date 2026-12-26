#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
host=${1:?usage: tools/serve.sh <user@host> <address to listen on> [ssh options]}
address=${2:?usage: tools/serve.sh <user@host> <address to listen on> [ssh options]}
shift 2
target=x86_64-unknown-linux-musl
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$PWD/.work/target}
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_MUSL_LINKER=${LINKER:-$(find ~/.rustup -name rust-lld | head -1)}
(cd module/rust-lib/core && cargo build --release --bin glassworks-cli --target $target)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp "$CARGO_TARGET_DIR/$target/release/glassworks-cli" game/hunt.json "$stage/"
cat > "$stage/glassworks-server.service" <<E
[Unit]
Description=Glassworks game server
StartLimitIntervalSec=0

[Service]
ExecStart=%h/glassworks/glassworks-cli serve %h/glassworks/hunt.json $address:47806
Restart=always
RestartSec=3
MemoryMax=128M
CPUQuota=100%%
NoNewPrivileges=yes

[Install]
WantedBy=default.target
E
sed -i 's/%%/%/' "$stage/glassworks-server.service"
tar -C "$stage" -cz . | ssh "$@" "$host" '
  set -eu
  export XDG_RUNTIME_DIR=/run/user/$(id -u)
  new=$HOME/glassworks.new
  rm -rf "$new" && mkdir "$new" && tar -C "$new" -xz
  mkdir -p ~/.config/systemd/user ~/glassworks
  mv "$new/glassworks-server.service" ~/.config/systemd/user/
  mv "$new"/* ~/glassworks/
  rmdir "$new"
  systemctl --user daemon-reload
  systemctl --user enable -q glassworks-server
  systemctl --user restart glassworks-server
  sleep 2
  systemctl --user is-active glassworks-server
  ss -lnu | grep 47806'
