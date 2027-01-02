#!/usr/bin/env bash
# Usage : bash tools/tests/hazard_test.sh  (solo puis un hote et un client ENet)
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
# Une erreur de script interrompt un test sans l'incrementer : elle fait aussi echouer le lancement.
run() {
	local out status
	out=$(timeout 40 "$godot" --headless --path "$repo" --script res://tools/tests/hazard_test.gd "$@" 2>&1); status=$?
	grep -E 'OK|ECHEC|RESULTAT|SCRIPT ERROR|Parse Error|^ERROR:' <<<"$out"
	grep -qE 'SCRIPT ERROR|Parse Error' <<<"$out" && return 1
	return "$status"
}
run; solo=$?
run -- host & host=$!
run -- client; client=$?
wait "$host"; hosted=$?
exit $((solo + client + hosted))
