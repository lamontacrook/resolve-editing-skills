#!/usr/bin/env bash
# Create a project folder from the drive's project template.
# Usage: MEDIA_ROOT="/Volumes/<drive>" new_project.sh "<parent folder>" "<project folder name>"
#   e.g.  new_project.sh "01_Clients" "2026-12_Acme_Launch-Film"
# Spaces in the name become "-". The template is _taxonomy/project_template.txt
# (one relative subfolder per line); the built-in default is used if it is missing.
set -euo pipefail
source "$(dirname "$0")/common.sh"
resolve_root

[ $# -eq 2 ] || { echo "Usage: $0 \"<parent folder>\" \"<project folder name>\"" >&2; exit 1; }
PARENT="${1%/}"
NAME="$(printf '%s' "$2" | sed -e 's/[[:space:]]\{1,\}/-/g' -e 's#[/\\:*?"<>|]##g')"
[ -n "$NAME" ] || { echo "Empty project name." >&2; exit 1; }
[ -d "$ROOT/$PARENT" ] || { echo "Parent folder not found on drive: $PARENT" >&2; exit 1; }

DIR="$ROOT/$PARENT/$NAME"
[ -e "$DIR" ] && { echo "Already exists: $DIR" >&2; exit 1; }

if [ -f "$TAX/project_template.txt" ]; then TEMPLATE="$(cat "$TAX/project_template.txt")"
else TEMPLATE="$DEFAULT_TEMPLATE"; fi

mkdir -p "$DIR"
printf '%s\n' "$TEMPLATE" | while IFS= read -r sub; do
  sub="${sub%$'\r'}"; [ -z "$sub" ] && continue
  case "$sub" in \#*) continue;; esac
  mkdir -p "$DIR/$sub"
done
echo "Created: $DIR"
echo "Folder name to share with collaborators: $PARENT/$NAME"
