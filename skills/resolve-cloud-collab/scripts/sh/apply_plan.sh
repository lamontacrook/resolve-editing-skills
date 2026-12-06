#!/usr/bin/env bash
# Carry out a move plan from check_project.sh. Moves files within the same drive only;
# never deletes, never overwrites. Saves an undo plan next to the plan.
# Asks for confirmation in a terminal. Without a terminal (run by an assistant) it refuses
# unless --yes is given, and --yes is passed only after the user has agreed to the plan.
# Usage: apply_plan.sh <plan.tsv> [--yes]
# Undo:  apply_plan.sh <undo-....tsv> [--yes]
set -euo pipefail

PLAN="${1:?Usage: apply_plan.sh <plan.tsv> [--yes]}"
[ -f "$PLAN" ] || { echo "Plan not found: $PLAN" >&2; exit 1; }
NMOVE=$(grep -c '^MOVE' "$PLAN" || true)
[ "$NMOVE" -gt 0 ] || { echo "The plan has nothing to move."; exit 0; }

if [ "${2:-}" != "--yes" ]; then
  if [ -t 0 ]; then
    read -r -p "Move $NMOVE files as listed in $(basename "$PLAN")? (yes/no) " ans
    case "$ans" in y|Y|yes|YES|Yes) ;; *) echo "Cancelled. Nothing was changed."; exit 0;; esac
  else
    echo "Not confirmed. Show the plan to the user and re-run with --yes only after they agree." >&2
    exit 4
  fi
fi

UNDO="$(dirname "$PLAN")/undo-$(date -u +%Y%m%d-%H%M%S).tsv"; REV="$UNDO.tmp"; : > "$REV"
moved=0; failed=0
while IFS=$'\t' read -r op src dst; do
  src="${src%$'\r'}"; dst="${dst%$'\r'}"
  [ "$op" = "MOVE" ] || continue
  if [ ! -e "$src" ]; then echo "SKIP (source gone): $src" >&2; failed=$((failed+1)); continue; fi
  if [ -e "$dst" ]; then echo "SKIP (destination exists): $dst" >&2; failed=$((failed+1)); continue; fi
  mkdir -p "$(dirname "$dst")"
  if mv -n "$src" "$dst" && [ -e "$dst" ] && [ ! -e "$src" ]; then
    printf 'MOVE\t%s\t%s\n' "$dst" "$src" >> "$REV"; moved=$((moved+1))
  else
    echo "FAILED: $src -> $dst" >&2; failed=$((failed+1))
  fi
done < "$PLAN"
awk '{ l[NR] = $0 } END { for (i = NR; i >= 1; i--) print l[i] }' "$REV" > "$UNDO"; rm -f "$REV"

echo "Files moved: $moved | skipped or failed: $failed"
echo "Undo plan: $UNDO"
empties=$(awk -F'\t' '{ d = $3; sub(/\/[^\/]*$/, "", d); print d }' "$UNDO" | LC_ALL=C sort -u |
  while IFS= read -r d; do [ -d "$d" ] && [ -z "$(ls -A "$d" 2>/dev/null)" ] && printf '%s\n' "$d"; done || true)
if [ -n "$empties" ]; then
  echo "Folders now empty (left in place; remove them yourself if you want):"
  printf '%s\n' "$empties" | sed 's/^/  /'
fi
[ "$failed" -eq 0 ] || exit 3
