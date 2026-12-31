#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
swiftc -swift-version 5 -module-cache-path "$PWD/build/modules" -O -import-objc-header Sources/Bridge.h Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Crate,Prepared,MixFormat,Bounce}.swift Sources/{MixRules,Conductor}.swift Tests/Rules.swift build/*.o -lc++ -framework Accelerate -o build/rules
build/rules "$@"
