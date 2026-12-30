#!/usr/bin/env bash
# apply-palette.sh - cascade the active Selene palette to the desktop.
# Reads ~/.config/selene/selene.json (paletteTokens + accent) and:
#  - publishes the colour hand-off: ~/.config/selene/palette.json + palette.css, the one
#    place app skins (Zen, Discord, Telegram, Steam... each in its own repo) read Selene's
#    live colours from. Selene never writes an app's own theme files. The painted lake in these
#    colours lies beside them, in ~/.config/selene/night/ (night-kit.sh).
#  - re-themes the desktop toolkit itself: kitty, GTK, Zed, cursor, Hyprland borders.
# Hooked from Vision / SeleneControl applyPalette. Safe: writes dedicated files /
# marker blocks only - never clobbers user config.
set -u
SELJSON="$HOME/.config/selene/selene.json"
SDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # for templates/
command -v jq >/dev/null || { echo "jq required"; exit 1; }
# one at a time: a second change while the first is still at work waits, so the last choice is the one that stays
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/selene-palette.lock"; flock -w 60 9      # one that hangs does not hold up the rest for good

# a file that cannot be read would give empty colours to every program: then nothing is touched
jq -e 'type == "object"' "$SELJSON" >/dev/null 2>&1 || { echo "apply-palette: cannot read $SELJSON, nothing changed" >&2; exit 1; }

# read a token with the Theme.qml default as fallback (empty paletteTokens = Selene defaults)
tok() { jq -r --arg k "$1" --arg d "$2" '.paletteTokens[$k] // $d' "$SELJSON" 2>/dev/null; }
ACCENT=$(jq -r '.accent // "#e2b96a"' "$SELJSON" 2>/dev/null)
VOID=$(tok void "#060818");           MIDNIGHT=$(tok midnight "#0c1230")
INDIGO=$(tok indigo "#141d44");       NEBULA=$(tok nebula "#3a2f6e")
ASTRAL=$(tok astral "#5a4a9c");       MAGENTA=$(tok magenta "#9d5bd2")
CRYSTAL=$(tok crystal "#5b8fe6");     CYAN=$(tok cyan "#8fd0ff")
STARLIGHT=$(tok starlight "#bfe3ff"); GOLD=$(tok gold "#e2b96a")
DEEPGOLD=$(tok deepgold "#b8923f");   MOONSTONE=$(tok moonstone "#f5ede4")
ROSE=$(tok rose "#d4899a");           TEAL=$(tok teal "#6abfbf")
AURORA=$(tok aurora "#7fdcb0")

