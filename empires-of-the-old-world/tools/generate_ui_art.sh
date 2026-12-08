#!/usr/bin/env bash
# Regenerates the UI art (assets/ui/: font, frames, icons, portraits, backdrop,
# logo) and the interface theme (ui/themes/old_world_theme.tres). Deterministic:
# running it again produces identical files (checked by test_ui_art.gd).
# Portraits are cut from assets/placeholders: run generate_placeholders.sh first
# when the world art changes.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless --path . -s res://tools/generate_ui_art.gd -- --stage=images
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1
"$GODOT_BIN" --headless --path . -s res://tools/generate_ui_art.gd -- --stage=theme
