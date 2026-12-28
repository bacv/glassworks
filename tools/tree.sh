#!/usr/bin/env bash
set -euo pipefail
cd "$1"
if [[ ${2:-} == tracked ]]; then list=(git ls-files -z); else list=(find . -type f -print0); fi
"${list[@]}" | sed -z 's#^\./##' | { grep -zvx 'world/mixamo.bin' || true; } | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -d' ' -f1
