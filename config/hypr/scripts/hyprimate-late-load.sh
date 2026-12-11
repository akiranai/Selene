#!/usr/bin/env bash
# Reload the hyprimate plugin a few seconds after login.
# Loaded during Hyprland's first config parse, hyprimate's open effects work but its
# shader CLOSE effects never draw (profiler: shader/close drawn_frames = 0) until the
# plugin is unloaded and loaded again in the running session. Measured 2026-12-06:
# fresh boot → close 0 frames; unload + load + reload → close 131-132 frames.
so="$HOME/.local/share/hyprland-plugins/hyprimate.so"
[ -f "$so" ] || exit 0
sleep 3
hyprctl plugin list 2>/dev/null | grep -q '^Plugin hyprimate' || exit 0
hyprctl plugin unload "$so" >/dev/null
hyprctl plugin load "$so" >/dev/null
hyprctl reload >/dev/null   # re-parse so hyprland.lua pushes the plugin's effect options again
