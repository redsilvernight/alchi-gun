#!/usr/bin/env bash
# Reconstruit tout l'art de La Cornue. Usage : build.sh <dossier de travail> [direction ...]. Processeur seul, aucun verrou GPU.
set -euo pipefail
cd "$(dirname "$0")"
work="${1:?dossier de travail}"; shift
raw="$work/raw"
blender="${BLENDER:-E:/LocalAI/Blender/blender-5.3.0-windows-x64/blender.exe}"
bench="${GAME_WORKBENCH:-E:/Softwares/game-workbench}"
export UV_CACHE_DIR="${UV_CACHE_DIR:-E:/Softwares/uv-cache}" PYTHONDONTWRITEBYTECODE=1
mkdir -p "$raw"
directions=("$@")
[ $# -gt 0 ] || directions=(south south-east east north-east north north-west west south-west)
pids=()
for direction in "${directions[@]}"; do
  "$blender" -b --factory-startup --python-exit-code 1 -P cornue_render.py -- "$raw" all "$direction" > "$raw/$direction.log" 2>&1 &
  pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done
[ $# -gt 0 ] || uv run --offline --project "$bench" python build.py "$raw"
