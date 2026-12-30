#!/bin/bash
# Pass a recording to also compare the graphics chip with the processor.
set -eu
cd "$(dirname "$0")/.."
export UV_CACHE_DIR="${TMPDIR:-/tmp}/Counterpoint-uv"
runtime="$(/opt/homebrew/bin/uv python find --offline "$HOME/Library/Application Support/StemDeck/runtime/python/bin/python3")"
"$runtime" -I -B Tests/voices.py
[[ $# -gt 0 ]] || exit 0
mkdir -p build/voices
# One after another: the worker allows only one separation at a time.
for run in "cpu full" "auto full" "auto gentle"; do
    read -r device pace <<<"$run"
    began=$(date +%s)
    COUNTERPOINT_STEM_DEVICE=$device COUNTERPOINT_STEM_PACE=$pace bash Tools/run-voices.sh "$1" "build/voices/$device-$pace.stems" >"build/voices/$device-$pace.json"
    echo "$device $pace $(($(date +%s)-began)) s"
done
"$runtime" -I - <<'P'
import numpy as np
cpu = np.fromfile("build/voices/cpu-full.stems", "<i2").astype(int)
for name in ("auto-full", "auto-gentle"):
    other = np.fromfile(f"build/voices/{name}.stems", "<i2").astype(int)
    assert other.shape == cpu.shape
    worst = abs(other - cpu).max()
    assert worst <= 16, (name, worst)
    print("PASS", name, "within", worst, "sample steps of the processor")
P
