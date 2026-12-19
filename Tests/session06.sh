#!/bin/bash
set -euo pipefail
if (( $# < 6 )); then
  echo "Pass a steady 120 BPM recording of 65 seconds or more, then at least five compatible tracks." >&2
  exit 2
fi
root="$(cd "$(dirname "$0")/.." && pwd)"
folder="$(mktemp -d)"
trap 'rm -rf "$folder"' EXIT
ffmpeg -v error -nostdin -i "$1" \
  -t 65 -map 0:a:0 -ar 96000 -c:a alac -sample_fmt s32p "$folder/record-alac.m4a" \
  -t 65 -map 0:a:0 -ar 48000 -b:a 256k -c:a aac "$folder/record-aac.m4a" \
  -t 14 -map 0:a:0 -ar 96000 -c:a pcm_f32le "$folder/record.wav" \
  -t 14 -map 0:a:0 -ar 48000 -c:a libmp3lame -q:a 0 "$folder/record.mp3"
"$root/build.sh" session06 "$folder" "$@"
