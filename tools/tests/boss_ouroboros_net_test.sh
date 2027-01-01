#!/usr/bin/env bash
# Usage : bash tools/tests/boss_ouroboros_net_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
run() { timeout 150 "$godot" --headless --path "$repo" --script res://tools/tests/boss_ouroboros_net_test.gd -- "$1" "$$" 2>&1 | grep -E '^(client|late|host)|SCRIPT ERROR|Parse Error|^ERROR: .*(rpc|RPC|node|Node)'; return "${PIPESTATUS[0]}"; }
jobs=()
for role in host late1 late2 late3 client; do run "$role" & jobs+=($!); done
status=0
for job in "${jobs[@]}"; do wait "$job" || status=1; done
exit "$status"
