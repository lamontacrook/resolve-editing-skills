#!/usr/bin/env bash
# Create a project folder with the standard subfolders.
# Usage: new_project.sh "<parent folder>" "<project folder name>" [template.txt]
#   e.g. new_project.sh "/Volumes/Media SSD/Clients" "2026-12_Acme_Launch Film"
# Spaces in the name become "-". A template file lists one relative subfolder per line;
# without one, the built-in default is used.
set -euo pipefail
source "$(dirname "$0")/common.sh"

[ $# -ge 2 ] || { echo "Usage: $0 \"<parent folder>\" \"<project folder name>\" [template.txt]" >&2; exit 1; }
PARENT="$(abs_dir "$1")"
NAME="$(printf '%s' "$2" | sed -e 's/[[:space:]]\{1,\}/-/g' -e 's#[/\\:*?"<>|]##g')"
[ -n "$NAME" ] || { echo "Empty project name." >&2; exit 1; }
DIR="$PARENT/$NAME"
[ -e "$DIR" ] && { echo "Already exists: $DIR" >&2; exit 1; }

if [ -n "${3:-}" ]; then TEMPLATE="$(tr -d '\r' < "$3")"; else TEMPLATE="$DEFAULT_TEMPLATE"; fi

mkdir -p "$DIR/_collab"
printf '%s\n' "$TEMPLATE" > "$DIR/_collab/template.txt"
printf '%s\n' "$TEMPLATE" | while IFS= read -r sub; do
  [ -z "$sub" ] && continue
  case "$sub" in \#*) continue;; esac
  mkdir -p "$DIR/$sub"
done
echo "Created: $DIR"
echo "Project folder name to share: $NAME"
