#!/usr/bin/env bash
# GitHub rejects any single file over 100 MB, so large files of the Unity iOS export are
# stored as 45 MB chunks under ios/_parts/ and reassembled here before the Xcode build.
# Usage: Tools/ci/restore_ios_large_files.sh [ios-dir]
set -euo pipefail

ROOT="${1:-ios}"
PARTS="$ROOT/_parts"

[ -d "$PARTS" ] || { echo "[restore] ERROR: $PARTS not found" >&2; exit 1; }

restored=0
while IFS= read -r target; do
  [ -n "$target" ] || continue
  rel="${target#$ROOT/}"
  if [ -f "$target" ]; then
    echo "[restore] already present: $rel ($(wc -c < "$target") bytes)"
    continue
  fi
  mkdir -p "$(dirname "$target")"
  : > "$target"
  count=0
  while IFS= read -r part; do
    cat "$part" >> "$target"
    count=$((count + 1))
  done < <(ls -1 "$PARTS/$rel".part* 2>/dev/null | sort)
  echo "[restore] $rel <- $count chunks, $(wc -c < "$target") bytes"
  restored=$((restored + 1))
done < <(find "$PARTS" -type f -name '*.part*' | sed -E 's/\.part[0-9]+$//' | sort -u)

if [ "$restored" -eq 0 ]; then
  echo "[restore] ERROR: no chunks found under $PARTS" >&2
  exit 1
fi
echo "[restore] restored $restored file(s)"
