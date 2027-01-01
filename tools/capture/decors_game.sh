#!/usr/bin/env bash
# Usage : bash tools/capture/gpu_lock.sh bash tools/capture/decors_game.sh <dossier> salles | sols | hub | accessoires | ecrans | menus
# Les reglages et sauvegardes du joueur ne sont pas touches : APPDATA vise un dossier jetable.
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
mkdir -p "$1/appdata"
export APPDATA=$(cygpath -w "$(realpath "$1/appdata")")
timeout 120 "$godot" --path "$repo" --windowed --resolution 1344x960 --position 0,0 res://tools/capture/decors_game.tscn -- "$(cygpath -m "$1")" "${@:2}" 2>&1 \
  | grep -E 'SCRIPT ERROR|Parse Error|^ERROR' -A2 | sort | uniq -c | head -20
