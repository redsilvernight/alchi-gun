#!/usr/bin/env bash
# Usage : bash tools/tests/audio_mix_test.sh   Voix, priorite des alertes et niveaux des bus, 15 zones et 40 ennemis.
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
log=$(timeout 90 "$godot" --headless --path "$repo" res://tools/tests/audio_mix_test.tscn 2>&1); code=$?
grep -E '^OK|^ECHEC|^MESURE|^RESULTAT|SCRIPT ERROR|Parse Error|introuvable' -A1 <<< "$log" | head -60
grep -q 'SCRIPT ERROR\|Parse Error' <<< "$log" && exit 1
exit "$code"
