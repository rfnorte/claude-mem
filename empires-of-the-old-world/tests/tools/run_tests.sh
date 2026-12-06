#!/usr/bin/env bash
# Runs the full GUT suite headless. Exit code != 0 on any failing test or on a
# test script that fails to load (GUT itself only warns and skips those).
# Usage: tests/tools/run_tests.sh [extra GUT args]   (GODOT_BIN overrides the binary)
set -uo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
LOG_FILE="$(mktemp)"
trap 'rm -f "$LOG_FILE"' EXIT

"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1
"$GODOT_BIN" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json "$@" 2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}

if grep -qE "SCRIPT ERROR|Parse Error|Ignoring script .* does not extend GutTest" "$LOG_FILE"; then
	echo "run_tests: a test script failed to load (see output above)" >&2
	exit 1
fi
exit "$status"
