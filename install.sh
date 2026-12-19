#!/bin/bash
# Install an already-built, signed local bundle without taking focus.
set -euo pipefail
cd "$(dirname "$0")"
source_app="$PWD/build/Counterpoint.app"
dest="$HOME/Applications"
target="$dest/Counterpoint.app"
verify() {
    codesign --verify --deep --strict "$1"
    [[ "$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist")" == local.counterpoint.dj ]]
}
verify "$source_app"
if [[ ${1:-} == --check ]]; then
    verify "$target"
    for file in Info.plist MacOS/Counterpoint _CodeSignature/CodeResources; do
        cmp "$source_app/Contents/$file" "$target/Contents/$file"
    done
    plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist"
    exit 0
fi
[[ $# == 0 ]] || exit 2
mkdir -p "$dest"
if [[ -e "$target" ]]; then
    [[ ! -L "$target" ]] && verify "$target" || exit 1
fi
stage=$(mktemp -d "$dest/.counterpoint.XXXXXXXX")
trap 'if [[ ! -e "$stage/previous.app" ]]; then rm -rf "$stage"; fi' EXIT
ditto "$source_app" "$stage/Counterpoint.app"
verify "$stage/Counterpoint.app"
# Fail closed when process enumeration is unavailable or playback may be active.
if pgrep -x Counterpoint >/dev/null; then
    echo "Counterpoint is open. Leaving the running version untouched." >&2
    exit 1
else
    [[ $? == 1 ]] || exit 1
fi
if [[ -e "$target" ]]; then mv "$target" "$stage/previous.app"; fi
if ! mv "$stage/Counterpoint.app" "$target"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$target"; fi
    exit 1
fi
open -g "$target"
if [[ -e "$stage/previous.app" ]]; then rm -rf "$stage/previous.app"; fi
