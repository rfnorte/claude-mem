#!/usr/bin/env bash
# Regenerates the placeholder art (assets/placeholders/*.png) and the terrain
# TileSet (assets/tilesets/terrain_tileset.tres). Deterministic: running it
# again produces identical files (checked by test_placeholder_art.gd).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless --path . -s res://tools/generate_placeholders.gd -- --stage=images
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1
"$GODOT_BIN" --headless --path . -s res://tools/generate_placeholders.gd -- --stage=tileset
