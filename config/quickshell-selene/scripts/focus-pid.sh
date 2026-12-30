#!/usr/bin/env bash
# focus-pid.sh <pid> - brings the window forward that a program runs in: its own, or that of the
# terminal or app that started it.
wins="$(hyprctl clients -j)" || exit 1; p="$1"
while [[ $p =~ ^[0-9]+$ ]] && [ "$p" -gt 1 ]; do
    a="$(jq -r --argjson p "$p" '[.[]|select(.pid==$p)]|sort_by(.focusHistoryID)|.[0].address // empty' <<< "$wins")"
    [ -n "$a" ] && exec hyprctl --batch "dispatch hl.dsp.focus({window=\"address:$a\"}) ; dispatch hl.dsp.window.bring_to_top()"
    { read -r s < "/proc/$p/stat"; } 2>/dev/null || exit 1; s="${s##*) }"; read -r _ p _ <<< "$s"
done
exit 1
