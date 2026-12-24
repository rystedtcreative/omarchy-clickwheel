#!/bin/bash
# Write one private ClickWheel state file from creation.
# Usage: state-write.sh <absolute-path>
# Stdin is a decimal byte count, a newline, then that many bytes of content.
# The destination path is the only argument. History is never read from argv.
# The destination is mode 0600 even when a later chmod is skipped or fails.

set -euo pipefail
umask 077

fail() { exit 2; }

[[ $# -eq 1 ]] || fail

dest=${1:-}

[[ $dest == /* && $dest != *$'\n'* && ${#dest} -le 4096 ]] || fail

IFS= read -r nbytes || fail
[[ $nbytes =~ ^[0-9]+$ ]] || fail
(( nbytes <= 65536 )) || fail

dir=$(dirname -- "$dest")
mkdir -p -- "$dir"
chmod 700 -- "$dir" 2>/dev/null || true

tmp=$(mktemp -- "$dir/.cw.XXXXXX")
cleanup() {
  [[ -n ${tmp} && -e $tmp ]] && rm -f -- "$tmp"
  return 0
}
trap cleanup EXIT

if (( nbytes > 0 )); then
  head -c "$nbytes" > "$tmp"
else
  : > "$tmp"
fi
got=$(stat -c %s -- "$tmp")
(( got == nbytes )) || fail

if [[ -L $dest ]]; then
  rm -f -- "$dest"
fi
mv -f -- "$tmp" "$dest"
tmp=""
