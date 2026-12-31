#!/usr/bin/env bash
# Usage : bash tools/tests/hero_test.sh  (un hote, un client et un client tardif ENet, sans interface)
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
logs=$(mktemp -d); trap 'rm -rf "$logs"' EXIT
run() { timeout 60 "$godot" --headless --path "$repo" res://tools/tests/hero_test.tscn -- "$1" > "$logs/$1" 2>&1; echo "code $?" >> "$logs/$1"; }
run host &
run client &
run late
wait
failed=0
for role in host client late; do
  grep -E '^(HOTE|CLIENT|TARDIF)|SCRIPT ERROR|Parse Error|^ERROR: .*(rpc|RPC|node|Node|script)' -A1 "$logs/$role" | sed "s/^/[$role] /" | head -20
  if ! grep -qE '^(HOTE|CLIENT|TARDIF) OK' "$logs/$role" || ! grep -q '^code 0' "$logs/$role" || grep -qE 'SCRIPT ERROR|Parse Error' "$logs/$role"; then
    echo "ECHEC : $role ($(tail -1 "$logs/$role"))"; failed=1
  fi
done
exit "$failed"
