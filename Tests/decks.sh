#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/decks
# No library writes or background bridge pool during the transport test.
sed 's/try copy.save()/try JSONEncoder().encode(copy).withUnsafeBytes { _ in }/;s/let copy = crate/let copy = crate/;s/        refreshPool()$/        return/;s/self.refreshPool()/self.pool.reset()/g' Sources/Studio.swift >build/decks/Studio.swift
swiftc -swift-version 5 -module-cache-path "$PWD/build/modules" -Onone -import-objc-header Sources/Bridge.h $(ls Sources/*.swift | grep -Ev '(Window|Studio).swift') build/decks/Studio.swift Tests/Decks.swift build/*.o -lc++ -framework Accelerate -o build/decks/test
build/decks/test "$@"
