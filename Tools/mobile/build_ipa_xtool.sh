#!/usr/bin/env bash
# Builds an unsigned IPA from the Unity-exported Xcode project with xtool.
#
# The "using-xtool" skill describes xtool dev build --ipa for SwiftPM packages; the Unity
# export is an Xcode project (.xcodeproj), so this script needs xtool 2.x, which added
# Xcode project support (xtool 1.x only builds SwiftPM packages).
#
# Requirements:
#   macOS: Xcode installed and selected (xcode-select). No Apple login is needed for an
#          unsigned IPA. This is the supported way to get the IPA.
#   Linux/WSL: see Docs/MOBILE_BUILD.md (needs Xcode.xip; not usable for this Unity export
#          because its GameAssembly phase runs macOS-only IL2CPP binaries).
#
# Usage:
#   Tools/mobile/build_ipa_xtool.sh [project-dir] [output-dir] [scheme]
# Defaults: Builds/iOS  Builds/IPA  Unity-iPhone
set -euo pipefail

XTOOL_VERSION="${XTOOL_VERSION:-2.0.0-beta.4}"
PROJECT_DIR="${1:-Builds/iOS}"
OUTPUT_DIR="${2:-Builds/IPA}"
SCHEME="${3:-Unity-iPhone}"

say() { printf '[xtool-ipa] %s\n' "$*"; }
fail() { printf '[xtool-ipa] ERROR: %s\n' "$*" >&2; exit 1; }

[ -d "$PROJECT_DIR/Unity-iPhone.xcodeproj" ] || fail \
  "Unity Xcode project not found at $PROJECT_DIR/Unity-iPhone.xcodeproj. Export it first: StarClick -> Mobile -> Build iOS Xcode Project."
PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"
mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"

# --- 1. Locate or download the xtool CLI -----------------------------------------------
install_xtool() {
  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/xtool-cli/$XTOOL_VERSION"
  local bin="$cache/xtool"
  if [ -x "$bin" ]; then echo "$bin"; return; fi
  mkdir -p "$cache"
  local os arch url
  os="$(uname -s)"
  arch="$(uname -m)"
  case "$os" in
    Darwin)
      url="https://github.com/xtool-org/xtool/releases/download/${XTOOL_VERSION}/xtool.app.zip"
      say "Downloading xtool $XTOOL_VERSION for macOS..." >&2
      curl -fsSL --retry 3 -o "$cache/xtool.app.zip" "$url" >&2
      rm -rf "$cache/extracted"
      mkdir -p "$cache/extracted"
      unzip -q -o "$cache/xtool.app.zip" -d "$cache/extracted" >&2
      local app
      app="$(find "$cache/extracted" -maxdepth 2 -name 'xtool.app' -type d | head -n 1)"
      [ -n "$app" ] || { echo "xtool.app missing from archive" >&2; return 1; }
      xattr -dr com.apple.quarantine "$app" 2>/dev/null || true
      # IMPORTANT: Contents/MacOS/xtool starts the GUI unless XTL_CLI=1 is set (it would
      # hang headless CI forever). The bundle's Resources/bin/xtool wrapper sets XTL_CLI=1
      # but derives the app path by stripping at the first ".app", which breaks when an
      # extraction directory contains ".app" in its name — so set XTL_CLI=1 ourselves.
      printf '#!/usr/bin/env bash\nexport XTL_CLI=1\nexec "%s/Contents/MacOS/xtool" "$@"\n' "$app" > "$bin"
      chmod +x "$bin"
      ;;
    Linux)
      case "$arch" in
        x86_64) url="https://github.com/xtool-org/xtool/releases/download/${XTOOL_VERSION}/xtool-x86_64.AppImage" ;;
        aarch64|arm64) url="https://github.com/xtool-org/xtool/releases/download/${XTOOL_VERSION}/xtool-aarch64.AppImage" ;;
        *) echo "Unsupported architecture: $arch" >&2; return 1 ;;
      esac
      say "Downloading xtool $XTOOL_VERSION for Linux..." >&2
      curl -fsSL --retry 3 -o "$cache/xtool.AppImage" "$url" >&2
      chmod +x "$cache/xtool.AppImage"
      # The AppImage needs FUSE; APPIMAGE_EXTRACT_AND_RUN works without it (WSL, containers).
      printf '#!/usr/bin/env bash\nexport APPIMAGE_EXTRACT_AND_RUN="${APPIMAGE_EXTRACT_AND_RUN:-1}"\nexec "%s" "$@"\n' \
        "$cache/xtool.AppImage" > "$bin"
      chmod +x "$bin"
      ;;
    *)
      echo "Unsupported OS: $os (xtool runs on macOS and Linux/WSL)" >&2
      return 1
      ;;
  esac
  echo "$bin"
}

