#!/usr/bin/env bash
# Reconstruit tout l'art de L'Ouroboros. Usage : build.sh <dossier de travail>. Processeur seul, aucun verrou GPU.
set -euo pipefail
cd "$(dirname "$0")"
work="${1:?dossier de travail}"; shift
raw="$work/raw"
blender="${BLENDER:-E:/LocalAI/Blender/blender-5.3.0-windows-x64/blender.exe}"
bench="${GAME_WORKBENCH:-E:/Softwares/game-workbench}"
export UV_CACHE_DIR="${UV_CACHE_DIR:-E:/Softwares/uv-cache}" PYTHONDONTWRITEBYTECODE=1
mkdir -p "$raw"
pids=()
for job in "tete idle,ouvre" "tete mord,brisee" "tete crache" "tete hit" "tete ouvre_p3,mord_p3" "tete crache_p3,hit_p3" "segment idle,fissure" "segment a_nu,eclate" "queue idle,fissure" "queue a_nu" "noyau all" "flaque all"; do
  "$blender" -b --factory-startup --python-exit-code 1 -P ouroboros_render.py -- "$raw" $job > "$raw/${job//[ ,]/_}.log" 2>&1 &
  pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done
uv run --offline --project "$bench" python build.py "$raw" "$@"
