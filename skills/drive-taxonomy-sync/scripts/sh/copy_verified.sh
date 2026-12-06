#!/usr/bin/env bash
# Copy a folder (e.g. footage) and verify every file by checksum.
# Usage: copy_verified.sh <source_folder> <dest_folder>
# The contents of source end up inside dest (rsync "src/" -> "dest/").
set -euo pipefail

SRC="${1%/}"; DST="${2%/}"
[ -d "$SRC" ] || { echo "Source not found: $SRC" >&2; exit 1; }
mkdir -p "$DST"

echo "Copying $SRC -> $DST"
rsync -a --progress --exclude '.DS_Store' --exclude '._*' "$SRC/" "$DST/"

hashlist() { # prints "<md5>  <relative path>" sorted
  ( cd "$1" && find . -type f ! -name '.DS_Store' ! -name '._*' -print0 \
    | while IFS= read -r -d '' f; do
        if command -v md5sum >/dev/null 2>&1; then h=$(md5sum "$f" | cut -d' ' -f1)
        else h=$(md5 -q "$f"); fi
        printf '%s  %s\n' "$h" "${f#./}"
      done | LC_ALL=C sort -k2 )
}

echo "Verifying checksums (this reads every file on both sides)..."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
hashlist "$SRC" > "$TMP/src"
# only compare files that came from source
hashlist "$DST" > "$TMP/dst_all"
awk 'NR==FNR{want[substr($0,35)]=1; next} (substr($0,35) in want)' "$TMP/src" "$TMP/dst_all" > "$TMP/dst"

if diff -q "$TMP/src" "$TMP/dst" >/dev/null; then
  echo "VERIFIED: $(wc -l < "$TMP/src" | tr -d ' ') files match."
else
  echo "MISMATCH — these files differ or are missing:" >&2
  diff "$TMP/src" "$TMP/dst" | grep '^[<>]' >&2 || true
  exit 2
fi
