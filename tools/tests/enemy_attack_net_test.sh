#!/usr/bin/env bash
# Usage : bash tools/tests/enemy_attack_net_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
run() { timeout "${2:-90}" "$godot" --headless --path "$repo" res://tools/tests/enemy_attack_net_test.tscn -- "$1" 2>&1 | grep -E '^(CLIENT|HOTE)|SCRIPT ERROR|Parse Error|^ERROR: .*(rpc|RPC|node|Node)' -A1 | sed "s/^/[$1] /" | head -30; return "${PIPESTATUS[0]}"; }
run host 280 & host=$!
run client; client=$?
run late; late=$?
echo "codes : client $client, client tardif $late"
wait "$host"
[ "$client" -eq 0 ] && [ "$late" -eq 0 ]
