#!/bin/bash
# Decode one album cover into a bounded local PNG.
# Usage: art-decode.sh <local|remote> <source> <destination.png>
# Prints the destination path on success. Rejects unsupported formats,
# oversized images, and sources outside the expected shape.
# Format is identified from magic bytes before ImageMagick runs. Only the
# first frame is decoded, with the matching coder, under a time cap.

set -euo pipefail
umask 077

mode=${1:-}
src=${2:-}
dest=${3:-}

fail() { exit 2; }

[[ $mode == local || $mode == remote ]] || fail
[[ $dest == /* && $dest == *.png && $dest != *$'\n'* ]] || fail
[[ $src != "" && $src != *$'\n'* && ${#src} -le 2048 ]] || fail
command -v magick >/dev/null 2>&1 || fail
command -v timeout >/dev/null 2>&1 || fail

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
  -limit time 8
)

max_bytes=5242880
decode_seconds=8
work=""
safe=""
tmp=""
cleanup() {
  [[ -n ${work} && -e $work ]] && rm -f -- "$work"
  [[ -n ${safe} && -e $safe ]] && rm -f -- "$safe"
  [[ -n ${tmp} && -e $tmp ]] && rm -f -- "$tmp"
  return 0
}
trap cleanup EXIT

if [[ $mode == local ]]; then
  [[ $src == /* ]] || fail
  [[ -f $src && ! -L $src ]] || fail
  input=$src
else
  [[ $src =~ ^https?://[^[:space:]]+$ ]] || fail
  work=$(mktemp -- "$cache/dl.XXXXXX")
  curl -fsSL --max-time 6 --max-filesize "$max_bytes" \
    --proto '=http,https' --proto-redir '=http,https' \
    -o "$work" -- "$src"
  input=$work
fi

size=$(stat -c %s -- "$input")
[[ $size =~ ^[0-9]+$ ]] || exit 3
(( size >= 12 && size <= max_bytes )) || exit 3

# Identify an allowed format from the file header. Do not ask ImageMagick
# to sniff the type: that path can invoke extra delegates before the allowlist.
hex=$(od -An -v -tx1 -N 12 -- "$input" | tr -d ' \n')
coder=""
case $hex in
  ffd8ff*) coder=JPEG ;;
  89504e470d0a1a0a*) coder=PNG ;;
  474946383761*|474946383961*) coder=GIF ;;
  52494646????????57454250) coder=WEBP ;;
esac
[[ $coder != "" ]] || exit 3

# Decode a private copy so ImageMagick never sees a caller-controlled path
# with scene brackets or a coder prefix.
safe=$(mktemp -- "$cache/in.XXXXXX")
cp -- "$input" "$safe"
hex=$(od -An -v -tx1 -N 12 -- "$safe" | tr -d ' \n')
case $coder:$hex in
  JPEG:ffd8ff*) ;;
  PNG:89504e470d0a1a0a*) ;;
  GIF:474946383761*|GIF:474946383961*) ;;
  WEBP:52494646????????57454250) ;;
  *) exit 3 ;;
esac

frame="${coder}:${safe}[0]"
started=$SECONDS

run_capped() {
  local left=$((decode_seconds - (SECONDS - started)))
  (( left >= 1 )) || exit 4
  timeout --kill-after=1s "${left}s" "$@"
}

info=$(run_capped magick identify "${limits[@]}" -format '%w %h\n' -- "$frame" 2>/dev/null | head -n 1 || true)
read -r width height <<<"$info"
[[ $width =~ ^[0-9]+$ && $height =~ ^[0-9]+$ ]] || exit 3
(( width >= 1 && height >= 1 && width <= 4096 && height <= 4096 )) || exit 3
(( width * height <= 16000000 )) || exit 3

tmp=$(mktemp -- "$cache/out.XXXXXX")
run_capped magick "${limits[@]}" -- "$frame" -auto-orient -strip -resize '512x512>' "PNG32:$tmp"
mv -f -- "$tmp" "$dest"
tmp=""
chmod 600 -- "$dest"
printf '%s\n' "$dest"
