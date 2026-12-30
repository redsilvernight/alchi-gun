#!/usr/bin/env bash
# Usage : bash tools/tests/enemy_attack_test.sh [melee|chaser|erratic|zone|ranged|far|other ...]  Un processus par groupe, en parallele.
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
[ $# -gt 0 ] || set -- melee chaser erratic zone ranged far other
run() {
  log=$(timeout 150 "$godot" --headless --path "$repo" res://tools/tests/enemy_attack_test.tscn -- "$1" 2>&1); code=$?
  grep -E '^ECHEC|^RESULTAT|SCRIPT ERROR|Parse Error' -A2 <<< "$log" | grep -v 'RID alloc' | head -40
  echo "$1 : $(grep -c '^OK' <<< "$log") controles verts"
  grep -q 'SCRIPT ERROR\|Parse Error' <<< "$log" && return 1
  return "$code"
}
jobs=()
for group in "$@"; do run "$group" & jobs+=($!); done
status=0
for job in "${jobs[@]}"; do wait "$job" || status=1; done
exit "$status"
