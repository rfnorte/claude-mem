#!/usr/bin/env bash
# Exports test builds and smoke-tests them.
# Usage: tools/export.sh [windows|linux|all] [--release]   (GODOT_BIN overrides the binary)
# The Windows build's embedded pack is smoke-tested with the host engine
# (--main-pack); set WINE_SMOKE=1 to also run the .exe itself through Wine.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
TARGET="${1:-all}"
MODE="--export-debug"
[ "${2:-}" = "--release" ] && MODE="--export-release"
failed=0

export_one() {
	local preset="$1" output="$2"
	mkdir -p "$(dirname "$output")"
	echo "== export '$preset' -> $output ($MODE)"
	if ! "$GODOT_BIN" --headless --path . "$MODE" "$preset" "$output"; then
		echo "   export FAILED"; failed=1; return 1
	fi
	ls -l "$(dirname "$output")"
}

# Every data resource must load from the build with the values it has in the
# project (F11: the text -> binary export conversion emptied packed arrays).
parity() {
	local pack="$1" reference log; reference="$(mktemp --suffix=.json)"; log="$(mktemp)"
	echo "== export parity: $pack"
	"$GODOT_BIN" --headless --path . -s res://tests/tools/export_parity.gd -- --write="$reference" >/dev/null 2>&1
	"$GODOT_BIN" --headless --main-pack "$pack" -s "$PWD/tests/tools/export_parity.gd" -- --check="$reference" >"$log" 2>&1
	local status=$?
	grep "export_parity" "$log"
	rm -f "$reference" "$log"
	if [ $status -ne 0 ]; then echo "   parity FAILED (exit $status)"; failed=1; fi
}

smoke() {
	echo "== smoke: $*"
	local log; log="$(mktemp)"
	"$@" --headless -- --smoke-test --settings=user://smoke_settings.cfg >"$log" 2>&1
	local status=$?
	grep -E "SMOKE TEST|ERROR|WARN" "$log" | grep -vE "^(wine|[0-9a-f]{4}:)" || true
	rm -f "$log"
	if [ $status -ne 0 ]; then echo "   smoke FAILED (exit $status)"; failed=1; fi
}

"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1

if [ "$TARGET" = "windows" ] || [ "$TARGET" = "all" ]; then
	if export_one "Windows Desktop" builds/windows/EmpiresOfTheOldWorld.exe; then
		parity builds/windows/EmpiresOfTheOldWorld.exe
		smoke "$GODOT_BIN" --main-pack builds/windows/EmpiresOfTheOldWorld.exe
		if [ "${WINE_SMOKE:-0}" = "1" ]; then
			smoke wine builds/windows/EmpiresOfTheOldWorld.console.exe
		fi
	fi
fi
if [ "$TARGET" = "linux" ] || [ "$TARGET" = "all" ]; then
	if export_one "Linux" builds/linux/EmpiresOfTheOldWorld.x86_64; then
		parity builds/linux/EmpiresOfTheOldWorld.x86_64
		smoke builds/linux/EmpiresOfTheOldWorld.x86_64
	fi
fi
exit $failed
