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
  "$ROOT_DIR/src/WinterAudioEngine.m" \
  "$ROOT_DIR/src/WinterScene.m" \
  "$ROOT_DIR/src/WinterSceneEntities.m" \
  "$ROOT_DIR/src/MetalSnowRenderer.m" \
  "$ROOT_DIR/src/SnowOverlayView.m" \
  "$ROOT_DIR/src/SnowOverlayView+Cat.m" \
  "$ROOT_DIR/src/SnowOverlayView+Vehicles.m" \
  -framework Cocoa \
  -framework CoreGraphics \
  -framework QuartzCore \
  -framework Metal \
  -framework AVFoundation \
  -framework ServiceManagement \
  -o "$OUT_BIN"

"$OUT_BIN"
