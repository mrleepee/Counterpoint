#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
export MACOSX_DEPLOYMENT_TARGET=14.0
for src in Sources/*.cpp; do
 clang++ -std=c++17 -O3 -Wall -c "$src" -o "build/$(basename "$src" .cpp).o"
done
compile() {
 swiftc -swift-version 5 -module-cache-path "$PWD/build/modules" ${SWIFT_OPT:--O} -import-objc-header Sources/Bridge.h "$@" build/*.o -lc++ -framework Accelerate
}
if [[ ${1:-} == breakdown ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Crate,Prepared,MixFormat,Bounce}.swift Tests/BreakdownRender.swift -o build/breakdown
 shift
 build/breakdown "$@"
 exit
fi
if [[ ${1:-} == examples ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Crate,Prepared,MixFormat,Bounce}.swift Tests/Examples.swift -o build/examples
 build/examples "$2"
 exit
fi
if [[ ${1:-} == structure ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Crate}.swift Tests/Structure.swift -o build/structure
 build/structure
 exit
fi
if [[ ${1:-} == review ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Prepared,MixFormat,Bounce}.swift Tests/Review.swift -o build/review
 shift
 build/review "$@"
 exit
fi
if [[ ${1:-} == mashup ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Prepared,MixFormat,Bounce,MashAnalysis,MashPlan,MashSong}.swift Tests/Mashup.swift -o build/mashup
 shift
 build/mashup "$@"
 exit
fi
if [[ ${1:-} == session06 ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Prepared,MixFormat,Bounce,BridgePool,SetBuilder}.swift Tests/Session06.swift -o build/session06
 shift
 build/session06 "$@"
 exit
fi
if [[ ${1:-} == formats ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Prepared,MixFormat,Bounce}.swift Tests/Formats.swift -o build/formats
 shift
 build/formats "$@"
 exit
fi
if [[ ${1:-} == transport ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Prepared}.swift Tests/Transport.swift -o build/transport
 shift
 build/transport "$@"
 exit
fi
if [[ ${1:-} == bridges ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan,BridgePlan,Breakdown,CuePoints,Effects,Prepared,MixFormat,Bounce,SetBuilder}.swift Tests/Bridges.swift -o build/bridges
 shift
 build/bridges "$@"
 exit
fi
if [[ ${1:-} == probe ]]; then
 compile Sources/{Decode,Track,Solco,Phrase,Arrangement,Plan}.swift Tests/Probe.swift -o build/probe
 exit
fi
if [[ ${1:-} == render ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan}.swift Tests/BlendRender.swift -o build/render
 shift
 build/render "$@"
 exit
fi
if [[ ${1:-} == check ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan,StemCache,StemScan}.swift Tests/Checks.swift -o build/check
 shift
 build/check "$@"
 exit
fi
if [[ ${1:-} == test ]]; then
 compile Sources/{Decode,Track,Rank,Solco,Phrase,Arrangement,Plan}.swift Tests/Session.swift -o build/test
 shift
 build/test "$@"
 exit
fi
app=build/Counterpoint.app
if [[ ${DISTRIBUTION:-0} == 1 ]]; then app=build/distribution/Counterpoint.app; fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Tools/{voices.py,run-voices.sh} "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
profiles="$app/Contents/Resources/Analysis"
mkdir -p "$profiles"
shopt -s nullglob
for f in build/Analysis/*.json; do cp "$f" "$profiles/"; done
if [[ ${DISTRIBUTION:-0} != 1 ]]; then
 for f in build/Analysis/*.stems build/Analysis/*.music; do
  dest="$profiles/$(basename "$f")"
  if [[ ! -f "$dest" || "$f" -nt "$dest" ]]; then cp -cp "$f" "$dest" || cp -p "$f" "$dest"; fi
 done
fi
compile Sources/*.swift -o "$app/Contents/MacOS/Counterpoint"
if [[ -f Counterpoint.icns ]]; then cp Counterpoint.icns "$app/Contents/Resources/"; fi
# macOS ties folder permissions to the signature. An ad hoc one changes with
# every build, so use the local certificate when this Mac has it.
identity=-
if [[ ${DISTRIBUTION:-0} != 1 ]] && security find-identity -p codesigning | grep -q '"Counterpoint Local"'; then identity="Counterpoint Local"; fi
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
