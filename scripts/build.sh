#!/usr/bin/env bash
# Build the Cupra Autonomy Studio.
# Usage: scripts/build.sh [dev|release]
#
# Produces: studio/bin/studio[_release]  (+ cimgui.so alongside)
# The whole product ships as: a ~350KB Nim binary + a ~1.2MB cimgui.so.
set -euo pipefail

MODE="${1:-dev}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/studio"

echo "==> Cupra Autonomy Studio — $MODE build"

if ! command -v nimble >/dev/null 2>&1; then
  echo "ERROR: nimble not found. Install Nim: https://nim-lang.org/install.html"
  exit 1
fi

# 1. Build the cimgui shared library (needed by nimgl's ImGui impl).
CIMGUI_SRC="${NIMBLE_DIR:-$HOME/.nimble}/pkgs2"/nimgui-*/nimgl/private/cimgui 2>/dev/null || true
# nimgui doesn't bundle cimgui sources; nimgl does:
CIMGUI_SRC="$(find "${NIMBLE_DIR:-$HOME/.nimble}/pkgs2" -maxdepth 4 \
              -path '*/nimgl-*/nimgl/private/cimgui/Makefile' -print -quit 2>/dev/null \
              | xargs -r dirname)"
if [ -z "${CIMGUI_SRC}" ] || [ ! -f "${CIMGUI_SRC}/Makefile" ]; then
  echo "WARN: nimgl cimgui sources not found; ImGui bindings will fail to load."
  echo "      Install nimgl first: nimble install nimgl"
else
  echo "==> building cimgui.so from ${CIMGUI_SRC}"
  make -C "${CIMGUI_SRC}" -j"$(nproc)" 2>&1 | tail -1
  cp "${CIMGUI_SRC}/cimgui.so" bin/cimgui.so 2>/dev/null || true
fi

# 2. Compile the Nim binary.
mkdir -p bin
case "$MODE" in
  dev)
    echo "==> dev build (fast compile, debug info)"
    nim c -o:bin/studio src/studio_app.nim
    ;;
  release)
    echo "==> release build (optimized, LTO, small binary)"
    nim c -d:release -d:lto --opt:size -o:bin/studio_release src/studio_app.nim
    ;;
  *)
    echo "Unknown mode: $MODE"; exit 1
    ;;
esac

## cimgui.so must sit next to the binary (rpath is `.` = current dir).
## The release path above already copies it; ensure it's present for dev too.
if [ ! -f bin/cimgui.so ]; then
  echo "WARN: bin/cimgui.so missing — the binary will fail to load ImGui."
  echo "      Run: nimble install nimgl, then re-run this script."
fi

echo "==> done."
ls -lh bin/ | grep -E "studio|cimgui"
