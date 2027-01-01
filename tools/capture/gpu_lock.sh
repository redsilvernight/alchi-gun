#!/usr/bin/env bash
# Usage : tools/capture/gpu_lock.sh <commande...>  Une seule tache GPU a la fois entre tous les worktrees.
lock="${LOCALAPPDATA//\\//}/Temp/alchi-gun-gpu.lock"
for _ in $(seq 1 300); do
  if mkdir "$lock" 2>/dev/null; then
    trap 'rmdir "$lock"' EXIT
    "$@"
    exit $?
  fi
  sleep 2
done
echo "GPU occupe depuis 10 min : $lock" >&2
exit 75
