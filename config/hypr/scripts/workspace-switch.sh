#!/usr/bin/env bash
# Per-monitor workspace switching based on the focused monitor: the main screen has workspaces 1-10,
# the second 11-20, a third 21-30. The order is in ~/.config/selene/screen-order (Settings, Screens);
# without that file it is the two below.
# Usage: workspace-switch.sh <1-10> [move]

ws=$1
action=${2:-focus}
[[ $ws =~ ^[0-9]+$ ]] || exit 1

order=("DP-2" "DP-1")          # the installer writes your outputs here: main, second
mapfile -t mine < <(grep -xE '[A-Za-z0-9_.-]+' "${SELENE_SCREENS_DIR:-$HOME/.config/selene}/screen-order" 2>/dev/null)
[ "${#mine[@]}" -gt 0 ] && order=("${mine[@]}")

monitor=$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.monitor' 2>/dev/null)
# a screen that is not in the list comes after those that are, so it has workspaces of its own
if [ -n "$monitor" ] && [ "$monitor" != null ]; then
    while read -r m; do
        [[ " ${order[*]} " == *" $m "* ]] || order+=("$m")
    done < <(hyprctl monitors -j 2>/dev/null | jq -r '.[].name' 2>/dev/null | sort)
fi
target=$ws
for i in "${!order[@]}"; do
    [ "${order[$i]}" = "$monitor" ] && { target=$((ws + 10 * i)); break; }
done
own=$target

# Workspaces that came over from a screen that is gone (22 on the main screen, say) have no key of
# their own: the key of their last digit goes there when its own workspace is empty, and pressing it
# again goes round between them.
if [ "$action" = focus ]; then
    target=$(hyprctl workspaces -j 2>/dev/null | jq -r --arg m "$monitor" --argjson t "$target" --argjson now "$(hyprctl activeworkspace -j 2>/dev/null | jq '.id // 0' 2>/dev/null || echo 0)" '
        [.[] | select(.monitor == $m and .id > 0 and .windows > 0 and .id % 10 == $t % 10) | .id] as $full
        | ([$t] + ($full - [$t] | sort)) as $all
        | if ($all | index($now)) != null then $all[(($all | index($now)) + 1) % ($all | length)]
          elif ($full | index($t)) != null then $t
          else $all[1] // $t end' 2>/dev/null || true) || true
    [[ $target =~ ^[0-9]+$ ]] || target=$own
fi

# This is the LUA Hyprland config - `hyprctl dispatch workspace N` is parsed as Lua and fails. The
# working form is the Lua dispatch API. Focusing a numbered workspace also creates it on demand, and
# the workspace_rule pins it to the right monitor.
if [ "$action" = "move" ]; then
    hyprctl dispatch "hl.dsp.window.move({workspace=\"$target\"})"
else
    hyprctl dispatch "hl.dsp.focus({workspace=\"$target\"})"
fi
