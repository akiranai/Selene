#!/bin/bash
addr=$(hyprctl -j clients | jq -r --argjson p "$(hyprctl -j cursorpos)" '
  [.[] | select(
    .mapped == true and
    .hidden == false and
    (.at[0] <= $p.x) and ($p.x < (.at[0] + .size[0])) and
    (.at[1] <= $p.y) and ($p.y < (.at[1] + .size[1]))
  )] | first | .address // empty')
# 0.56 Lua config: hyprctl dispatch takes a Lua dispatcher, not the legacy name syntax
[ -n "$addr" ] && hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })"
