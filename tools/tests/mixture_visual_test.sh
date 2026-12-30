#!/usr/bin/env bash
# Usage : bash tools/tests/mixture_visual_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
log=$(timeout 120 "$godot" --headless --path "$repo" res://tools/tests/mixture_visual_test.tscn 2>&1); code=$?
echo "$log" | grep -E 'ECHEC|VISUEL|paires|ordre|couvert|types|SCRIPT ERROR|Parse Error' -A1 | head -60
grep -q 'SCRIPT ERROR\|Parse Error' <<< "$log" && exit 1
exit "$code"
