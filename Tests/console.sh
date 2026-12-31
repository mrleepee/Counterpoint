#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
for test in Console Faders Elastic Classic Rehearsal SyncDisplay Clicks TakeOver; do
    clang++ -ISources -std=c++17 -Wall -O2 Tests/"$test".cpp build/*.o -framework Accelerate -o "build/test-$test"
    "build/test-$test"
done
