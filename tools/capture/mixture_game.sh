#!/usr/bin/env bash
# Usage : bash tools/capture/gpu_lock.sh bash tools/capture/mixture_game.sh perf | attacks | first | alert <dossier> [ingredient] | board <dossier> <type> | sheet <dossier> <type> | compare <dossier>
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
timeout 90 "$godot" --path "$repo" --windowed --resolution 1920x1080 --position 0,0 --disable-vsync res://tools/capture/mixture_game.tscn -- "$@" 2>&1 \
  | grep -E 'fenetre|ennemis,|SCRIPT ERROR|Parse Error|^ERROR' -A1 | head -20
