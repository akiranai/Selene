#!/usr/bin/env bash
# selene-showcase.sh - automated tour of every Selene feature, scene by scene.
# Hands-off and screen-recording friendly: each surface opens, lingers, closes;
# ambient features (toasts, cursor trail, palette crossfade, screensaver) are
# triggered in between. Everything is restored on exit - including Ctrl-C.
#
#   scripts/selene-showcase.sh           # default pacing (~5 s per scene)
#   scripts/selene-showcase.sh -d 3      # quicker pass
#   SHOWCASE_DWELL=8 scripts/...         # slower, via env
#
# Cursor-effects scene needs ydotoold running (movement only); it is skipped
# with a hint otherwise. Fullscreen apps suppress effects (game detection) -
# un-fullscreen before recording.
set -u

DWELL="${SHOWCASE_DWELL:-5}"
while getopts "d:h" opt; do case "$opt" in
  d) DWELL="$OPTARG" ;;
  h) sed -n '2,14p' "$0"; exit 0 ;;
  *) exit 1 ;;
esac; done

SELJSON="$HOME/.config/selene/selene.json"

ipc() { qs ipc -c selene call "$@" >/dev/null 2>&1; }

# ── preflight ───────────────────────────────────────────────────────────────
if ! qs ipc -c selene call sleeptimer state >/dev/null 2>&1; then
  echo "selene-showcase: the Selene shell is not reachable over IPC (is qs running?)" >&2
  exit 1
fi
command -v jq >/dev/null || { echo "jq required"; exit 1; }

# ── cleanup - leave the desktop exactly as found, even on Ctrl-C ───────────
OPEN_TARGET=""           # overlay currently held open by show()
PALETTE_BAK=""           # jq snapshot of accent/palette keys, set by the swap scene
cleanup() {
  trap - EXIT INT TERM
  [ -n "$OPEN_TARGET" ] && ipc "$OPEN_TARGET" toggle
  ipc idle exit
  ipc sleeptimer cancel
  ipc notifications dismiss
  if [ -n "$PALETTE_BAK" ] && [ -f "$PALETTE_BAK" ]; then
    jq --indent 4 --slurpfile bak "$PALETTE_BAK" \
       '.accent = $bak[0].accent | .paletteTokens = $bak[0].paletteTokens | .activePalette = $bak[0].activePalette' \
       "$SELJSON" > "$SELJSON.tmp" && mv "$SELJSON.tmp" "$SELJSON"
    rm -f "$PALETTE_BAK"
  fi
  echo
  echo "── showcase over - everything restored ──"
}
trap cleanup EXIT
trap 'exit 130' INT TERM   # route signals through the EXIT trap - and STOP the tour

scene() {  # scene "Title" "subtitle"
  echo
  echo "── $1 ── ${2:-}"
  notify-send -a Selene -t 3500 -h string:category:x-selene "$1" "${2:-}" 2>/dev/null
  sleep 1.2
}

show() {  # show <ipc-target> [dwell] - open, linger, close
  OPEN_TARGET="$1"
  ipc "$1" toggle
  sleep "${2:-$DWELL}"
  ipc "$1" toggle
  OPEN_TARGET=""
  sleep 0.8
}

# ════════════════════════════════════════════════════════════════════════════
scene "Selene" "guided tour - touch nothing"
sleep 1

# ── notifications: one toast per category ───────────────────────────────────
scene "Notifications" "five categories, five accents"
notify-send -a Demo            "Information"    "default toast - aurora accent"
sleep 0.9
notify-send -a Telegram -h string:category:im.received \
                               "Message"        "messaging - crystal accent"
sleep 0.9
notify-send -a Pacman          "Update"         "packages & software - magenta accent"
sleep 0.9
notify-send -a Selene -h string:category:x-selene \
                               "Celestial"      "lunar events - gold accent"
sleep 0.9
notify-send -a Vigile -u critical \
                               "Critical"       "stays until dismissed - rose accent"
sleep "$DWELL"
ipc notifications dismiss
sleep 0.8

# ── launcher ─────────────────────────────────────────────────────────────────
scene "Launcher" "constellation disc + command drawer (Tab)"
show launcher

