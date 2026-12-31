#!/usr/bin/env bash
# Usage : bash tools/tests/network_freeze_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
run() { timeout 90 "$godot" --headless --path "$repo" --script res://tools/tests/network_freeze_test.gd -- "$1" 2>&1 | grep -E '^(CLIENT|HOTE)|SCRIPT ERROR|Parse Error|^ERROR'; return "${PIPESTATUS[0]}"; }
run host & host=$!
run client; client=$?
wait "$host"; host=$?
exit $((client + host))
