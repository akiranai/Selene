#!/usr/bin/env bash
# brightness.sh get [screen:±n …] | set <0-100> [screen:±n …] | screens - brightness of every screen of this machine.
#   set 60 DP-2:-15 panel:+10   60 everywhere, 45 on DP-2, 70 on the built-in panel
#   screens                     the screens that can be set, one per line
#   built-in panel    → brightnessctl (when /sys/class/backlight has one)
#   external monitors → ddcutil, on the buses in $SELENE_DDC_BUSES ("4 5", from selene.json's
#                       ddcBuses) or, when that is empty, the ones ddcutil finds. Finding takes
#                       seconds, so it is remembered until a screen is plugged in or out.
set -u
drm="${SELENE_SYS_DRM:-/sys/class/drm}"
bl="${SELENE_SYS_BACKLIGHT:-/sys/class/backlight}"
cache="${XDG_RUNTIME_DIR:-/tmp}/selene-ddc-screens"      # screens / buses / bus=connector

panel() { command -v brightnessctl >/dev/null && [ -n "$(ls -A "$bl" 2>/dev/null)" ]; }

buses() {
  command -v ddcutil >/dev/null || return 0
  if [ -n "${SELENE_DDC_BUSES:-}" ]; then echo "$SELENE_DDC_BUSES"; return; fi
  detect; sed -n 2p "$cache" 2>/dev/null
}
# the connector of a bus ("DP-1"), or the bus number when ddcutil could not tell
name_of() { local n; n="$(sed -n 3p "$cache" 2>/dev/null | tr ' ' '\n' | sed -n "s/^$1=//p")"; echo "${n:-$1}"; }
detect() {
  local screens found
  # external outputs in use right now; none → nothing to look for
  screens="$(grep -lx connected "$drm"/card*-*/status 2>/dev/null | grep -vE -- '-(eDP|LVDS|DSI)-' | sort | tr '\n' ' ')"
  [ -n "$screens" ] || { rm -f "$cache"; return 0; }
  [ "$(sed -n 1p "$cache" 2>/dev/null)" = "$screens" ] && return 0
  # only "Display N" blocks: a laptop's own panel is listed too, as "Invalid display"
  found="$(ddcutil detect --brief 2>/dev/null | awk '
    /^[^ \t]/ { good = /^Display [0-9]/ }
    good && /I2C bus:/ { sub(/.*i2c-/, ""); bus = $1; b = b bus " " }
    good && /DRM[ _]connector:/ { sub(/.*card[0-9]+-/, ""); n = n bus "=" $1 " " }
    END { print b; print n }')"
  [ -n "${found%%$'\n'*}" ] && printf '%s\n%s\n' "$screens" "$found" > "$cache"
  return 0
}

# corrections given after the command: "DP-2:-15"
trims=(); for a in "${@:2}"; do [[ "$a" =~ ^[A-Za-z0-9-]+:[+-]?[0-9]{1,3}$ ]] && trims+=("${a/:+/:}"); done
trim() { local t v=0; for t in "${trims[@]}"; do [ "${t%:*}" = "$1" ] && v=${t##*:}; done; echo "$v"; }
clamp() { echo $(( $1 < 1 ? 1 : $1 > 100 ? 100 : $1 )); }
level() { clamp $(( n + $(trim "$1") )); }

case "${1:-}" in
  get)     # the common level: what a screen shows, minus its own correction
    if panel; then brightnessctl -c backlight -m | awk -F, '{ sub(/%/, "", $4); print $4; exit }' | { read -r v && clamp $(( v - $(trim panel) )); }
    else for b in $(buses); do ddcutil --bus "$b" getvcp 10 --brief 2>/dev/null | awk '{ print $4 }' | { read -r v && clamp $(( v - $(trim "$(name_of "$b")") )); }; break; done; fi ;;
  set)
    case "${2:-}" in ''|*[!0-9]*) echo "usage: brightness.sh set <0-100>" >&2; exit 2 ;; esac
    n=$2; [ "$n" -gt 100 ] && n=100
    # never all the way dark on a built-in panel: there may be no other screen to undo it on
    panel && brightnessctl -c backlight -q set "$(level panel)%" >/dev/null &
    # names for the corrections; buses() has just looked unless the numbers were given
    bs="$(buses)"; [ ${#trims[@]} -gt 0 ] && [ -n "${SELENE_DDC_BUSES:-}" ] && detect
    for b in $bs; do ddcutil --bus "$b" setvcp 10 "$(level "$(name_of "$b")")" >/dev/null 2>&1 & done
    wait ;;
  screens)
    panel && echo panel
    bs="$(buses)"; [ -n "${SELENE_DDC_BUSES:-}" ] && detect; for b in $bs; do name_of "$b"; done ;;
  *) echo "usage: brightness.sh get | set <0-100> [screen:±n …] | screens" >&2; exit 2 ;;
esac
