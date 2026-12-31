#!/usr/bin/env bash
# Usage : bash tools/capture/gpu_lock.sh bash tools/capture/mixture_sheet.sh <dossier temporaire> <sortie.png>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)
mkdir -p "$1"
for type in 0 1 2 3 4 5 6 7; do bash "$here/mixture_game.sh" sheet "$1" "$type" || true; done
python "$here/mixture_sheet.py" "$1" "$2"
