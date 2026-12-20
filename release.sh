#!/bin/bash
# Resolve the checkout from this script, independent of the caller's directory.
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# != 0 ]]; then echo "Usage: ./release.sh" >&2; exit 2; fi
DISTRIBUTION=0 ./build.sh
if ./install.sh; then
    ./install.sh --check
else
    status=$?
    if [[ $status == 73 ]]; then
        echo "Cannot stage in $HOME/Applications. Run the project's install.command from Finder." >&2
    fi
    exit "$status"
fi
