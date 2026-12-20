#!/bin/bash
# Install an already-built, signed local bundle without taking focus.
set -euo pipefail
cd "$(dirname "$0")"
source_app="$PWD/build/Counterpoint.app"
dest="$HOME/Applications"
check=0
for option in "$@"; do
    case "$option" in
        --check) check=1 ;;
        *) echo "Usage: ./install.sh [--check]" >&2; exit 2 ;;
    esac
done

verify() {
    [[ ! -L "$1" && -d "$1" ]] || return 1
    codesign --verify --deep --strict "$1" || return 1
    [[ "$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist")" == local.counterpoint.dj ]]
}
matches_build() {
    local file
    verify "$1" || return 1
    for file in Info.plist MacOS/Counterpoint _CodeSignature/CodeResources; do
        cmp "$source_app/Contents/$file" "$1/Contents/$file" || return 1
    done
}
verify "$source_app"
version=$(plutil -extract CFBundleShortVersionString raw "$source_app/Contents/Info.plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
target="$dest/Counterpoint.app"
if (( check )); then
    matches_build "$target"
    echo "$version"
    exit 0
fi
if [[ -e "$target" || -L "$target" ]]; then
    verify "$target" || { echo "Cannot verify $target. Leaving it untouched." >&2; exit 1; }
fi

# Distinguish an unwritable destination from signature, copy and launch errors.
mkdir -p "$dest" || exit 73
stage=$(mktemp -d "$dest/.counterpoint.XXXXXXXX") || exit 73
trap 'if [[ ! -e "$stage/previous.app" ]]; then rm -rf "$stage"; fi' EXIT
if ! cp -cR "$source_app" "$stage/Counterpoint.app"; then
    rm -rf "$stage/Counterpoint.app"
    ditto "$source_app" "$stage/Counterpoint.app"
fi
matches_build "$stage/Counterpoint.app"

# Fail closed when process enumeration is unavailable or playback may be active.
if pgrep -x Counterpoint >/dev/null; then
    echo "Counterpoint is open. Leaving the running version untouched." >&2
    exit 1
else
    [[ $? == 1 ]] || { echo "Cannot check for an active DJ session." >&2; exit 1; }
fi
if [[ -e "$target" ]]; then mv "$target" "$stage/previous.app"; fi
if ! mv "$stage/Counterpoint.app" "$target" || ! matches_build "$target"; then
    if [[ -d "$target" ]]; then mv "$target" "$stage/unverified.app"; fi
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$target"; fi
    exit 1
fi
if ! open -g "$target"; then
    echo "Installed $version but could not launch it. Previous copy, if any, retained in $stage." >&2
    exit 1
fi
if [[ -e "$stage/previous.app" ]]; then rm -rf "$stage/previous.app"; fi
