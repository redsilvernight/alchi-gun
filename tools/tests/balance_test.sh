#!/usr/bin/env bash
# Usage : bash tools/tests/balance_test.sh  (simulation solo, puis arrivee en cours de partie avec un hote et un client ENet)
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
run() {
	local out status
	out=$(timeout 60 "$godot" --headless --path "$repo" res://tools/tests/balance_test.tscn "$@" 2>&1); status=$?
	grep -E '^ *[0-9]+ |etage|OK|ECHEC|RESULTAT|SCRIPT ERROR|Parse Error' <<<"$out"
	grep -qE 'SCRIPT ERROR|Parse Error' <<<"$out" && return 1
	return "$status"
}
run; solo=$?
run -- host & host=$!
run -- client; client=$?
wait "$host"; hosted=$?
exit $((solo + client + hosted))
