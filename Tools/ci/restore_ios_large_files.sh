#!/usr/bin/env bash
# GitHub rejects any single file over 100 MB, so three files of the Unity iOS export are
# stored as 45 MB chunks under ios/_parts/ and reassembled here before the Xcode build:
#   Data/resources.assets, Data/resources.assets.resS, Libraries/libiPhone-lib.a
# Usage: Tools/ci/restore_ios_large_files.sh [ios-dir]
set -euo pipefail

ROOT="${1:-ios}"

restore() {
  local target="$1"
  local pattern="$2"
  if [ -f "$target" ]; then
    echo "[restore] already present: $target ($(wc -c < "$target") bytes)"
    return
  fi
  local parts=()
  while IFS= read -r line; do parts+=("$line"); done < <(ls -1 $pattern 2>/dev/null | sort)
  if [ "${#parts[@]}" -eq 0 ]; then
    echo "[restore] ERROR: no chunks match $pattern" >&2
    exit 1
  fi
  : > "$target"
  local part
  for part in "${parts[@]}"; do
    cat "$part" >> "$target"
  done
  echo "[restore] $target <- ${#parts[@]} chunks, $(wc -c < "$target") bytes"
}

restore "$ROOT/Data/resources.assets" "$ROOT/_parts/Data/resources.assets.part*"
restore "$ROOT/Data/resources.assets.resS" "$ROOT/_parts/Data/resources.assets.resS.part*"
restore "$ROOT/Libraries/libiPhone-lib.a" "$ROOT/_parts/Libraries/libiPhone-lib.a.part*"
