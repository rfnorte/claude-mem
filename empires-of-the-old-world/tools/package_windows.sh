#!/usr/bin/env bash
# Builds the portable Windows release (F11): a release export (with the data
# parity check and the smoke test of its embedded pack), then a ZIP with the
# game, LEIA-ME/README, credits and the third-party licences, and its SHA-256.
# Usage: tools/package_windows.sh   (GODOT_BIN overrides the binary)
# Output: builds/release/EmpiresOfTheOldWorld-<version>-windows-x64.zip (+ .sha256)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
NAME="EmpiresOfTheOldWorld-${VERSION}-windows-x64"
OUT="builds/release"
STAGE="$OUT/$NAME"

echo "== package $NAME"
GODOT_BIN="$GODOT_BIN" tools/export.sh windows --release

rm -rf "$STAGE" "$OUT/$NAME.zip" "$OUT/$NAME.zip.sha256"
mkdir -p "$STAGE"
cp builds/windows/EmpiresOfTheOldWorld.exe "$STAGE/"
"$GODOT_BIN" --headless --path . -s res://tools/write_licenses.gd -- --out="$PWD/$STAGE/THIRD_PARTY_LICENSES.txt" >/dev/null 2>&1
test -s "$STAGE/THIRD_PARTY_LICENSES.txt" || { echo "   licences FAILED"; exit 1; }
cp docs/release/LEIA-ME.txt docs/release/README.txt "$STAGE/"
cp CREDITS.md "$STAGE/CREDITS.txt"
# Windows line endings for the text files; the version goes into the read-mes.
for text in "$STAGE"/*.txt; do
	sed -i -e "s/{VERSION}/$VERSION/g" -e 's/\r$//' -e 's/$/\r/' "$text"
done

(cd "$OUT" && zip -q -r -X "$NAME.zip" "$NAME" && sha256sum "$NAME.zip" > "$NAME.zip.sha256")
echo "== contents"
unzip -l "$OUT/$NAME.zip"
cat "$OUT/$NAME.zip.sha256"

# The zipped executable must be the one that passed parity and smoke.
check="$(mktemp -d)"
unzip -q "$OUT/$NAME.zip" -d "$check"
cmp "$check/$NAME/EmpiresOfTheOldWorld.exe" builds/windows/EmpiresOfTheOldWorld.exe
rm -rf "$check"
echo "== package OK: $OUT/$NAME.zip"
