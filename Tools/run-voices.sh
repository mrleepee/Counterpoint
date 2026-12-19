#!/bin/bash
set -eu
export UV_CACHE_DIR="${TMPDIR:-/tmp}/Counterpoint-uv"
runtime="$HOME/Library/Application Support/StemDeck/runtime/python/bin/python3"
runtime="$(/opt/homebrew/bin/uv python find --offline "$runtime")"
exec "$runtime" -I -B "$(dirname "$0")/voices.py" "$@"
