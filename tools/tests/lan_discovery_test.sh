#!/usr/bin/env bash
# Usage : bash tools/tests/lan_discovery_test.sh
set -uo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)
godot=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/*_console.exe | head -1)}
timeout 90 "$godot" --headless --path "$repo" --script res://tools/tests/lan_discovery_test.gd 2>&1 | grep -E '^(OK|ECHEC|RESULTAT)|SCRIPT ERROR|Parse Error|LanDiscovery'
exit "${PIPESTATUS[0]}"
