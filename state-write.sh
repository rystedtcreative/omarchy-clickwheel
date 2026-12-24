#!/bin/bash
# Write one private ClickWheel state file from creation.
# Usage: state-write.sh <absolute-path> <contents>
# The destination is mode 0600 even when a later chmod is skipped or fails.

set -euo pipefail
umask 077

dest=${1:-}
contents=${2-}

fail() { exit 2; }

[[ $dest == /* && $dest != *$'\n'* && ${#dest} -le 4096 ]] || fail
[[ ${#contents} -le 65536 ]] || fail

dir=$(dirname -- "$dest")
mkdir -p -- "$dir"
chmod 700 -- "$dir" 2>/dev/null || true

tmp=$(mktemp -- "$dir/.cw.XXXXXX")
cleanup() {
  [[ -n ${tmp} && -e $tmp ]] && rm -f -- "$tmp"
  return 0
}
trap cleanup EXIT

printf '%s' "$contents" > "$tmp"
if [[ -L $dest ]]; then
  rm -f -- "$dest"
fi
mv -f -- "$tmp" "$dest"
tmp=""
