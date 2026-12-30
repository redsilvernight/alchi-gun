#!/usr/bin/env bash
# Usage : bash tools/tests/mixture_data_test.sh [reference]   « reference » relit main et reecrit mixture_values_main.json
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
test=tools/tests/mixture_data_test
if [ "${1:-}" = reference ]; then
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  git -C "$repo" archive main project.godot scripts resources assets scenes | tar -x -C "$tmp"
  mkdir -p "$tmp/tools/tests" && cp "$repo/$test".{gd,tscn} "$tmp/tools/tests/"
  project=$(cygpath -m "$tmp")
  for _ in 1 2; do "$godot" --headless --path "$project" --import > /dev/null 2>&1 && break; done  # l'import plante parfois, le second passage reprend
  "$godot" --headless --path "$project" "res://$test.tscn" -- reference 2>&1 | sed -n 's/^JSON://p' | tr -d '\r' > "$tmp/values.json"
  [ "$(wc -c < "$tmp/values.json")" -gt 1000 ] || { echo "ECHEC : valeurs de main non calculees" >&2; exit 1; }
  cp "$tmp/values.json" "$repo/tools/tests/mixture_values_main.json"
  wc -c "$repo/tools/tests/mixture_values_main.json"
  exit
fi
log=$(timeout 90 "$godot" --headless --path "$repo" "res://$test.tscn" 2>&1); code=$?
echo "$log" | grep -E 'ECHEC|OK|melanges|malformees|verifiee|SCRIPT ERROR|Parse Error|^ERROR' -A1 | head -40
grep -q 'SCRIPT ERROR\|Parse Error' <<< "$log" && exit 1
exit "$code"