# ── carousel: console → desktops → power menu - comet wipe between each ──
# (order from CarouselManager.surfaces: … console → overview → power …)
scene "Carousel" "lunar console → desktops → screensaver, swept by the comet"
OPEN_TARGET="console"
ipc console toggle;  sleep "$DWELL"
OPEN_TARGET="overview"
ipc carousel next;   sleep "$DWELL"
OPEN_TARGET="power"
ipc carousel next;   sleep "$DWELL"
ipc power toggle
OPEN_TARGET=""
sleep 0.8

# ── surface gallery ──────────────────────────────────────────────────────────
scene "Astrolabe"   "system dashboard";        show astrolabe
scene "Météore"     "living weather sky";              show meteore
scene "Sky chart" "live stars & satellites"; show skychart
scene "Journal"     "notification history";           show journal
scene "Vision"      "palette laboratory";             show vision
scene "Clipboard"   "clipboard history";              show clipboard
scene "Sigils"      "pictograms & emojis";            show sigils
scene "Shortcuts"   "keybinding visualizer";          show shortcuts
scene "Settings"    "the configuration codex";      show settings
scene "Switcher"    "SUPER+TAB panorama";             show switcher

# ── bar bits: OSD + popovers ────────────────────────────────────────────────
scene "Bar" "brightness OSD, Wi-Fi and audio panels"
ipc osd showBrightness 50
sleep 2
ipc popover toggle wifi;  sleep "$DWELL"; ipc popover toggle wifi
sleep 0.6
ipc popover toggle audio; sleep "$DWELL"; ipc popover toggle audio
sleep 0.8

# ── sleep timer chip ────────────────────────────────────────────────────────
scene "Timer" "countdown in the bar (cancelled at the end)"
ipc sleeptimer arm lock 90
sleep "$DWELL"
ipc sleeptimer cancel
sleep 0.8

# ── cursor effects: braid trail + smoke (movement only) ─────────────────────
if pgrep -x ydotoold >/dev/null 2>&1 && command -v ydotool >/dev/null; then
  scene "Cursor" "golden braid, smoke, dynamic pose"
  for pass in 1 2 3; do
    for i in $(seq 0 23); do                       # one smooth loop per pass
      a=$(( i * 15 ))
      dx=$(awk -v a="$a" 'BEGIN{printf "%d", 38*cos(a*3.14159/180)}')
      dy=$(awk -v a="$a" 'BEGIN{printf "%d", 22*sin(2*a*3.14159/180)}')
      ydotool mousemove -x "$dx" -y "$dy"
      sleep 0.02
    done
  done
  sleep 2
else
  echo "── Cursor ── (skipped: ydotoold is not running - move the mouse yourself!)"
  sleep "$DWELL"
fi

# ── palette crossfade: accent swap, live, then restored ─────────────────────
scene "Palette" "l'accent glisse vers le cyan… puis revient"
PALETTE_BAK="$(mktemp /tmp/selene-showcase-palette.XXXXXX)"
jq '{accent: (.accent // "#e2b96a"), paletteTokens: (.paletteTokens // {}), activePalette: (.activePalette // "")}' \
   "$SELJSON" > "$PALETTE_BAK"
jq --indent 4 '.accent = "#8fd0ff"' "$SELJSON" > "$SELJSON.tmp" && mv "$SELJSON.tmp" "$SELJSON"
sleep "$DWELL"
jq --indent 4 --slurpfile bak "$PALETTE_BAK" \
   '.accent = $bak[0].accent | .paletteTokens = $bak[0].paletteTokens | .activePalette = $bak[0].activePalette' \
   "$SELJSON" > "$SELJSON.tmp" && mv "$SELJSON.tmp" "$SELJSON"
rm -f "$PALETTE_BAK"; PALETTE_BAK=""
sleep 2

# ── lock screen (safe preview - never actually locks) ───────────────────────
scene "Lock" "lock screen preview"
ipc lockpreview open
sleep "$DWELL"
ipc lockpreview toggle
sleep 0.8

# ── vitrine: the idle screensaver ────────────────────────────────────────────
scene "Showcase" "the screensaver - windows orbiting the moon"
ipc idle enter
sleep $(( DWELL * 2 ))
ipc idle exit
sleep 1

notify-send -a Selene -t 6000 -h string:category:x-selene \
            "End of the tour" "that was Selene ✦ thank you!"
