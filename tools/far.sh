#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export BIN=${BIN:-$PWD/.work/target/release}
export seconds=${SECONDS_RUN:-20} NETEM=${NETEM-delay 25ms 5ms loss 1%} FRIEND=${FRIEND-10.9.0.1}
run=$(mktemp -d "${TMPDIR:-/tmp}/far.XXXXXX")
export run
unshare -Urn bash -euo pipefail <<'E'
ip link set lo up
sysctl -qw net.ipv4.ip_forward=1
names=(Ada Bruno Cleo)
holders=()
for n in 1 2 3; do
  unshare -n sleep $((seconds + 60)) &
  holders[n]=$!
done
sleep 0.5
for n in 1 2 3; do
  at=${holders[n]}
  there() { nsenter -t "$at" -n --preserve-credentials "$@"; }
  ip link add "r$n" type veth peer name wg netns "$at"
  ip link set "r$n" up
  ip addr add 10.9.255.254/32 dev "r$n"
  ip route add "10.9.0.$n/32" dev "r$n"
  there ip link set lo up
  there ip addr add "10.9.0.$n/32" dev wg
  there ip link set wg up
  there ip route add 10.9.255.254/32 dev wg
  there ip route add 10.9.0.0/16 via 10.9.255.254
  if [[ -n $NETEM ]]; then
    there tc qdisc add dev wg root netem $NETEM
    tc qdisc add dev "r$n" root netem $NETEM
  fi
done
players=()
for n in 1 2 3; do
  friend=$FRIEND
  [[ $n == 1 ]] && friend=
  GLASSWORKS_FRIENDS=$friend nsenter -t "${holders[n]}" -n --preserve-credentials \
    "$BIN/glassworks-cli" near game/hunt.json "$run/$n" "${names[n - 1]}" "$seconds" 20 50 > "$run/$n.out" 2>&1 &
  players+=($!)
done
wait "${players[@]}" || true
cat "$run"/*.out
kill "${holders[@]}"
E
rm -rf "$run"
