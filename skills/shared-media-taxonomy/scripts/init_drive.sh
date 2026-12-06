#!/usr/bin/env bash
# One-time setup: create the top-level folders on the chosen media drive.
# Usage: init_drive.sh            (asks which drive)
#        MEDIA_ROOT=/Volumes/<SSD> init_drive.sh
# Existing files are never moved or touched.
set -euo pipefail
source "$(dirname "$0")/find_root.sh"

for d in 00_Admin 01_Clients 02_Projects 03_Assets 04_Archive 99_Inbox; do
  mkdir -p "$ROOT/$d"
done
echo "Top-level folders ready on $ROOT."

others=$(cd "$ROOT" && ls -1 | grep -Ev '^(00_Admin|01_Clients|02_Projects|03_Assets|04_Archive|99_Inbox)$' || true)
if [ -n "$others" ]; then
  echo "Existing items at the top level (left as they are; sort into the folders above when ready):"
  printf '%s\n' "$others" | sed 's/^/  /'
fi
