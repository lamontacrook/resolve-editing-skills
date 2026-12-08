#!/usr/bin/env bash
# List a project's media (names, sizes, places) so collaborators can check they have it.
# Usage: make_manifest.sh [--scope media|all] [--by INITIALS] [--used LIST] <project folder> [more folders...]
#   Give more than one folder when the project is split across drives, e.g. project files on
#   one SSD and footage on another; each folder must have the project's subfolder layout.
#   --used LIST marks the files that are on the shared timeline(s). LIST is a text file with one
#   file path per line (full paths, or paths relative to a project folder) and optional
#   "#timeline<TAB>name" lines; scripts/resolve/timeline_media.py writes one. The receiver's
#   check then separates missing files that the timeline needs from the rest.
# Writes <first folder>/_collab/manifest.tsv (the previous one is kept with a timestamp).
# Holds folder paths, file names and sizes only, no media.
set -euo pipefail
source "$(dirname "$0")/common.sh"

SCOPE=media; BY=""; USED=""
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE="$2"; shift 2;;
    --by) BY="$2"; shift 2;;
    --used) USED="$2"; shift 2;;
    *) break;;
  esac
done
case "$SCOPE" in media|all) ;; *) echo "--scope must be media or all" >&2; exit 1;; esac
[ $# -ge 1 ] || { echo "Usage: $0 [--scope media|all] [--by XX] [--used LIST] <project folder> [more folders...]" >&2; exit 1; }
if [ -n "$USED" ]; then
  [ -f "$USED" ] || { echo "Timeline list not found: $USED" >&2; exit 1; }
  USED="$(cd "$(dirname "$USED")" && pwd -P)/$(basename "$USED")"
fi

ROOTS=(); for f in "$@"; do ROOTS+=("$(abs_dir "$f")"); done
OUTDIR="${ROOTS[0]}/_collab"; mkdir -p "$OUTDIR"
OUT="$OUTDIR/manifest.tsv"; TMP="$OUTDIR/.manifest.tmp"

{
  printf '#COLLAB-MANIFEST\t1\n'
  printf '#project\t%s\n' "$(basename "${ROOTS[0]}")"
  printf '#created\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '#by\t%s\n' "$BY"
  printf '#scope\t%s\n' "$SCOPE"
  if [ -n "$USED" ]; then
    printf '#timelines\t%s\n' "$(tr -d '\r' < "$USED" | awk -F'\t' '$1 == "#timeline" { s = s (s == "" ? "" : "; ") $2 } END { print (s == "" ? "shared timeline" : s) }')"
  fi
  i=1; for r in "${ROOTS[@]}"; do printf 'R\t%d\t%s\n' "$i" "$r"; i=$((i+1)); done
  i=1; for r in "${ROOTS[@]}"; do
    list_files "$r" "$SCOPE" | awk -F'\t' -v i="$i" -v root="$r" -v usedf="$USED" '
      BEGIN {
        if (usedf != "") while ((getline line < usedf) > 0) {
          sub(/\r$/, "", line); if (line == "" || line ~ /^#/) continue
          gsub(/\\/, "/", line)
          if (index(line, root "/") == 1) line = substr(line, length(root) + 2)
          u[tolower(line)] = 1
        }
      }
      { print "F\t" i "\t" $1 "\t" $2 ((tolower($2) in u) ? "\tT" : "") }'
    i=$((i+1))
  done
} > "$TMP"

[ -f "$OUT" ] && cp "$OUT" "$OUTDIR/manifest-$(timestamp).tsv"
mv "$TMP" "$OUT"
echo "Manifest written: $OUT"
echo "  $(grep -c '^F' "$OUT" || true) files across ${#ROOTS[@]} folder(s) (scope: $SCOPE)"
for r in "${ROOTS[@]}"; do echo "  folder: $r"; done
if [ -n "$USED" ]; then
  NU="$(tr -d '\r' < "$USED" | grep -v '^#' | grep -c . || true)"
  NT="$(awk -F'\t' '$1 == "F" && $5 == "T"' "$OUT" | grep -c . || true)"
  echo "  on the timeline: $NT of $NU listed files marked"
  [ "$NT" -lt "$NU" ] && echo "  warning: $((NU - NT)) timeline file(s) are not in these folders (or not media files). Collaborators cannot get them from this manifest."
fi
echo "Send this file to your collaborators."
