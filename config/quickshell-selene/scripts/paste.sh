#!/usr/bin/env bash
# paste.sh - presses the paste keys in the window you were in, for "paste directly" (the text or picture
# is already on the clipboard). Waits for Selene's panel to be gone, so the keys reach the window.
set -u
sleep "${SELENE_PASTE_WAIT:-0.45}"
w="$(hyprctl activewindow -j 2>/dev/null)" || exit 1
class="$(jq -r '.class // empty' <<<"$w" 2>/dev/null)"; [ -n "$class" ] || exit 0       # nothing to paste into
case "${class,,}" in
  *kitty*|*alacritty*|*foot*|*ghostty*|*wezterm*|*konsole*|*terminal*|yazi) mods="CTRL SHIFT" ;;
  *) mods="CTRL" ;;
esac
hyprctl dispatch "hl.dsp.send_shortcut({ mods = \"$mods\", key = \"V\", window = \"activewindow\" })" >/dev/null
