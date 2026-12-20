#!/bin/bash
# One-time relocation. Keep the Git history, local changes and build assets together.
set -euo pipefail
cd "$(dirname "$0")"
source_dir="$(pwd -P)"
parent="$HOME/Dev/personal"
target="$parent/Counterpoint"
[[ -d .git && -x ./install.sh && -x ./release.sh && -f Sources/Studio.swift ]]
[[ "$source_dir" == */Counterpoint ]]
before="$(git rev-parse HEAD)"
if [[ "$source_dir" != "$target" ]]; then
    if [[ -e "$target" || -L "$target" ]]; then
        echo "Destination already exists. Nothing moved." >&2
        exit 1
    fi
    mkdir -p "$parent"
    [[ "$(stat -f %d "$source_dir")" == "$(stat -f %d "$parent")" ]] || {
        echo "Destination is on another volume. Nothing moved." >&2
        exit 1
    }
    cd "$parent"
    /bin/mv -n "$source_dir" "$parent/"
    [[ ! -e "$source_dir" ]]
    cd "$target"
    # Swift's module cache embeds absolute paths. Preserve it outside the next build.
    if [[ -d build/modules && ! -e build/modules-before-move ]]; then
        /bin/mv -n build/modules build/modules-before-move
    fi
    link=build/stand15/build/Analysis
    if [[ -L "$link" && "$(readlink "$link")" == "$source_dir/build/Analysis" ]]; then
        ln -sfn ../../Analysis "$link"
    fi
fi
[[ "$(git rev-parse HEAD)" == "$before" ]]
git rev-parse --show-toplevel
git status -sb
./install.sh --check
