#!/usr/bin/env bash
# screen-scale.sh <output> <scale> - change a screen's size now, and keep it in hyprland.lua.
set -eu
out=$1 scale=$2
[[ $out =~ ^[A-Za-z0-9-]+$ && $scale =~ ^[0-9]+(\.[0-9]+)?$ ]] || { echo "usage: screen-scale.sh <output> <scale>" >&2; exit 2; }
conf=${SELENE_HYPR_CONF:-$HOME/.config/hypr/hyprland.lua}
mode=$(hyprctl monitors -j | jq -r --arg o "$out" '.[] | select(.name == $o) | "\(.width)x\(.height)@\(.refreshRate)"')
[ -n "$mode" ] || { echo "no screen called $out" >&2; exit 1; }
# it keeps its place, unless its new size would cover a neighbour: then Hyprland places it
pos=$(hyprctl monitors -j | jq -r --arg o "$out" --argjson s "$scale" '
    def box(s): (if (.transform // 0) % 2 == 1 then [.height, .width] else [.width, .height] end) as [$w, $h]      # a screen on its side
        | {x, y, r: (.x + $w / s), b: (.y + $h / s)};
    (.[] | select(.name == $o) | box($s)) as $m
    | if any(.[] | select(.name != $o) | box(.scale); .x < $m.r and $m.x < .r and .y < $m.b and $m.y < .b)
      then "auto" else "\($m.x)x\($m.y)" end')
hyprctl eval "hl.monitor({ output = \"$out\", mode = \"$mode\", position = \"$pos\", scale = $scale })" >/dev/null
sleep 0.4
now=$(hyprctl monitors -j | jq -r --arg o "$out" '.[] | select(.name == $o) | .scale')
awk -v a="$now" -v b="$scale" 'BEGIN { d = a - b; exit !(d < 0.02 && d > -0.02) }' || { echo "refused: still $now" >&2; exit 1; }
[ -n "${SELENE_HYPR_CONF:-}" ] || python3 "$(dirname "$(readlink -f "$0")")/screens.py" adopt || true   # Settings, Screens keeps its own copy
[ -f "$conf" ] || exit 0
hyprctl monitors -j | python3 "$(dirname "$(readlink -f "$0")")/../../hypr/scripts/adopt-monitors.py" "$conf" --add "$out"
