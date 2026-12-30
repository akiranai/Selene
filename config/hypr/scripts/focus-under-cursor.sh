#!/bin/bash
# only windows that are on a screen now (not beneath a full-screen one either); of those under the pointer the one that lies on top
addr=$(hyprctl -j clients | jq -r --argjson p "$(hyprctl -j cursorpos)" --argjson m "$(hyprctl -j monitors)" '
  [$m[] | .specialWorkspace.name, .activeWorkspace.name] as $seen                       # by name: a special one has no number
  | [.[] | select(
    .mapped == true and
    .hidden == false and .visible != false and
    (.workspace.name as $w | $seen | index([$w])) != null and
    (.at[0] <= $p.x) and ($p.x < (.at[0] + .size[0])) and
    (.at[1] <= $p.y) and ($p.y < (.at[1] + .size[1]))
  )] | sort_by([(.workspace.name | startswith("special:")), .floating]) | last | .address // empty')
# 0.56 Lua config: hyprctl dispatch takes a Lua dispatcher, not the legacy name syntax
[ -n "$addr" ] && hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })"