# mix two hexes: mix <hexA> <hexB> <pct-of-B>
mix() {
  local a=${1#\#} b=${2#\#} p=$3
  printf '#%02x%02x%02x' \
    $(( (0x${a:0:2}*(100-p) + 0x${b:0:2}*p)/100 )) \
    $(( (0x${a:2:2}*(100-p) + 0x${b:2:2}*p)/100 )) \
    $(( (0x${a:4:2}*(100-p) + 0x${b:4:2}*p)/100 ))
}
# edit <sed script> <file>: a link of your own stays a link; where its target cannot be changed (a package's theme) it becomes a copy
edit() {
  local real; real="$(readlink -f "$2")"
  if [ -w "$real" ] && [ -w "${real%/*}" ]; then sed -i --follow-symlinks "$1" "$2"; return; fi
  if [ -L "$2" ]; then sed -i "$1" "$2" && chmod u+w "$2"; else sed -i "$1" "$2"; fi
}
# two derived roles, the same ones Theme.qml uses for quiet words and thin lines, so a skin never
# has to guess: "muted" is Theme.textSecondary over a panel, "lavender" a pale violet for borders
if [ "$(jq -r '.paletteTokens.starlight // empty' "$SELJSON" 2>/dev/null)" ]; then MIST=$(mix "$STARLIGHT" "$MOONSTONE" 35); else MIST="#bfd1ff"; fi
MUTED=$(mix "$MIST" "$MIDNIGHT" 22)
LAVENDER=$(mix "$ASTRAL" "#ffffff" 45)

# recolor a default-hex template on stdin → stdout: each Selene default token hex → the
# active palette's hex. Used for templates that reference the built-in palette (Zed).
recolor() {
  sed -E "s/#060818/$VOID/Ig; s/#0c1230/$MIDNIGHT/Ig; s/#141d44/$INDIGO/Ig; s/#3a2f6e/$NEBULA/Ig; s/#5a4a9c/$ASTRAL/Ig; s/#9d5bd2/$MAGENTA/Ig; s/#5b8fe6/$CRYSTAL/Ig; s/#8fd0ff/$CYAN/Ig; s/#bfe3ff/$STARLIGHT/Ig; s/#e2b96a/$GOLD/Ig; s/#b8923f/$DEEPGOLD/Ig; s/#f5ede4/$MOONSTONE/Ig; s/#d4899a/$ROSE/Ig; s/#6abfbf/$TEAL/Ig; s/#7fdcb0/$AURORA/Ig"
}

# ─────────── colour hand-off for app skins (palette.json + palette.css) ───────────
# Skins that opt into "follow Selene's colours" read (and may watch) these two files.
# Same data, two shapes: JSON for scripts, CSS custom properties for stylesheets.
# Written atomically (temp file + rename), so a watcher never reads half a file.
# Contract (version 1): the token names below + "accent", each "#rrggbb"; names may be added. "night" holds the nine
# colours of the painted lake (sky top and low, haze, shade, middle, light, warm, northern light low and high).
HANDOFF="$HOME/.config/selene"
mkdir -p "$HANDOFF"
NIGHT="$("$SDIR/night-kit.sh" colours 2>/dev/null)"      # nothing if it cannot be worked out: then the names are left out
PAL_NAMES="void midnight indigo nebula astral magenta crystal cyan starlight gold deepgold moonstone rose teal aurora muted lavender"
PAL_VALUES="$VOID $MIDNIGHT $INDIGO $NEBULA $ASTRAL $MAGENTA $CRYSTAL $CYAN $STARLIGHT $GOLD $DEEPGOLD $MOONSTONE $ROSE $TEAL $AURORA $MUTED $LAVENDER"
{
  printf '{\n  "version": 1,\n  "accent": "%s",\n  "tokens": {\n' "$ACCENT"
  set -- $PAL_VALUES; first=1
  for n in $PAL_NAMES; do
    [ $first -eq 1 ] || printf ',\n'; first=0
    printf '    "%s": "%s"' "$n" "$1"; shift
  done
  printf '\n  }'; [ -n "$NIGHT" ] && printf ',\n  "night": %s' "$NIGHT"
  printf '\n}\n'
} > "$HANDOFF/palette.json.tmp" && mv -f "$HANDOFF/palette.json.tmp" "$HANDOFF/palette.json"
{
  printf '/* generated by Selene apply-palette.sh - colour hand-off v1 (do not edit) */\n:root {\n'
  set -- $PAL_VALUES
  for n in $PAL_NAMES; do printf '  --selene-%s: %s;\n' "$n" "$1"; shift; done
  [ -n "$NIGHT" ] && jq -r 'to_entries[] | "  --selene-night-\(.key): \(.value);"' <<< "$NIGHT"
  # what turns the film of the northern light (Zen's skin) into these colours
  AURORA_MAP="$([ -n "$NIGHT" ] && "$SDIR/aurora-map.sh" "$(jq -r '."aurora-low"' <<< "$NIGHT")" "$(jq -r '."aurora-high"' <<< "$NIGHT")" 2>/dev/null)"
  [ -n "$AURORA_MAP" ] && printf '  --selene-night-aurora-map: %s;\n' "$AURORA_MAP"
  printf '  --selene-accent: %s;\n}\n' "$ACCENT"
} > "$HANDOFF/palette.css.tmp" && mv -f "$HANDOFF/palette.css.tmp" "$HANDOFF/palette.css"
# Discord watches its own themes folder, where a link points here: touched, it reads the colours again while it runs. Nothing is written into it.
for link in "$HOME/.config/vesktop/themes/selene-palette.css" "$HOME/.config/Vencord/themes/selene-palette.css"; do
  if [ -L "$link" ]; then touch -h "$link"; fi
done

# ─────────────────────────── kitty (live: SIGUSR1) ───────────────────────────
kdir="$HOME/.config/kitty"
if [ -d "$kdir" ]; then
  cat > "$kdir/selene-colors.conf" <<EOF
# generated by apply-palette.sh - Selene Vision palette (do not edit)
background            $MIDNIGHT
foreground            $MOONSTONE
cursor                $ACCENT
cursor_text_color     $VOID
selection_background  $ASTRAL
selection_foreground  $MOONSTONE
url_color             $CYAN
active_border_color   $ACCENT
inactive_border_color $INDIGO
active_tab_background   $ACCENT
active_tab_foreground   $VOID
inactive_tab_background $INDIGO
inactive_tab_foreground $MOONSTONE
color0  $VOID
color8  $INDIGO
color1  $ROSE
color9  $ROSE
color2  $AURORA
color10 $AURORA
color3  $GOLD
color11 $GOLD
color4  $CRYSTAL
color12 $CYAN
color5  $MAGENTA
color13 $MAGENTA
color6  $TEAL
color14 $CYAN
color7  $STARLIGHT
color15 $MOONSTONE
EOF
  grep -q "include selene-colors.conf" "$kdir/kitty.conf" 2>/dev/null \
    || printf '\n# Selene Vision palette\ninclude selene-colors.conf\n' >> "$kdir/kitty.conf"
  pkill -SIGUSR1 -x kitty 2>/dev/null || true   # live-reload every kitty
fi

# ──────────────────── GTK 3/4 - @define-color marker block ───────────────────
gtk_block() {
cat <<EOF
/* SELENE-PALETTE-START (generated by apply-palette.sh) */
@define-color accent_color $ACCENT;
@define-color accent_bg_color $ACCENT;
@define-color accent_fg_color $VOID;
@define-color window_bg_color $MIDNIGHT;
@define-color window_fg_color $MOONSTONE;
@define-color view_bg_color $VOID;
@define-color view_fg_color $MOONSTONE;
@define-color headerbar_bg_color $INDIGO;
@define-color headerbar_fg_color $MOONSTONE;
@define-color card_bg_color $INDIGO;
@define-color popover_bg_color $MIDNIGHT;
@define-color sidebar_bg_color $MIDNIGHT;
@define-color theme_selected_bg_color $ACCENT;
@define-color theme_selected_fg_color $VOID;
$([ "${1:-3}" = 4 ] && cat <<'VARS'
/* the same as variables: an imported theme (another shell's) that sets these would win otherwise */
:root {
  --accent-color: @accent_color; --accent-bg-color: @accent_bg_color; --accent-fg-color: @accent_fg_color;
  --window-bg-color: @window_bg_color; --window-fg-color: @window_fg_color;
  --view-bg-color: @view_bg_color; --view-fg-color: @view_fg_color;
  --headerbar-bg-color: @headerbar_bg_color; --headerbar-fg-color: @headerbar_fg_color;
  --card-bg-color: @card_bg_color; --popover-bg-color: @popover_bg_color; --sidebar-bg-color: @sidebar_bg_color;
}
VARS
)
/* SELENE-PALETTE-END */
EOF
}
for gc in "$HOME/.config/gtk-3.0/gtk.css" "$HOME/.config/gtk-4.0/gtk.css"; do
  [ -f "$gc" ] || { mkdir -p "$(dirname "$gc")"; : > "$gc"; }
  edit '/SELENE-PALETTE-START/,/SELENE-PALETTE-END/d' "$gc"   # drop old block (preserve the rest)
  [ -s "$gc" ] && [ -n "$(tail -c1 "$gc")" ] && printf '\n' >> "$gc"   # ensure trailing newline (never glue)
  case "$gc" in *gtk-4*) gtk_block 4 ;; *) gtk_block 3 ;; esac >> "$gc"
