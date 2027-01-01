#!/usr/bin/env bash
# Usage : bash tools/tests/boss_athanor_net_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
run() { timeout 120 "$godot" --headless --path "$repo" --script res://tools/tests/boss_athanor_net_test.gd -- "$1" "$$" 2>&1 | grep -E '^(CLIENT|HOTE)|SCRIPT ERROR|Parse Error|^ERROR: .*(rpc|RPC|node|Node)'; return "${PIPESTATUS[0]}"; }
run host & host=$!
run late & late=$!
run client; client=$?
wait "$late"; late=$?
wait "$host"; host=$?
exit $((client + late + host))
