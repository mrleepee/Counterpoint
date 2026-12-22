#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swiftc -swift-version 5 -module-cache-path "$PWD/build/modules" -Onone -import-objc-header Sources/Bridge.h Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Crate}.swift Tests/VocalMap.swift build/*.o -lc++ -framework Accelerate -o build/vocalmap
build/vocalmap
