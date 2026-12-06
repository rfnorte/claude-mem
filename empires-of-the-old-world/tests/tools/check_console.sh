#!/usr/bin/env bash
# Console gate (TESTING_STRATEGY §6): import, dependency lint, full test suite and
# an automated smoke run of the real game. Fails when any step fails or when the
# console shows an engine/script ERROR or WARNING, a "[WARN]"/"[ERROR]" log line,
# or leaked objects at exit.
# Usage: tests/tools/check_console.sh   (GODOT_BIN overrides the binary)
set -uo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
OUT_DIR="$(mktemp -d)"
trap 'rm -rf "$OUT_DIR"' EXIT
PATTERN='^(SCRIPT |USER )?(ERROR|WARNING):|\[(ERROR|WARN)\]|GUT (ERROR|WARNING)|leaked|Parse Error'
failed=0

run_step() {
	local name="$1"; shift
	echo "== $name"
	"$@" >"$OUT_DIR/$name.log" 2>&1
	local status=$?
	if [ $status -ne 0 ]; then
		echo "   FAILED (exit $status)"; tail -n 40 "$OUT_DIR/$name.log"; failed=1
	fi
	if grep -nE "$PATTERN" "$OUT_DIR/$name.log" >"$OUT_DIR/$name.hits"; then
		echo "   console issues:"; head -n 40 "$OUT_DIR/$name.hits"; failed=1
	fi
	[ $status -eq 0 ] && [ ! -s "$OUT_DIR/$name.hits" ] && echo "   ok"
}

run_step import "$GODOT_BIN" --headless --path . --import
run_step lint "$GODOT_BIN" --headless --path . -s res://tests/tools/lint_deps.gd
run_step tests tests/tools/run_tests.sh
run_step smoke "$GODOT_BIN" --headless --path . -- --smoke-test --settings=user://smoke_settings.cfg

if [ $failed -ne 0 ]; then
	echo "check_console: FAILED"; exit 1
fi
echo "check_console: all clean"
