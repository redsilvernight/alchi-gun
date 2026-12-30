#!/usr/bin/env bash
# Usage : bash tools/tests/mixture_net_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
run() { timeout 110 "$godot" --headless --path "$repo" res://tools/tests/mixture_net_test.tscn -- "$1" 2>&1 | sed "s/^/[$1] /" | grep -E 'CLIENT|HOTE|SCRIPT ERROR|Parse Error|ERROR: .*(rpc|RPC|node|Node)' -A1 | sort | uniq -c | head -20; return "${PIPESTATUS[0]}"; }
run host & host=$!
run late & late=$!
run client; client=$?
wait "$late"; late=$?
wait "$host"; exit $((client + late + $?))
