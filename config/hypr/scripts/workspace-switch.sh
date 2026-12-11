#!/usr/bin/env bash
# Per-monitor workspace switching based on the focused monitor.
# DP-2 (primary ultrawide): workspaces  1-10
# DP-1 (secondary above):   workspaces 11-20
# Usage: workspace-switch.sh <1-10> [move]

ws=$1
action=${2:-focus}

monitor=$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.monitor' 2>/dev/null)
[ -z "$monitor" ] && monitor="DP-2"

if [ "$monitor" = "DP-1" ]; then
    target=$((ws + 10))
else
    target=$ws
    monitor="DP-2"
fi

# This is the LUA Hyprland config - `hyprctl dispatch workspace N` is parsed as Lua and
# fails ("')' expected near N"). The working form is the Lua dispatch API. (Caelestia's
# hypr IPC is gone now that Selene is the only shell.) Focusing a numbered workspace also
# creates it on demand, and the workspace_rule pins it to the right monitor.
if [ "$action" = "move" ]; then
    hyprctl dispatch "hl.dsp.window.move({workspace=\"$target\"})"
else
    hyprctl dispatch "hl.dsp.focus({workspace=\"$target\"})"
fi
