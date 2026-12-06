#!/usr/bin/env bash
# Sourced by the other scripts. Sets ROOT to the media drive, whatever it is named.
# Order: $MEDIA_ROOT if set -> the one mounted volume containing the marker file.
MARKER=".media_taxonomy_root"

if [ -n "${MEDIA_ROOT:-}" ]; then
  ROOT="${MEDIA_ROOT%/}"
else
  found=()
  for v in /Volumes/* /media/"${USER:-}"/* /mnt/*; do
    [ -f "$v/$MARKER" ] && found+=("$v")
  done
  if [ "${#found[@]}" -eq 1 ]; then
    ROOT="${found[0]}"
  elif [ "${#found[@]}" -eq 0 ]; then
    echo "No media drive found. Run: bash scripts/init_drive.sh /Volumes/<YourSSD>" >&2
    exit 1
  else
    echo "More than one media drive is mounted: ${found[*]}" >&2
    echo "Pick one with MEDIA_ROOT=/Volumes/<name> before the command." >&2
    exit 1
  fi
fi

[ -d "$ROOT" ] || { echo "Media drive not found at $ROOT" >&2; exit 1; }
