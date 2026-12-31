#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/screens
sed 's/try copy.save()/try JSONEncoder().encode(copy).withUnsafeBytes { _ in }/;s/UserDefaults.standard.set(!prefetch,forKey:"DisableBridgePreparation");//' Sources/Studio.swift > build/screens/Studio.swift
sed 's/\.onAppear {dj.resume()}/ /;s/@AppStorage("WaveformBars08")/@State/' Sources/Window.swift > build/screens/Window.swift
swiftc -D SCREENSHOTS -swift-version 5 -module-cache-path "$PWD/build/modules" -Onone -import-objc-header Sources/Bridge.h $(ls Sources/*.swift | grep -Ev '(Window|Studio).swift') build/screens/*.swift Tests/Synthetic.swift Tests/"${1:-Walkthrough}".swift build/*.o -lc++ -framework Accelerate -o build/screens/test
build/screens/test
