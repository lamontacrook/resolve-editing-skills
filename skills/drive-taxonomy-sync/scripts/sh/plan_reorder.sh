#!/usr/bin/env bash
# Compare a SECONDARY drive against the primary's map. Changes nothing on the drive.
# Usage: MEDIA_ROOT="/Volumes/<secondary>" plan_reorder.sh [path/to/map.tsv]
#   (default map: <drive>/_taxonomy/map.tsv; a map given elsewhere is copied there)
# Writes into <drive>/_taxonomy/plans/:
#   plan-<ts>.tsv     MKDIR / MOVE lines for apply_plan.sh
#   report-<ts>.txt   everything that won't be moved, and why
#   relink-<ts>.tsv   <path on primary> <tab> <path on this drive> for every matched file
# Files are matched by file name + size.
set -euo pipefail
source "$(dirname "$0")/common.sh"
resolve_root

mkdir -p "$TAX/plans" "$TAX/undo"
MAP="${1:-$TAX/map.tsv}"
[ -f "$MAP" ] || { echo "No map found at $MAP. Get map.tsv from the primary drive's owner." >&2; exit 1; }
if [ "$(cd "$(dirname "$MAP")" && pwd)/$(basename "$MAP")" != "$TAX/map.tsv" ]; then
  [ -f "$TAX/map.tsv" ] && cp "$TAX/map.tsv" "$TAX/map-$(timestamp).tsv"
  tr -d '\r' < "$MAP" > "$TAX/map.tsv"; MAP="$TAX/map.tsv"
elif grep -q "$(printf '\r')" "$MAP"; then   # map made on Windows
  tr -d '\r' < "$MAP" > "$MAP.tmp" && mv "$MAP.tmp" "$MAP"
fi
head -1 "$MAP" | grep -q '^#TAXONOMY-MAP' || { echo "Not a taxonomy map: $MAP" >&2; exit 1; }

SCOPE="$(awk -F'\t' '$1 == "#scope" { print $2 }' "$MAP")"; SCOPE="${SCOPE:-media}"
# The primary's project template travels inside the map.
if grep -q '^T' "$MAP"; then awk -F'\t' '$1 == "T" { print $2 }' "$MAP" > "$TAX/project_template.txt"; fi

TS="$(timestamp)"
PLAN="$TAX/plans/plan-$TS.tsv"; REPORT="$TAX/plans/report-$TS.txt"; RELINK="$TAX/plans/relink-$TS.tsv"
DIRS="$TAX/.dirs.tmp"; FILES="$TAX/.files.tmp"
list_dirs > "$DIRS"; list_files "$SCOPE" > "$FILES"
trap 'rm -f "$DIRS" "$FILES"' EXIT

awk -F'\t' -v plan="$PLAN" -v report="$REPORT" -v relink="$RELINK" '
  FILENAME == ARGV[1] {                       # the map
    if ($1 == "D") mapdir[++nd] = $2
    else if ($1 == "F") {
      name = $3; sub(/.*\//, "", name); k = name SUBSEP $2
      mcount[k]++; mpath[k] = $3; mfiles[++nm] = k; mrel[nm] = $3
    }
    next
  }
  FILENAME == ARGV[2] { have_dir[$0] = 1; next }   # folders on this drive
  {                                                 # files on this drive
    name = $2; sub(/.*\//, "", name); k = name SUBSEP $1
    occupied[$2] = k
    if (k in cands) cands[k] = cands[k] "\n" $2; else cands[k] = $2
    order[++ns] = k; spath[ns] = $2
  }
  END {
    for (i = 1; i <= nd; i++) if (!(mapdir[i] in have_dir)) { print "MKDIR\t" mapdir[i] > plan; mk++ }
    for (i = 1; i <= ns; i++) {
      k = order[i]; p = spath[i]
      if (k in done) continue
      if (!(k in mcount)) { unmapped[++nu] = p; continue }
      if (mcount[k] > 1) { amb[++na] = p; continue }
      done[k] = 1; dst = mpath[k]
      n = split(cands[k], c, "\n")
      at_dst = 0; for (j = 1; j <= n; j++) if (c[j] == dst) at_dst = 1
      if (at_dst) { same++; for (j = 1; j <= n; j++) if (c[j] != dst) dup[++ndup] = c[j]; print dst "\t" dst > relink; continue }
      if (dst in occupied) { conflict[++nc] = c[1] "  ->  " dst "  (destination holds a different file)"
                             for (j = 2; j <= n; j++) dup[++ndup] = c[j]; print dst "\t" c[1] > relink; continue }
      print "MOVE\t" c[1] "\t" dst > plan; mv++
      print dst "\t" c[1] > relink
      for (j = 2; j <= n; j++) dup[++ndup] = c[j]
    }
    for (i = 1; i <= nm; i++) if (!(mfiles[i] in cands)) missing[++nmi] = mrel[i]
    close(plan); close(relink)

    printf "Reorder report\n==============\n" > report
    printf "Already in place: %d\nTo move: %d\nFolders to create: %d\n", same, mv, mk > report
    printf "Conflicts (not moved): %d\nAmbiguous (same name+size twice in map, not moved): %d\n", nc, na > report
    printf "Extra copies on this drive (left alone): %d\nOn this drive but not in the map (left alone): %d\n", ndup, nu > report
    printf "In the map but not on this drive: %d\n", nmi > report
    sec("CONFLICTS", conflict, nc); sec("AMBIGUOUS", amb, na); sec("EXTRA COPIES", dup, ndup)
    sec("NOT IN MAP", unmapped, nu); sec("NOT ON THIS DRIVE (media you do not have)", missing, nmi)
    printf "%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", same, mv, mk, nc, na, ndup, nu, nmi
  }
  function sec(t, arr, n,   i) {
    if (!n) return
    printf "\n%s\n", t > report
    for (i = 1; i <= n; i++) printf "  %s\n", arr[i] > report
  }
' "$MAP" "$DIRS" "$FILES" > "$TAX/.counts.tmp"

[ -f "$PLAN" ] || : > "$PLAN"; [ -f "$RELINK" ] || : > "$RELINK"
IFS=$'\t' read -r SAME MV MK NC NA NDUP NU NMI < "$TAX/.counts.tmp"; rm -f "$TAX/.counts.tmp"

echo "Plan:   $PLAN"
echo "Report: $REPORT"
echo "Relink table: $RELINK"
echo "  already in place: $SAME | to move: $MV | folders to create: $MK"
echo "  conflicts: $NC | ambiguous: $NA | extra copies: $NDUP | not in map: $NU | not on this drive: $NMI"
echo "Nothing has been changed. To carry out the plan: apply_plan.sh \"$PLAN\""
