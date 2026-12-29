#!/usr/bin/env bash
# GitHub rejects any single file over 100 MB, so large files of the Unity iOS export are
# stored as 45 MB chunks under ios/_parts/ and reassembled here before the Xcode build:
#   ios/_parts/<relative path>.part000..partNNN  ->  ios/<relative path>
# Usage: Tools/ci/restore_ios_large_files.sh [ios-dir]
set -euo pipefail

ROOT="${1:-ios}"
PARTS="$ROOT/_parts"

[ -d "$PARTS" ] || { echo "[restore] ERROR: $PARTS not found" >&2; exit 1; }

found=0
restored=0
while IFS= read -r base; do
  [ -n "$base" ] || continue
  rel="${base#"$PARTS"/}"
  target="$ROOT/$rel"
  found=$((found + 1))
  if [ -f "$target" ]; then
    echo "[restore] already present: $rel ($(wc -c < "$target") bytes)"
    continue
  fi
  mkdir -p "$(dirname "$target")"
  : > "$target"
  count=0
  while IFS= read -r part; do
    [ -n "$part" ] || continue
    cat "$part" >> "$target"
    count=$((count + 1))
  done < <(ls -1 "$base".part* 2>/dev/null | sort)
  if [ "$count" -eq 0 ]; then
    echo "[restore] ERROR: no chunks for $rel" >&2
    rm -f "$target"
    exit 1
  fi
  echo "[restore] $rel <- $count chunks, $(wc -c < "$target") bytes"
  restored=$((restored + 1))
done < <(find "$PARTS" -type f -name '*.part*' | sed -E 's/\.part[0-9]+$//' | sort -u)

if [ "$found" -eq 0 ]; then
  echo "[restore] ERROR: no chunks found under $PARTS" >&2
  exit 1
fi
echo "[restore] restored $restored of $found file(s)"
