#!/usr/bin/env bash
# Reconstruit tout l'art de l'Athanor. Usage : build.sh <dossier de travail>. Processeur seul, aucun verrou GPU.
set -euo pipefail
cd "$(dirname "$0")"
raw="${1:?dossier de travail}/raw"
blender="${BLENDER:-E:/LocalAI/Blender/blender-5.3.0-windows-x64/blender.exe}"
bench="${GAME_WORKBENCH:-E:/Softwares/game-workbench}"
export UV_CACHE_DIR="${UV_CACHE_DIR:-E:/Softwares/uv-cache}"
mkdir -p "$raw"
pids=()
for jobs in idle:1,idle:2,idle:3,walk:1 walk:2,walk:3,hit:1,hit:2,hit:3 charge_windup:1,charge_windup:2,charge_windup:3 charge:1,charge:2,charge:3,charge_recover:1,charge_recover:2,charge_recover:3 \
  spit_windup:1,spit_windup:2,spit_windup:3 spit:1,spit:2,spit:3 phase2,phase3 death,intro; do
  "$blender" -b --factory-startup --python-exit-code 1 -P render.py -- "$raw" "$jobs" > "$raw/${jobs//[:,]/_}.log" 2>&1 &
  pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done
uv run --offline --project "$bench" python build.py "$raw"
