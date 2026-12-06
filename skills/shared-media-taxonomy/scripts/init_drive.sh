#!/usr/bin/env bash
# One-time setup: mark an SSD as the media drive and create the top-level folders.
# Usage: init_drive.sh /Volumes/<YourSSD>
# Existing files are never moved or touched.
set -euo pipefail

DRIVE="${1%/}"
[ -d "$DRIVE" ] || { echo "Not found: $DRIVE" >&2; exit 1; }

printf 'media taxonomy root\n' > "$DRIVE/.media_taxonomy_root"
for d in 00_Admin 01_Clients 02_Projects 03_Assets 04_Archive 99_Inbox; do
  mkdir -p "$DRIVE/$d"
done

echo "Marked $DRIVE as the media drive."
others=$(cd "$DRIVE" && ls -1 | grep -Ev '^(00_Admin|01_Clients|02_Projects|03_Assets|04_Archive|99_Inbox)$' || true)
if [ -n "$others" ]; then
  echo "Existing items at the top level (left as they are; sort into the folders above when ready):"
  printf '%s\n' "$others" | sed 's/^/  /'
fi
