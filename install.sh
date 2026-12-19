#!/usr/bin/env bash
# Installs snap.lua into ~/.config/hypr and wires it into hyprland.lua.
set -euo pipefail

hypr="$HOME/.config/hypr"
src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

[ -f "$hypr/hyprland.lua" ] || {
  echo "No $hypr/hyprland.lua found. This needs Omarchy 4 (or Hyprland 0.56+ with the Lua config)." >&2
  exit 1
}

# try to create the plugin directory
mkdir "$hypr/plugin" >/dev/null 2>&1 || :
cp "$src/snap.lua" "$hypr/plugin/snap.lua"
echo "installed $hypr/plugin/snap.lua"

if grep -q 'require("plugin.snap")' "$hypr/hyprland.lua"; then
  echo "hyprland.lua already loads it"
else
  cp "$hypr/hyprland.lua" "$hypr/hyprland.lua.bak.$(date +%s)"
  cat >> "$hypr/hyprland.lua" <<'LUA'

-- Drag windows with the mouse and drop them on a screen edge to snap them.
require("plugin.snap")
LUA
  echo "added require(\"plugin.snap\") to hyprland.lua (backup written alongside it)"
fi

hyprctl reload >/dev/null
errors="$(hyprctl configerrors)"
[ -z "$errors" ] || { echo "$errors" >&2; exit 1; }
echo "done — hold SUPER and drag a window onto a screen edge"
