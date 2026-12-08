#!/usr/bin/env bash
# Visual QA screenshots of the isometric world (WorldCapture) at several resolutions.
# Usage: tools/capture_world.sh <out_dir> [resolutions...] [-- extra game args]
# Example: tools/capture_world.sh /tmp/shots 1280x720 1920x1080 -- --map-template=test_pattern --map-size=48
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
OUT="${1:?output directory required}"; shift
RESOLUTIONS=()
while [[ $# -gt 0 && "$1" != "--" ]]; do RESOLUTIONS+=("$1"); shift; done
[[ "${1:-}" == "--" ]] && shift
[[ ${#RESOLUTIONS[@]} -eq 0 ]] && RESOLUTIONS=(1280x720 1920x1080)
mkdir -p "$OUT"
SETTINGS="$(mktemp --suffix=.cfg)"
trap 'rm -f "$SETTINGS"' EXIT
for res in "${RESOLUTIONS[@]}"; do
  w="${res%x*}"; h="${res#*x}"
  echo "[capture] ${res}"
  # The game applies its own window settings, so the resolution goes in a throw-away settings file.
  printf '[meta]\nschema_version=1\n[display]\nresolution=Vector2i(%d, %d)\nvsync=false\n' "$w" "$h" > "$SETTINGS"
  timeout 300 xvfb-run -a -s "-screen 0 ${w}x${h}x24" \
    "$GODOT" --path . --rendering-driver opengl3 --audio-driver Dummy --resolution "$res" \
    -- --capture="$(realpath "$OUT")" --settings="$SETTINGS" --saves=user://capture_saves "$@"
done
