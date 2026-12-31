#!/usr/bin/env bash
# Usage : bash tools/tests/mixture_visual_test.sh [partie...]   parties : base, ou un numero de TypeAlchimie ; toutes par defaut, en parallele
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
logs=$(mktemp -d); trap 'rm -rf "$logs"' EXIT
[ $# -gt 0 ] || set -- base 0 1 2 3 4 5 6 7
for part in "$@"; do
  { timeout 300 "$godot" --headless --path "$repo" res://tools/tests/mixture_visual_test.tscn -- "$part" > "$logs/$part" 2>&1; echo "code $?" >> "$logs/$part"; } &
done
wait
failed=0
for part in "$@"; do
  grep -E 'ECHEC|VISUEL|paires|ordre|couvert|types|SCRIPT ERROR|Parse Error' -A1 "$logs/$part" | sed "s/^/[$part] /" | head -40
  if ! grep -q '^VISUEL OK' "$logs/$part" || ! grep -q '^code 0' "$logs/$part" || grep -q 'SCRIPT ERROR\|Parse Error' "$logs/$part"; then
    echo "ECHEC : partie $part ($(tail -1 "$logs/$part"))"; failed=1
  fi
done
exit "$failed"
