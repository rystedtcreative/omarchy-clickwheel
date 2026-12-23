#!/bin/bash
# Decode one album cover into a bounded local PNG.
# Usage: art-decode.sh <local|remote> <source> <destination.png>
# Prints the destination path on success. Rejects unsupported formats,
# oversized images, and sources outside the expected shape.

set -euo pipefail
umask 077

mode=${1:-}
src=${2:-}
dest=${3:-}

fail() { exit 2; }

[[ $mode == local || $mode == remote ]] || fail
[[ $dest == /* && $dest == *.png && $dest != *$'\n'* ]] || fail
[[ $src != "" && $src != *$'\n'* && ${#src} -le 2048 ]] || fail

cache=$(dirname -- "$dest")
mkdir -p -- "$cache"
chmod 700 -- "$cache"

limits=(
  -limit memory 64MiB
  -limit map 128MiB
  -limit disk 32MiB
  -limit area 16MP
  -limit width 4096
  -limit height 4096
  -limit thread 1
)

work=""
cleanup() {
  [[ -n $work && -e $work ]] && rm -f -- "$work"
}
trap cleanup EXIT

if [[ $mode == local ]]; then
  [[ $src == /* ]] || fail
  [[ -f $src && ! -L $src ]] || fail
  input=$src
else
  [[ $src =~ ^https?://[^[:space:]]+$ ]] || fail
  work=$(mktemp -- "$cache/dl.XXXXXX")
  curl -fsSL --max-time 6 --max-filesize 5242880 \
    --proto '=http,https' --proto-redir '=http,https' \
    -o "$work" -- "$src"
  input=$work
fi

info=$(magick identify "${limits[@]}" -format '%m %w %h\n' -- "$input" 2>/dev/null | head -n 1 || true)
read -r fmt width height <<<"$info"
case $fmt in
  JPEG|PNG|WEBP|GIF) ;;
  *) exit 3 ;;
esac
[[ $width =~ ^[0-9]+$ && $height =~ ^[0-9]+$ ]] || exit 3
(( width >= 1 && height >= 1 && width <= 4096 && height <= 4096 )) || exit 3
(( width * height <= 16000000 )) || exit 3

tmp=$(mktemp -- "$cache/out.XXXXXX")
magick "${limits[@]}" -- "$input" -auto-orient -strip -resize '512x512>' "PNG32:$tmp"
mv -f -- "$tmp" "$dest"
chmod 600 -- "$dest"
printf '%s\n' "$dest"
