#!/usr/bin/env bash
# Check your copy of a project's media against a collaborator's manifest. Changes nothing.
# Usage: check_project.sh <manifest.tsv> <your project folder> [more folders...]
#   Give every folder on your drives that holds this project's media (it may be split
#   across drives); each must use the project's subfolder layout.
# Writes into <first folder>/_collab/checks/:
#   report-<ts>.txt     what's in place, misplaced, missing, ambiguous and extra. When the
#                       manifest marks what is on the shared timeline, missing files are split:
#                       needed by the timeline / video not on the timeline / other files
#   plan-<ts>.tsv       moves that put misplaced files where the manifest has them
#                       (only within the same folder, never across drives); run with apply_plan.sh
#   mappings-<ts>.txt   the Path Mapping entries to add in DaVinci Resolve
# Files are matched by name + size.
set -euo pipefail
source "$(dirname "$0")/common.sh"

[ $# -ge 2 ] || { echo "Usage: $0 <manifest.tsv> <your project folder> [more folders...]" >&2; exit 1; }
MANIFEST="$1"; shift
[ -f "$MANIFEST" ] || { echo "Manifest not found: $MANIFEST" >&2; exit 1; }
tr -d '\r' < "$MANIFEST" | head -1 | grep -q '^#COLLAB-MANIFEST' || { echo "Not a project manifest: $MANIFEST" >&2; exit 1; }

LOCS=(); for f in "$@"; do LOCS+=("$(abs_dir "$f")"); done
OUTDIR="${LOCS[0]}/_collab/checks"; mkdir -p "$OUTDIR"
TS="$(timestamp)"
REPORT="$OUTDIR/report-$TS.txt"; PLAN="$OUTDIR/plan-$TS.tsv"; MAPS="$OUTDIR/mappings-$TS.txt"
SCOPE="$(tr -d '\r' < "$MANIFEST" | awk -F'\t' '$1 == "#scope" { print $2 }')"; SCOPE="${SCOPE:-media}"

LOCAL="$OUTDIR/.local.tmp"; LOCLIST="$OUTDIR/.locs.tmp"; trap 'rm -f "$LOCAL" "$LOCLIST"' EXIT
: > "$LOCAL"; : > "$LOCLIST"
j=1; for l in "${LOCS[@]}"; do
  printf '%d\t%s\n' "$j" "$l" >> "$LOCLIST"
  list_files "$l" "$SCOPE" | awk -F'\t' -v j="$j" '{ print j "\t" $1 "\t" $2 }' >> "$LOCAL"
  j=$((j+1))
done

tr -d '\r' < "$MANIFEST" | awk -F'\t' -v plan="$PLAN" -v report="$REPORT" -v maps="$MAPS" -v loclist="$LOCLIST" -v localf="$LOCAL" -v vexts="$VIDEO_EXTS" '
  function base(p) { sub(/.*\//, "", p); return p }
  function seg(p)  { return (index(p, "/") ? substr(p, 1, index(p, "/") - 1) : "") }
  function isvideo(p,   e) { e = tolower(base(p)); if (index(e, ".") == 0) return 0; sub(/.*\./, "", e); return (e in vx) }
  function gb(b) { return sprintf("%.1f GB", b / 1000000000) }
  BEGIN {
    nv = split(vexts, ve, /[ \t\n]+/); for (i = 1; i <= nv; i++) if (ve[i] != "") vx[ve[i]] = 1
    while ((getline line < loclist) > 0) { split(line, a, "\t"); L[a[1]] = a[2]; nl++ }
    while ((getline line < localf) > 0) {
      split(line, a, "\t"); j = a[1]; sz = a[2]; rel = a[3]
      at[j SUBSEP rel] = sz; k = base(rel) SUBSEP sz
      cn[k]++; cj[k, cn[k]] = j; cr[k, cn[k]] = rel
      ln++; lj[ln] = j; lr[ln] = rel
    }
  }
  $1 == "#project" { project = $2 }
  $1 == "#by" { by = $2 }
  $1 == "#timelines" { tls = $2; hasT = 1 }
  $1 == "R" { R[$2] = $3; nr++ }
  $1 == "F" {
    nf++; fi_[nf] = $2; fs[nf] = $3; fr[nf] = $4; ft[nf] = ($5 == "T")
    k = base($4) SUBSEP $3; mc[k]++
  }
  END {
    for (i = 1; i <= nf; i++) {
      ri = fi_[i]; sz = fs[i]; rel = fr[i]; k = base(rel) SUBSEP sz; found = 0
      for (j = 1; j <= nl; j++) if ((j SUBSEP rel) in at && at[j SUBSEP rel] == sz) { found = j; break }
      if (found) { ok++; used[found SUBSEP rel] = 1; place(ri, rel, found); continue }
      if (mc[k] > 1) { amb[++na] = rel; continue }
      moved = 0
      for (c = 1; c <= cn[k]; c++) {
        j = cj[k, c]; src = cr[k, c]
        if ((j SUBSEP src) in used) continue
        if ((j SUBSEP rel) in at) { conf[++nc] = L[j] "/" src "  ->  " rel "  (that spot holds a different file)"; used[j SUBSEP src] = 1; moved = -1; break }
        print "MOVE\t" L[j] "/" src "\t" L[j] "/" rel > plan
        mv++; mis[mv] = L[j] "/" src "  ->  " rel; used[j SUBSEP src] = 1; place(ri, rel, j); moved = 1; break
      }
      if (moved == 0) {
        nm++
        if (!hasT) miss[nm] = rel
        else if (ft[i]) missT[++nmt] = rel
        else if (isvideo(rel)) { missV[++nmv] = rel "  (" gb(sz) ")"; bytesV += sz }
        else missO[++nmo] = rel
      }
    }
    for (n = 1; n <= ln; n++) if (!((lj[n] SUBSEP lr[n]) in used)) extra[++ne] = L[lj[n]] "/" lr[n]
    close(plan)

    # Path mapping suggestions: one per manifest folder, or per subfolder when split.
    for (r = 1; r <= nr; r++) {
      cnt = 0; for (j = 1; j <= nl; j++) if ((r SUBSEP j) in rj) { cnt++; only = j }
      if (cnt == 0) continue
      if (cnt == 1) { map[++nmap] = R[r] "\t" L[only]; continue }
      for (s in segs) {
        split(s, sp, SUBSEP); if (sp[1] != r) continue
        c2 = 0; for (j = 1; j <= nl; j++) if ((r SUBSEP sp[2] SUBSEP j) in rsj) { c2++; o2 = j }
        if (c2 > 1) { splitwarn[++nsw] = R[r] "/" sp[2]; continue }
        if (sp[2] == "") map[++nmap] = R[r] "\t" L[o2] "\t(files at the top of the project folder)"
        else map[++nmap] = R[r] (index(R[r], "\\") ? "\\" : "/") sp[2] "\t" L[o2] "/" sp[2]
      }
    }

    printf "Project media check: %s (manifest by %s)\n", project, (by == "" ? "?" : by) > report
    printf "================================================\n" > report
    printf "In place: %d\nMisplaced, can be moved into place: %d\nMissing (you do not have them): %d\n", ok, mv, nm > report
    if (hasT) {
      printf "  of those, on the timeline (%s), needed: %d\n", tls, nmt > report
      printf "  video NOT on the timeline, ask before requesting: %d (%s)\n", nmv, gb(bytesV) > report
      printf "  other files not on the timeline: %d\n", nmo > report
    }
    printf "Conflicts (not moved): %d\nAmbiguous (same name and size twice in the manifest): %d\nExtra files not in the manifest (left alone): %d\n", nc, na, ne > report
    sec2("MISPLACED (moves are in the plan file)", mis, mv); if (!hasT) sec2("MISSING", miss, nm)
    else {
      sec2("MISSING, ON THE TIMELINE (needed to open the cut: ask the sender for these)", missT, nmt)
      sec2("MISSING VIDEO, NOT ON THE TIMELINE (not needed for the cut: ask this person whether they want it before requesting it)", missV, nmv)
      sec2("MISSING, OTHER FILES NOT ON THE TIMELINE", missO, nmo)
    }
    sec2("CONFLICTS", conf, nc); sec2("AMBIGUOUS", amb, na); sec2("EXTRA", extra, ne)
    sec2("SPLIT ACROSS DRIVES BELOW THIS FOLDER (keep each subfolder on one drive, or map deeper folders by hand)", splitwarn, nsw)

    printf "DaVinci Resolve Path Mapping for this project\n" > maps
    printf "Add one entry per line: collaborator path  ->  your path\n\n" > maps
    for (m = 1; m <= nmap; m++) { split(map[m], mp, "\t"); printf "%s\n    ->  %s%s\n\n", mp[1], mp[2], (mp[3] == "" ? "" : "   " mp[3]) > maps }
    if (!nmap) printf "(nothing found yet, so no mappings)\n" > maps
    printf "%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%d\n", ok, mv, nm, nc, na, ne, nmap, nsw, hasT + 0, nmt, nmv, gb(bytesV), nmo
  }
  function place(ri, rel, j) { rj[ri SUBSEP j] = 1; rsj[ri SUBSEP seg(rel) SUBSEP j] = 1; segs[ri SUBSEP seg(rel)] = 1 }
  function sec2(t, arr, n,   i) { if (!n) return; printf "\n%s\n", t > report; for (i = 1; i <= n; i++) printf "  %s\n", arr[i] > report }
' > "$OUTDIR/.counts.tmp"

[ -f "$PLAN" ] || : > "$PLAN"
IFS=$'\t' read -r OK MV NM NC NA NE NMAP NSW HAST NMT NMV GBV NMO < "$OUTDIR/.counts.tmp"; rm -f "$OUTDIR/.counts.tmp"

echo "Report:   $REPORT"
echo "Mappings: $MAPS"
echo "  in place: $OK | misplaced: $MV | missing: $NM | conflicts: $NC | ambiguous: $NA | extra: $NE"
if [ "$HAST" -eq 1 ]; then
  echo "  missing, on the timeline (needed): $NMT | missing video not on the timeline (ask first): $NMV ($GBV) | other: $NMO"
elif [ "$NM" -gt 0 ]; then
  echo "  note: this manifest does not say what is on the timeline, so ask about every missing video."
fi
[ "$NSW" -gt 0 ] && echo "  warning: $NSW subfolder(s) are split across drives; see the report"
if [ "$MV" -gt 0 ]; then
  echo "Move plan: $PLAN"
  echo "Nothing has been changed. To move the misplaced files after confirming: apply_plan.sh \"$PLAN\""
else
  echo "Nothing to move."
fi
