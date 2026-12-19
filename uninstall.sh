#!/usr/bin/env bash
# Removes snap.lua and its require line.
set -euo pipefail

hypr="$HOME/.config/hypr"

rm -f "$hypr/plugin/snap.lua"
if grep -q 'require("plugin.snap")' "$hypr/hyprland.lua"; then
  cp "$hypr/hyprland.lua" "$hypr/hyprland.lua.bak.$(date +%s)"
  sed -i '/^-- Drag windows with the mouse and drop them on a screen edge to snap them\.$/d; /^require("plugin.snap")$/d' "$hypr/hyprland.lua"
fi

hyprctl reload >/dev/null
echo "removed — the mouse settings it applied reset on this reload"