# Runs a command with a hard time limit (seconds); kills it if it does not return in time.
run_with_timeout() {
  local secs="$1"; shift
  "$@" &
  local pid=$!
  ( sleep "$secs"; kill -9 "$pid" 2>/dev/null ) &
  local watcher=$!
  local rc=0
  wait "$pid" || rc=$?
  kill "$watcher" 2>/dev/null || true
  return "$rc"
}

if [ -n "${XTOOL:-}" ] && [ -x "${XTOOL}" ]; then
  XTOOL_BIN="$XTOOL"
elif command -v xtool >/dev/null 2>&1; then
  XTOOL_BIN="$(command -v xtool)"
else
  XTOOL_BIN="$(install_xtool)" || fail "Could not obtain xtool $XTOOL_VERSION."
fi
VERSION_TEXT="$(run_with_timeout 30 "$XTOOL_BIN" --version 2>/dev/null | head -n 1 || true)"
say "xtool: ${VERSION_TEXT:-unknown} ($XTOOL_BIN)"

# --- 2. Toolchain / Xcode checks --------------------------------------------------------
case "$(uname -s)" in
  Darwin)
    command -v xcodebuild >/dev/null 2>&1 || fail \
      "Xcode is not installed. Install Xcode from the Mac App Store, then run: sudo xcode-select -s /Applications/Xcode.app"
    say "Xcode: $(xcodebuild -version 2>/dev/null | head -n 1 || echo 'unknown')"
    ;;
  Linux)
    if ! "$XTOOL_BIN" xcode status 2>/dev/null | grep -q "Xcode status: installed"; then
      fail "xtool has no Xcode on Linux/WSL. Download Xcode.xip from https://developer.apple.com/download/all/?q=Xcode with your Apple ID, then run: xtool xcode install /path/to/Xcode.xip"
    fi
    ;;
esac

# --- 3. xtool.yml (project + scheme) ----------------------------------------------------
if [ ! -f "$PROJECT_DIR/xtool.yml" ]; then
  cat > "$PROJECT_DIR/xtool.yml" <<YML
version: 1
project: Unity-iPhone.xcodeproj
scheme: $SCHEME
YML
fi

# --- 4. Build with xtool ----------------------------------------------------------------
LOG="$OUTPUT_DIR/xtool-console.log"
STATUS_FILE="$OUTPUT_DIR/xtool-exit-code.txt"
rm -f "$STATUS_FILE"
say "Building '$SCHEME' (Release) with xtool. IL2CPP compiles hundreds of generated C++ files; the first build is slow, cached objects make the next ones much faster."

if [ "$(uname -s)" = "Darwin" ] && command -v script >/dev/null 2>&1; then
  # `script` gives xtool a pseudo-terminal so its progress is streamed line by line to the
  # CI log (and saved to the transcript) instead of sitting in block-buffered stdout.
  (
    cd "$PROJECT_DIR"
    script -q "$LOG" bash -c '"$1" dev build --configuration release --ipa --scheme "$2"; echo $? > "$3"' \
      _ "$XTOOL_BIN" "$SCHEME" "$STATUS_FILE"
  ) || true
else
  (
    cd "$PROJECT_DIR"
    set +e
    "$XTOOL_BIN" dev build --configuration release --ipa --scheme "$SCHEME" 2>&1 | tee "$LOG"
    echo "${PIPESTATUS[0]}" > "$STATUS_FILE"
  ) || true
fi

STATUS="$(cat "$STATUS_FILE" 2>/dev/null || echo 1)"
[ "$STATUS" = "0" ] || fail "xtool dev build failed (exit $STATUS). Log: $LOG"
[ -f "$LOG" ] && say "xtool build finished, log: $LOG"

IPA=""
if [ -f "$LOG" ]; then
  IPA="$(tr -d '\r' < "$LOG" | grep -E '^Wrote to .*\.ipa' | tail -n 1 | sed -E 's/^Wrote to //' || true)"
fi
if [ -n "$IPA" ] && [ "${IPA#/}" = "$IPA" ]; then
  IPA="$PROJECT_DIR/$IPA"
fi
if [ -z "$IPA" ] || [ ! -f "$IPA" ]; then
  IPA="$(find "$PROJECT_DIR" .. -maxdepth 6 -name '*.ipa' -type f -print 2>/dev/null | xargs -r ls -t 2>/dev/null | head -n 1 || true)"
fi
[ -n "$IPA" ] && [ -f "$IPA" ] || fail "xtool finished but no .ipa was found under $PROJECT_DIR. Log: $LOG"

cp -f "$IPA" "$OUTPUT_DIR/StarClick-unsigned.ipa"
say "IPA written to $OUTPUT_DIR/StarClick-unsigned.ipa (from $IPA)"
say "The IPA is unsigned. Install it with your sideloading tool, or sign it on a Mac (Xcode, or 'xtool dev build --ipa --sign' after 'xtool auth login')."
