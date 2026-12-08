#!/usr/bin/env bash
# Shared helpers. Sourced by the other scripts; not run directly.

MEDIA_EXTS="mov mp4 m4v mxf braw r3d ari arx crm mts m2ts avi mkv mpg mpeg dng cine nev \
wav aif aiff bwf mp3 m4a aac flac \
exr dpx tif tiff jpg jpeg png psd heic cr2 cr3 nef arw raf \
drp drt dra xml edl aaf otio fcpxml srt cube"

VIDEO_EXTS="mov mp4 m4v mxf braw r3d ari arx crm mts m2ts avi mkv mpg mpeg cine nev"

DEFAULT_TEMPLATE="01_Docs
02_Footage
02_Footage/_Proxies
03_Audio
04_Graphics
05_Project-Files
06_Exports
07_Deliverables"

# Absolute path of an existing folder, without trailing slash.
abs_dir() { ( cd "$1" 2>/dev/null && pwd -P ) || { echo "Folder not found: $1" >&2; exit 1; }; }

# Print "<size>\t<path relative to $1>" for files under folder $1, skipping hidden
# files/folders, system folders and _collab. Scope "media" keeps MEDIA_EXTS only.
list_files() {
  local dir="$1" scope="${2:-media}"
  (
    cd "$dir" || exit 1
    if find --version >/dev/null 2>&1; then
      find . -mindepth 1 \( -name '.*' -o -name '_collab' -o -name '$RECYCLE.BIN' -o -name 'System Volume Information' \) -prune \
        -o -type f -printf '%s\t%P\n'
    else
      find . -mindepth 1 \( -name '.*' -o -name '_collab' -o -name '$RECYCLE.BIN' -o -name 'System Volume Information' \) -prune \
        -o -type f -exec stat -f "%z$(printf '\t')%N" {} + \
        | awk -F'\t' 'BEGIN { OFS = "\t" } { sub(/^\.\//, "", $2); print }'
    fi
  ) | awk -F'\t' -v scope="$scope" -v exts="$MEDIA_EXTS" '
      BEGIN { n = split(exts, e, /[ \t\n]+/); for (i = 1; i <= n; i++) if (e[i] != "") ok[e[i]] = 1 }
      {
        if (scope == "all") { print; next }
        name = $2; sub(/.*\//, "", name)
        if (index(name, ".") == 0) next
        ext = tolower(name); sub(/.*\./, "", ext)
        if (ext in ok) print
      }' | LC_ALL=C sort -t"$(printf '\t')" -k2
}

timestamp() { date -u +%Y%m%d-%H%M%S; }
