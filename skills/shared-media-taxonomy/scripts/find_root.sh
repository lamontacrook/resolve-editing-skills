#!/usr/bin/env bash
# Sourced by the other scripts. Sets ROOT to the media drive the user picks.
# - If MEDIA_ROOT is set, use it (Claude sets this after asking the user).
# - Otherwise, when run in a terminal, list mounted drives and ask.
# - Otherwise (no terminal to ask in), list the drives and stop.

list_drives() {
  for v in /Volumes/* /media/"${USER:-}"/* ; do
    [ -d "$v" ] || continue
    case "$v" in "/Volumes/Macintosh HD"|/Volumes/com.apple.*|/Volumes/Recovery) continue;; esac
    printf '%s\n' "$v"
  done
}

if [ -n "${MEDIA_ROOT:-}" ]; then
  ROOT="${MEDIA_ROOT%/}"
else
  drives=()
  while IFS= read -r d; do drives+=("$d"); done < <(list_drives)
  if [ "${#drives[@]}" -eq 0 ]; then
    echo "No external drives found. Plug in your media SSD, or set MEDIA_ROOT=/path/to/drive." >&2
    exit 1
  fi
  if [ -t 0 ]; then
    echo "Which drive is your media drive?" >&2
    i=1; for d in "${drives[@]}"; do echo "  $i) $d" >&2; i=$((i+1)); done
    read -r -p "Number: " n
    if ! [[ "$n" =~ ^[0-9]+$ ]] || [ "$n" -lt 1 ] || [ "$n" -gt "${#drives[@]}" ]; then
      echo "Not a valid choice." >&2; exit 1
    fi
    ROOT="${drives[$((n-1))]}"
  else
    echo "Media drive not specified. Mounted drives:" >&2
    printf '  %s\n' "${drives[@]}" >&2
    echo "Re-run with MEDIA_ROOT=\"/Volumes/<name>\" in front of the command." >&2
    exit 1
  fi
fi

[ -d "$ROOT" ] || { echo "Drive not found: $ROOT" >&2; exit 1; }
echo "Using media drive: $ROOT" >&2
