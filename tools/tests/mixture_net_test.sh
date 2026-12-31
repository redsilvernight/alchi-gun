#!/usr/bin/env bash
# Usage : bash tools/tests/mixture_net_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
logs=$(mktemp -d); trap 'rm -rf "$logs"' EXIT
run() { timeout 110 "$godot" --headless --path "$repo" res://tools/tests/mixture_net_test.tscn -- "$1" > "$logs/$1" 2>&1; echo "code $?" >> "$logs/$1"; }
run host & run late & run client
wait
failed=0
expect() {
  sed "s/^/[$1] /" "$logs/$1" | grep -E 'CLIENT|HOTE|SCRIPT ERROR|Parse Error|ERROR: .*(rpc|RPC|node|Node)' -A1 | sort | uniq -c | head -20
  if ! grep -q "^$2 OK" "$logs/$1" || ! grep -q '^code 0' "$logs/$1" || grep -q 'SCRIPT ERROR\|Parse Error' "$logs/$1"; then
    echo "ECHEC : $1 ($(tail -1 "$logs/$1"))"; failed=1
  fi
}
expect host HOTE; expect client CLIENT; expect late 'CLIENT TARDIF'
exit "$failed"
