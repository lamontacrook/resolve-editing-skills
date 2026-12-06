#!/usr/bin/env bash
# Build the map from the PRIMARY drive. Writes _taxonomy/map.tsv (the previous map
# is kept as _taxonomy/map-<timestamp>.tsv).
# Usage: MEDIA_ROOT="/Volumes/<primary>" make_map.sh [media|all] [initials]
#   media (default): video, audio, stills and project/interchange files only
#   all            : every file
set -euo pipefail
source "$(dirname "$0")/common.sh"
resolve_root

SCOPE="${1:-media}"; BY="${2:-}"
case "$SCOPE" in media|all) ;; *) echo "Scope must be media or all" >&2; exit 1;; esac

mkdir -p "$TAX/plans" "$TAX/undo"
[ -f "$TAX/project_template.txt" ] || printf '%s\n' "$DEFAULT_TEMPLATE" > "$TAX/project_template.txt"

OUT="$TAX/map.tsv"; TMP="$TAX/.map.tmp"
{
  printf '#TAXONOMY-MAP\t1\n'
  printf '#created\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '#by\t%s\n' "$BY"
  printf '#scope\t%s\n' "$SCOPE"
  tr -d '\r' < "$TAX/project_template.txt" | awk 'NF && $0 !~ /^#/ { print "T\t" $0 }'
  list_dirs | awk '{ print "D\t" $0 }'
  list_files "$SCOPE" | awk -F'\t' '{ print "F\t" $1 "\t" $2 }'
} > "$TMP"

[ -f "$OUT" ] && cp "$OUT" "$TAX/map-$(timestamp).tsv"
mv "$TMP" "$OUT"

nd=$(grep -c '^D' "$OUT" || true); nf=$(grep -c '^F' "$OUT" || true)
echo "Map written: $OUT"
echo "  $nd folders, $nf files (scope: $SCOPE)"
echo "Send this one file to each collaborator. It holds folder names, file names and sizes only, no media."
