#!/usr/bin/env bash
# Print the folder structure (folders only, no files) of the media drive, sorted.
# Usage: structure_manifest.sh [depth] > manifest_XX.txt
# Default depth 4 reaches e.g. 01_Clients/<project>/02_Footage/A-Cam
set -euo pipefail

source "$(dirname "$0")/find_root.sh"
DEPTH="${1:-4}"

cd "$ROOT"
find . -mindepth 1 -maxdepth "$DEPTH" -type d \
  ! -name '.*' ! -path '*/.*' \
  | sed 's|^\./||' | LC_ALL=C sort
