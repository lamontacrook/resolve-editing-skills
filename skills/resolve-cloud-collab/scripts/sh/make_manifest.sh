#!/usr/bin/env bash
# List a project's media (names, sizes, places) so collaborators can check they have it.
# Usage: make_manifest.sh [--scope media|all] [--by INITIALS] <project folder> [more folders...]
#   Give more than one folder when the project is split across drives, e.g. project files on
#   one SSD and footage on another; each folder must have the project's subfolder layout.
# Writes <first folder>/_collab/manifest.tsv (the previous one is kept with a timestamp).
# Holds folder paths, file names and sizes only, no media.
set -euo pipefail
source "$(dirname "$0")/common.sh"

SCOPE=media; BY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE="$2"; shift 2;;
    --by) BY="$2"; shift 2;;
    *) break;;
  esac
done
case "$SCOPE" in media|all) ;; *) echo "--scope must be media or all" >&2; exit 1;; esac
[ $# -ge 1 ] || { echo "Usage: $0 [--scope media|all] [--by XX] <project folder> [more folders...]" >&2; exit 1; }

ROOTS=(); for f in "$@"; do ROOTS+=("$(abs_dir "$f")"); done
OUTDIR="${ROOTS[0]}/_collab"; mkdir -p "$OUTDIR"
OUT="$OUTDIR/manifest.tsv"; TMP="$OUTDIR/.manifest.tmp"

{
  printf '#COLLAB-MANIFEST\t1\n'
  printf '#project\t%s\n' "$(basename "${ROOTS[0]}")"
  printf '#created\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '#by\t%s\n' "$BY"
  printf '#scope\t%s\n' "$SCOPE"
  i=1; for r in "${ROOTS[@]}"; do printf 'R\t%d\t%s\n' "$i" "$r"; i=$((i+1)); done
  i=1; for r in "${ROOTS[@]}"; do
    list_files "$r" "$SCOPE" | awk -F'\t' -v i="$i" '{ print "F\t" i "\t" $1 "\t" $2 }'
    i=$((i+1))
  done
} > "$TMP"

[ -f "$OUT" ] && cp "$OUT" "$OUTDIR/manifest-$(timestamp).tsv"
mv "$TMP" "$OUT"
echo "Manifest written: $OUT"
echo "  $(grep -c '^F' "$OUT" || true) files across ${#ROOTS[@]} folder(s) (scope: $SCOPE)"
for r in "${ROOTS[@]}"; do echo "  folder: $r"; done
echo "Send this file to your collaborators."
