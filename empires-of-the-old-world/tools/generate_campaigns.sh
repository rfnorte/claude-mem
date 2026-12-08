#!/usr/bin/env bash
# Regenerates the campaign content (data/campaigns/*, data/codex/*) from the
# sources in tools/campaigns (F9). Deterministic: running it again on unchanged
# sources changes no file (checked by test_campaign_content.gd).
# Texts live in localization/campaign.csv and are not generated.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --path . -s res://tools/campaigns/generate_campaigns.gd "$@"
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1
