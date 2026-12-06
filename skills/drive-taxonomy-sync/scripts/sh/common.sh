#!/usr/bin/env bash
# Shared helpers. Sourced by the other scripts; not run directly.
# Sets ROOT (the media drive) and TAX (its _taxonomy folder).

MEDIA_EXTS="mov mp4 m4v mxf braw r3d ari arx crm mts m2ts avi mkv mpg mpeg dng cine nev \
wav aif aiff bwf mp3 m4a aac flac \
exr dpx tif tiff jpg jpeg png psd heic cr2 cr3 nef arw raf \
drp drt dra prproj fcpxml fcpxmld xml edl aaf otio omf srt"

list_drives() {
  for v in /Volumes/* /media/"${USER:-}"/* /run/media/"${USER:-}"/*; do
    [ -d "$v" ] || continue
    case "$v" in "/Volumes/Macintosh HD"|/Volumes/com.apple.*|/Volumes/Recovery|"/Volumes/Macintosh HD - Data") continue;; esac
    printf '%s\n' "$v"
  done
}

# ROOT from MEDIA_ROOT; otherwise ask in a terminal; otherwise list drives and stop.
resolve_root() {
  if [ -n "${MEDIA_ROOT:-}" ]; then
    ROOT="${MEDIA_ROOT%/}"
  else
    local drives=() d i n
    while IFS= read -r d; do drives+=("$d"); done < <(list_drives)
    if [ "${#drives[@]}" -eq 0 ]; then
      echo "No external drives found. Connect the drive or set MEDIA_ROOT=\"/path/to/drive\"." >&2; exit 1
    fi
    if [ -t 0 ]; then
      echo "Which drive?" >&2
      i=1; for d in "${drives[@]}"; do echo "  $i) $d" >&2; i=$((i+1)); done
      read -r -p "Number: " n
      if ! [[ "$n" =~ ^[0-9]+$ ]] || [ "$n" -lt 1 ] || [ "$n" -gt "${#drives[@]}" ]; then
        echo "Not a valid choice." >&2; exit 1
      fi
      ROOT="${drives[$((n-1))]}"
    else
      echo "No drive given. Connected drives:" >&2
      printf '  %s\n' "${drives[@]}" >&2
      echo "Re-run with MEDIA_ROOT=\"/Volumes/<name>\" in front of the command." >&2
      exit 1
    fi
  fi
  [ -d "$ROOT" ] || { echo "Drive not found: $ROOT" >&2; exit 1; }
  TAX="$ROOT/_taxonomy"
  echo "Drive: $ROOT" >&2
}

# Print "<size>\t<relative path>" for every file under ROOT, minus system/hidden items
# and the _taxonomy folder. With scope=media, only MEDIA_EXTS files.
list_files() {
  local scope="${1:-media}"
  (
    cd "$ROOT" || exit 1
    if find --version >/dev/null 2>&1; then
      find . -mindepth 1 \( -name '.*' -o -name '_taxonomy' -o -name '$RECYCLE.BIN' -o -name 'System Volume Information' \) -prune \
        -o -type f -printf '%s\t%P\n'
    else
      find . -mindepth 1 \( -name '.*' -o -name '_taxonomy' -o -name '$RECYCLE.BIN' -o -name 'System Volume Information' \) -prune \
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
      }' | LC_ALL=C sort -t$'\t' -k2
}

# Relative paths of all folders (same exclusions).
list_dirs() {
  ( cd "$ROOT" || exit 1
    find . -mindepth 1 \( -name '.*' -o -name '_taxonomy' -o -name '$RECYCLE.BIN' -o -name 'System Volume Information' \) -prune \
      -o -type d -print | sed -e 's|^\./||' ) | LC_ALL=C sort
}

DEFAULT_TEMPLATE="01_Docs
02_Footage
02_Footage/_Proxies
03_Audio
04_Graphics
05_Project-Files
06_Exports
07_Deliverables"

timestamp() { date -u +%Y%m%d-%H%M%S; }
