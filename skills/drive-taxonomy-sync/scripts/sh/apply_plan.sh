#!/usr/bin/env bash
# Carry out a plan from plan_reorder.sh: create folders and move files WITHIN the drive.
# Never deletes, never overwrites. Writes an undo plan to _taxonomy/undo/.
# Asks for confirmation in a terminal. When run by an assistant (no terminal), it refuses
# unless --yes is given, and --yes is passed only after the user has agreed to the plan.
# Usage: MEDIA_ROOT="/Volumes/<drive>" apply_plan.sh <plan.tsv> [--yes]
# To undo:  MEDIA_ROOT="/Volumes/<drive>" apply_plan.sh <drive>/_taxonomy/undo/undo-<ts>.tsv [--yes]
set -euo pipefail
source "$(dirname "$0")/common.sh"
resolve_root

PLAN="${1:?Usage: apply_plan.sh <plan.tsv> [--yes]}"
[ -f "$PLAN" ] || { echo "Plan not found: $PLAN" >&2; exit 1; }

NMOVE=$(grep -c '^MOVE' "$PLAN" || true); NDIR=$(grep -c '^MKDIR' "$PLAN" || true)
if [ "${2:-}" != "--yes" ]; then
  if [ -t 0 ]; then
    read -r -p "Move $NMOVE files and create $NDIR folders on $ROOT? (yes/no) " ans
    case "$ans" in y|Y|yes|YES|Yes) ;; *) echo "Cancelled. Nothing was changed."; exit 0;; esac
  else
    echo "Not confirmed. Show the plan to the user and re-run with --yes only after they agree." >&2
    exit 4
  fi
fi
mkdir -p "$TAX/undo"
UNDO="$TAX/undo/undo-$(timestamp).tsv"; UNDO_REV="$UNDO.tmp"
: > "$UNDO_REV"

made=0; moved=0; failed=0
while IFS=$'\t' read -r op a b; do
  a="${a%$'\r'}"; b="${b%$'\r'}"
  case "$op" in
    MKDIR)
      if [ ! -d "$ROOT/$a" ]; then mkdir -p "$ROOT/$a" && made=$((made+1)); fi ;;
    MOVE)
      if [ ! -e "$ROOT/$a" ]; then echo "SKIP (source gone): $a" >&2; failed=$((failed+1)); continue; fi
      if [ -e "$ROOT/$b" ]; then echo "SKIP (destination exists): $b" >&2; failed=$((failed+1)); continue; fi
      mkdir -p "$(dirname "$ROOT/$b")"
      if mv -n "$ROOT/$a" "$ROOT/$b" && [ -e "$ROOT/$b" ] && [ ! -e "$ROOT/$a" ]; then
        printf 'MOVE\t%s\t%s\n' "$b" "$a" >> "$UNDO_REV"; moved=$((moved+1))
      else
        echo "FAILED: $a -> $b" >&2; failed=$((failed+1))
      fi ;;
    ''|\#*) ;;
    *) echo "Unknown line skipped: $op" >&2 ;;
  esac
done < "$PLAN"

# undo runs in reverse order
awk '{ l[NR] = $0 } END { for (i = NR; i >= 1; i--) print l[i] }' "$UNDO_REV" > "$UNDO"; rm -f "$UNDO_REV"

echo "Folders created: $made | files moved: $moved | skipped or failed: $failed"
empties=$(awk -F'\t' '$1 == "MOVE" { d = $3; sub(/\/[^\/]*$/, "", d); if (d != $3) print d }' "$UNDO" | LC_ALL=C sort -u |
  while IFS= read -r d; do [ -d "$ROOT/$d" ] && [ -z "$(ls -A "$ROOT/$d" 2>/dev/null)" ] && printf '%s\n' "$d"; done || true)
if [ -n "$empties" ]; then
  echo "Folders now empty (left in place; remove them yourself if you want):"
  printf '%s\n' "$empties" | sed 's/^/  /'
fi
echo "Undo plan: $UNDO"
[ "$moved" -gt 0 ] && echo "NEXT: files moved, so projects that used them will show media offline until relinked."
[ "$failed" -eq 0 ] || exit 3
