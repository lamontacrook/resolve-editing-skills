#!/usr/bin/env bash
# Create a project folder skeleton on the shared-taxonomy media drive.
# Usage: new_project.sh YYYY-MM "Client" "Project" [--internal]
set -euo pipefail

source "$(dirname "$0")/find_root.sh"

if [ $# -lt 3 ]; then
  echo "Usage: $0 YYYY-MM \"Client\" \"Project\" [--internal]" >&2
  exit 1
fi

DATE="$1"; CLIENT="$2"; PROJECT="$3"; PARENT="01_Clients"
[ "${4:-}" = "--internal" ] && PARENT="02_Projects"

if ! [[ "$DATE" =~ ^[0-9]{4}-[0-9]{2}$ ]]; then
  echo "Date must be YYYY-MM (got '$DATE')" >&2; exit 1
fi

clean() { # spaces -> '-', drop characters outside letters/digits/-/_
  printf '%s' "$1" | sed -e 's/[[:space:]]\{1,\}/-/g' -e 's/[^A-Za-z0-9_-]//g'
}

NAME="${DATE}_$(clean "$CLIENT")_$(clean "$PROJECT")"
DIR="$ROOT/$PARENT/$NAME"

if [ -e "$DIR" ]; then
  echo "Already exists: $DIR" >&2; exit 1
fi

# Top level (created if missing; never anything else)
for d in 00_Admin 01_Clients 02_Projects 03_Assets 04_Archive 99_Inbox; do
  mkdir -p "$ROOT/$d"
done

for d in \
  01_Docs \
  02_Footage/A-Cam 02_Footage/B-Cam 02_Footage/Drone 02_Footage/_Proxies \
  03_Audio/Production 03_Audio/Music 03_Audio/VO \
  04_Graphics 05_Project-Files 06_Exports 07_Deliverables; do
  mkdir -p "$DIR/$d"
done

echo "Created: $DIR"
echo "Send this exact name to the other editor: $NAME"
