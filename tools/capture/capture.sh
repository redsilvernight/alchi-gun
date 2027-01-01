#!/usr/bin/env bash
# Usage : [FILTER=crop=960:700,fps=12,scale=720:-2] tools/capture/capture.sh <sortie.gif> enemy=melee_brute | mixture=braise,cendre_vive  (START=1.2 FPS=20 COLORS=96 pour alleger)
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
out=$1; shift
tmp=$(mktemp -d)
movie=$(cygpath -m "$tmp")/capture.avi
timeout 170 "$godot" --path "$repo" --windowed --resolution 1280x720 --fixed-fps 30 --write-movie "$movie" \
  res://scenes/debug/capture_scenario.tscn -- "$@" > "$tmp/log" 2>&1 || true
grep -E 'SCRIPT ERROR|Parse Error|^ERROR' "$tmp/log" | sort | uniq -c | head -20 || true
ffmpeg -v error -y -ss "${START:-0}" -i "$movie" -vf "${FILTER:-crop=720:520:(iw-720)/2:(ih-520)/2,fps=${FPS:-25}},split[a][b];[a]palettegen=max_colors=${COLORS:-160}[p];[b][p]paletteuse=dither=none" "$out"
rm -rf "$tmp"
ls -la "$out"
