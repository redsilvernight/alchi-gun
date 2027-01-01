#!/usr/bin/env bash
# Usage : bash tools/tests/hero_test.sh  (hote, client et client tardif ENet, sans interface : salle vide, puis vraie game.tscn)
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
logs=$(mktemp -d); trap 'rm -rf "$logs"' EXIT
run() { timeout 80 "$godot" --headless --path "$repo" res://tools/tests/hero_test.tscn -- "$1" > "$logs/$1" 2>&1; echo "code $?" >> "$logs/$1"; }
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
run_game() { timeout 80 "$godot" --headless --path "$repo" --script res://tools/tests/hero_late_test.gd -- "$@" > "$logs/game_$1" 2>&1; echo "code $?" >> "$logs/game_$1"; }
run_game host & host=$!
run_game client & client=$!
run_game late 22 & late=$!
wait "$host" "$late"
wait "$client"
for role in host client late; do
  grep -E '^(HOST|CLIENT|LATE|CORPS)|SCRIPT ERROR|Parse Error' -A1 "$logs/game_$role" | sed "s/^/[game $role] /" | head -12
  if [ "$role" != client ] && ! grep -qE '^(HOST|LATE) OK' "$logs/game_$role" || grep -qE 'SCRIPT ERROR|Parse Error' "$logs/game_$role"; then echo "ECHEC : game $role"; failed=1; fi
done
if [ "$(grep '^CORPS' "$logs/game_host")" != "$(grep '^CORPS' "$logs/game_late")" ]; then echo "ECHEC : corps du client tardif ailleurs que sur l'hote"; failed=1; fi
exit "$failed"
