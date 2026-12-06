#!/usr/bin/env bash
# Compare two folder manifests and flag naming-rule violations.
# Usage: compare_manifests.sh manifest_A.txt manifest_B.txt
set -euo pipefail

A="$1"; B="$2"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
LC_ALL=C sort -u "$A" > "$TMP/a"; LC_ALL=C sort -u "$B" > "$TMP/b"

echo "== Only in $(basename "$A") =="
LC_ALL=C comm -23 "$TMP/a" "$TMP/b" || true
echo
echo "== Only in $(basename "$B") =="
LC_ALL=C comm -13 "$TMP/a" "$TMP/b" || true
echo

ALLOWED_TOP="00_Admin 01_Clients 02_Projects 03_Assets 04_Archive 99_Inbox"
echo "== Naming / taxonomy problems (both manifests) =="
cat "$TMP/a" "$TMP/b" | LC_ALL=C sort -u | while IFS= read -r p; do
  top="${p%%/*}"
  case " $ALLOWED_TOP " in *" $top "*) ;; *) echo "Unexpected top-level folder: $top";; esac
  name="${p##*/}"
  case "$name" in *" "*) echo "Space in name: $p";; esac
  if printf '%s' "$name" | grep -qi 'final'; then echo "Uses 'final' instead of _vNN: $p"; fi
  # project folders must start with YYYY-MM_
  depth=$(printf '%s' "$p" | awk -F/ '{print NF}')
  if [ "$depth" -eq 2 ] && { [ "$top" = 01_Clients ] || [ "$top" = 02_Projects ]; }; then
    printf '%s' "$name" | grep -Eq '^[0-9]{4}-[0-9]{2}_' || echo "Project not named YYYY-MM_...: $p"
  fi
done | LC_ALL=C sort -u

echo
echo "== Same folder, different capitalization =="
cat "$TMP/a" "$TMP/b" | LC_ALL=C sort -u | awk '{k=tolower($0); if (k in seen && seen[k]!=$0) print seen[k] "  <->  " $0; else seen[k]=$0}'
