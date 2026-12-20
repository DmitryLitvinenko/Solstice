#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_BIN="/tmp/solstice_tests"

clang \
  -O0 -g \
  -fobjc-arc \
  -Wall -Wextra -Wno-unused-parameter \
  -I "$ROOT_DIR/src" \
  "$ROOT_DIR/tests/SolsticeTests.m" \
  "$ROOT_DIR/src/SnowSettings.m" \
  "$ROOT_DIR/src/WindowTracker.m" \
  "$ROOT_DIR/src/SnowPhysics.m" \
  -framework Cocoa \
  -framework CoreGraphics \
  -framework ServiceManagement \
  -o "$OUT_BIN"

"$OUT_BIN"
