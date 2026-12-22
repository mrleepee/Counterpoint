#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/inspect17
if [[ ! -s build/inspect17/test.music || ! -s build/inspect17/test.stems ]]; then
    bash Tools/run-voices.sh "${1:?Supply the path to a local recording}" build/inspect17/test.stems build/inspect17/test.music >build/inspect17/test.json
fi
bash Tests/walkthrough.sh Inspector
