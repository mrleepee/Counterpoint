#!/bin/bash
# Build inside the project. Only install.sh needs access to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# != 0 ]]; then echo "Usage: ./release.sh" >&2; exit 2; fi
DISTRIBUTION=0 ./build.sh
./install.sh
./install.sh --check
