#!/usr/bin/env bash
# One-time setup of a drive: creates _taxonomy/ and a project template.
# Usage: MEDIA_ROOT="/Volumes/<drive>" init_drive.sh [--default-layout]
#   --default-layout  also create the suggested top-level folders
#                     (only for a drive that has no structure of its own yet)
# Nothing existing is moved, renamed or deleted.
set -euo pipefail
source "$(dirname "$0")/common.sh"
resolve_root

mkdir -p "$TAX/plans" "$TAX/undo"
if [ ! -f "$TAX/project_template.txt" ]; then
  printf '%s\n' "$DEFAULT_TEMPLATE" > "$TAX/project_template.txt"
  echo "Wrote default project template: $TAX/project_template.txt (edit it to taste)."
else
  echo "Project template already exists: $TAX/project_template.txt"
fi

if [ "${1:-}" = "--default-layout" ]; then
  for d in 00_Admin 01_Clients 02_Projects 03_Assets 04_Archive 99_Inbox; do mkdir -p "$ROOT/$d"; done
  echo "Created the suggested top-level folders."
fi

echo "Top level of $ROOT now:"
( cd "$ROOT" && ls -1 ) | grep -v '^_taxonomy$' | sed 's/^/  /' || true
