#!/usr/bin/env bash
# lid.sh closed | open | check - the laptop's own screen follows the lid while a monitor is plugged in.
#   closed  with a monitor: switch the panel off, its workspaces move over. Without one: nothing,
#           logind suspends the machine (hypridle locks first).
#   open    panel back on, with the mode, place and scale it had
#   check   a monitor was unplugged: never leave the machine with no screen on
set -u
state="${XDG_RUNTIME_DIR:-/tmp}/selene-lid-panel-${HYPRLAND_INSTANCE_SIGNATURE:-}"      # of this Hyprland: one that crashed leaves nothing to the next
mons() { hyprctl monitors -j 2>/dev/null; }
internal='test("^(eDP|LVDS|DSI)")'

back_on() {
  [ -s "$state" ] || return 0
  IFS=$'\t' read -r name mode pos scale < "$state"
  hyprctl eval "hl.monitor({ output = \"$name\", mode = \"$mode\", position = \"$pos\", scale = $scale, disabled = false })" >/dev/null && rm -f "$state"
}

case "${1:-}" in
  closed)
    [ "$(mons | jq "[.[] | select(.name | $internal | not)] | length")" -gt 0 ] 2>/dev/null || exit 0
    panel="$(mons | jq -r "first(.[] | select(.name | $internal)) | [.name, \"\(.width)x\(.height)@\(.refreshRate)\", \"\(.x)x\(.y)\", .scale] | @tsv")"
    [ -n "$panel" ] || exit 0
    printf '%s\n' "$panel" > "$state" || exit 1      # without a way back it stays on
    hyprctl eval "hl.monitor({ output = \"${panel%%$'\t'*}\", disabled = true })" >/dev/null ;;
  open) back_on ;;
  check) [ "$(mons | jq '[.[] | select(.name != "FALLBACK")] | length')" -gt 0 ] 2>/dev/null || back_on; exit 0 ;;     # FALLBACK: Hyprland's stand-in, no screen; no answer: rather on
  *) echo "usage: lid.sh closed | open | check" >&2; exit 2 ;;
esac