done

# ───────────────── Zed (themes/selene.json - hot-reloads when active) ─────────────────
if [ -d "$HOME/.config/zed" ] && [ -f "$SDIR/templates/zed-theme.json" ]; then
  mkdir -p "$HOME/.config/zed/themes"
  recolor < "$SDIR/templates/zed-theme.json" > "$HOME/.config/zed/themes/selene.json"
  if ! grep -q '"Selene Cosmic"' "$HOME/.config/zed/settings.json" 2>/dev/null && command -v notify-send >/dev/null; then
    notify-send -a Selene "Zed" "Select the \"Selene Cosmic\" theme in Zed (one time only)."
  fi
fi

# ───────────────── Smaller programs: Qt, btop, OBS, mpv, imv, wofi, fuzzel, prompt ─────────────────
# shellcheck source=app-colors.sh
. "$SDIR/app-colors.sh"

# ───────────────── Pointer (drawn again when its colours changed) ─────────────────
if [ -x "$SDIR/build-cursor-theme.sh" ]; then
  "$SDIR/build-cursor-theme.sh" --if-changed || echo "the pointer was not drawn again (non-fatal)"
fi

# ───────── Hyprland window borders + shadow (live: hyprctl eval) ─────────
# The active border and shadow are the "comet" gradient defined in hyprland.lua
# from these tokens; rebuild them from the live palette and push them live.
# Per-stop alpha suffixes match the Lua config (border: head opaque → tail fading
# into deep space; shadow: the same stops scaled down to a halo).
# `hyprctl keyword` can't work with the Lua config - this goes through eval.
# `hyprctl reload` would revert this to the Lua literals - it's re-pushed on the
# next palette apply, and the Lua defaults already match the default palette.
if command -v hyprctl >/dev/null; then
  ab() { echo "\"rgba(${1#\#}$2)\""; }   # ab <hex> <aa>  →  "rgba(RRGGBBaa)"
  border="{ $(ab "$MOONSTONE" ff), $(ab "$STARLIGHT" ee), $(ab "$CYAN" cc), $(ab "$CRYSTAL" 99), $(ab "$ASTRAL" 66), $(ab "$NEBULA" 33), $(ab "$INDIGO" 11), $(ab "$ASTRAL" 2e) }"
  shadow="{ $(ab "$MOONSTONE" 22), $(ab "$STARLIGHT" 1e), $(ab "$CYAN" 1a), $(ab "$CRYSTAL" 14), $(ab "$ASTRAL" 0d), $(ab "$NEBULA" 07), $(ab "$INDIGO" 02), $(ab "$ASTRAL" 06) }"
  hyprctl eval "hl.config({
    general = { col = {
      active_border   = { colors = $border, angle = 45 },
      inactive_border = $(ab "$INDIGO" aa),
    } },
    decoration = { shadow = { color = { colors = $shadow, angle = 45 } } },
  })" >/dev/null 2>&1
fi

# ───────── the painted lake for app skins: about two seconds of quiet work, so it comes last ─────────
"$SDIR/night-kit.sh" >/dev/null 2>&1 || echo "night pictures not built (non-fatal)"

echo "apply-palette: done (accent=$ACCENT)"
