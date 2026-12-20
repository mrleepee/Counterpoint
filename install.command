#!/bin/bash
# Finder entry point for the current signed build.
set -euo pipefail
cd "$(dirname "$0")"
./install.sh
./install.sh --check
