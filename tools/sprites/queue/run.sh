#!/usr/bin/env bash
# Demarre ComfyUI, vide la file, puis arrete ComfyUI. Relancable : les images deja faites sont sautees.
repo=$(cd "$(dirname "$0")/../../.." && pwd -W)
comfy=/e/Softwares/ComfyUI-0.35.0/ComfyUI_windows_portable
out="$repo/Infos/refonte_file"; mkdir -p "$out"
( cd "$comfy" && exec ./python_embeded/python.exe -s ComfyUI/main.py --windows-standalone-build --disable-auto-launch > "$out/comfy.log" 2>&1 ) &
pid=$!
trap 'kill $pid 2>/dev/null' EXIT
for _ in $(seq 1 120); do curl -s -m 2 http://127.0.0.1:8188/system_stats > /dev/null && break; sleep 2; done
python "$repo/tools/sprites/queue/queue.py" "$out" "$@" > "$out/file.log" 2>&1
code=$?
tail -3 "$out/file.log"; grep -c ECHEC "$out/file.log"
exit $code
