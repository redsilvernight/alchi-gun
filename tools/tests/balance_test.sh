#!/usr/bin/env bash
# Usage : bash tools/tests/balance_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
out=$(timeout 60 "$godot" --headless --path "$repo" res://tools/tests/balance_test.tscn 2>&1); status=$?
grep -vE '^Godot Engine|^$' <<<"$out"
grep -qE 'SCRIPT ERROR|Parse Error' <<<"$out" && exit 1
exit "$status"
