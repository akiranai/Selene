#!/usr/bin/env bash
# Selene keyboard switcher — one key (Super+Alt+Space) cycles every layout in
# Hyprland's input.kb_layout ("be,us" → Belgian, US) and then Japanese (fcitx5 + Mozc).
#
# Who does what:
#   • Hyprland owns the real keyboard layout (works everywhere: games, lock screen, XWayland).
#   • fcitx5 only adds Japanese on top. On Hyprland fcitx5 cannot change the compositor's
#     layout, and it mis-translates keys when its group layout differs from the compositor's,
#     so every Hyprland layout gets a matching fcitx5 group of the same name ("be", "us"), and
#     the "ja" group = first layout + Mozc. This script switches both sides together.
#
#   keyboard-layout.sh            cycle to the next mode
#   keyboard-layout.sh <mode>     jump to a mode: a layout code (be, us…) or ja
#   keyboard-layout.sh --current  print the current mode
#   keyboard-layout.sh --list     every mode: code, name, 1 for the current one (tabs between)
#   keyboard-layout.sh --sign     for the locked screen: the layout that is on, with its variant ("us intl"); nothing when it is the only one
#   keyboard-layout.sh --setup    (re)write the fcitx5 profile to match kb_layout
#
# On the locked screen Japanese rests: a password is typed key by key, never composed. The key goes round the plain layouts only.
set -u

PROFILE="$HOME/.config/fcitx5/profile"
FCONF="$HOME/.config/fcitx5/config"
STATE="${XDG_RUNTIME_DIR:-/tmp}/selene-kbd-notify-id"

# The main keyboard, but never one that a program made up: while a text field is in use fcitx5's own is the main one, and until the first key it
# says "first layout", whichever is on. The keyboard plugged in for the longest time has followed every change.
keyboard() {
    hyprctl devices -j 2>/dev/null | jq -r "[.keyboards[] | select(.name | startswith(\"hl-virtual-keyboard\") | not)] as \$own
        | ((\$own | map(select(.main))) + \$own + [.keyboards[] | select(.main)])[0] | $1"
}
layouts() { keyboard '.layout // empty'; }      # its comma list, e.g. "be,us"
layout_index() { keyboard '.active_layout_index // 0'; }
locked() { hyprctl -j locked 2>/dev/null | grep -q 'locked.*true'; }
have_ja() {
    ! locked && command -v fcitx5-remote >/dev/null 2>&1 && fcitx5-remote --check >/dev/null 2>&1 \
        && [ -f "$PROFILE" ] && grep -qx 'Name=mozc' "$PROFILE"
}

label() {
    case "$1" in
        be) echo "Belgian (AZERTY)" ;;   fr) echo "French (AZERTY)" ;;
        us) echo "English US (QWERTY)" ;; gb) echo "English UK (QWERTY)" ;;
        de) echo "German (QWERTZ)" ;;     ja) echo "日本語 — Japanese (Mozc)" ;;
        *)  echo "$1" ;;
    esac
}

current() {
    if have_ja && [ "$(fcitx5-remote -n 2>/dev/null)" = mozc ]; then echo ja; return; fi
    IFS=',' read -r -a L <<<"$(layouts)"
    echo "${L[$(layout_index)]:-${L[0]:-us}}"
}

notify() {  # one toast that replaces itself; never over a fullscreen game, nor on the locked screen, which shows the layout itself
    command -v notify-send >/dev/null 2>&1 && ! locked || return 0
    [ "$(hyprctl activewindow -j 2>/dev/null | jq -r '.fullscreen // 0')" = 0 ] || return 0
    local prev; prev=$(cat "$STATE" 2>/dev/null)
    notify-send -a Selene -t 1400 -p ${prev:+-r "$prev"} "Keyboard" "$(label "$1")" >"$STATE" 2>/dev/null
}

set_mode() {
    local mode="$1" i
    IFS=',' read -r -a L <<<"$(layouts)"
    [ "${#L[@]}" -gt 0 ] || { echo "no keyboard found" >&2; return 1; }
    if [ "$mode" = ja ]; then
        have_ja || { echo "Japanese needs fcitx5 + fcitx5-mozc running (keyboard-layout.sh --setup)" >&2; return 1; }
        hyprctl switchxkblayout all 0 >/dev/null
        fcitx5-remote -g ja; fcitx5-remote -o
    else
        for i in "${!L[@]}"; do [ "${L[$i]}" = "$mode" ] && break; done
        [ "${L[$i]}" = "$mode" ] || { echo "layout '$mode' is not in kb_layout (${L[*]})" >&2; return 1; }
        hyprctl switchxkblayout all "$i" >/dev/null
        if command -v fcitx5-remote >/dev/null 2>&1 && fcitx5-remote --check >/dev/null 2>&1; then
            fcitx5-remote -g "$mode"; fcitx5-remote -c
        fi
    fi
    echo "$mode" >"${XDG_RUNTIME_DIR:-/tmp}/selene-keyboard"   # the bar chip watches this
    notify "$mode"
}

cycle() {
    local cur modes i
    IFS=',' read -r -a modes <<<"$(layouts)"
    have_ja && modes+=(ja)
    cur=$(current)
    for i in "${!modes[@]}"; do
        if [ "${modes[$i]}" = "$cur" ]; then set_mode "${modes[$(( (i + 1) % ${#modes[@]} ))]}"; return; fi
    done
    set_mode "${modes[0]}"
}

setup() {  # fcitx5 groups mirroring kb_layout, plus "ja"; hotkeys off (this script owns switching)
    local L first i n=0 running=0
    IFS=',' read -r -a L <<<"$(layouts)"
    [ "${#L[@]}" -gt 0 ] || { echo "run inside Hyprland" >&2; return 1; }
    first="${L[0]}"
    if fcitx5-remote --check >/dev/null 2>&1; then running=1; fcitx5-remote -e; sleep 1; fi
    mkdir -p "$(dirname "$PROFILE")"
    [ -f "$PROFILE" ] && cp -a "$PROFILE" "$PROFILE.bak-$(date +%Y%m%d-%H%M%S)"
    {
        for i in "${!L[@]}"; do
            printf '[Groups/%d]\nName=%s\nDefault Layout=%s\nDefaultIM=keyboard-%s\n\n' "$n" "${L[$i]}" "${L[$i]}" "${L[$i]}"
            printf '[Groups/%d/Items/0]\nName=keyboard-%s\nLayout=\n\n' "$n" "${L[$i]}"
            n=$((n + 1))
        done
        printf '[Groups/%d]\nName=ja\nDefault Layout=%s\nDefaultIM=mozc\n\n' "$n" "$first"
        printf '[Groups/%d/Items/0]\nName=keyboard-%s\nLayout=\n\n' "$n" "$first"
        printf '[Groups/%d/Items/1]\nName=mozc\nLayout=\n\n' "$n"
        printf '[GroupOrder]\n'
        for i in "${!L[@]}"; do printf '%d=%s\n' "$i" "${L[$i]}"; done
        printf '%d=ja\n' "$n"
    } >"$PROFILE"
    if [ ! -f "$FCONF" ]; then
        # Super+Space is the launcher and Ctrl+Space is autocomplete in editors: fcitx5's own
        # default hotkeys would steal both inside text fields. One shared on/off state for all
        # windows, so the switch key means the same thing everywhere.
        cat >"$FCONF" <<'EOF'
[Hotkey]
EnumerateWithTriggerKeys=False
EnumerateSkipFirst=False

[Hotkey/TriggerKeys]

[Hotkey/EnumerateForwardKeys]

[Hotkey/EnumerateBackwardKeys]

[Hotkey/EnumerateGroupForwardKeys]

[Hotkey/EnumerateGroupBackwardKeys]

[Hotkey/ActivateKeys]

[Hotkey/DeactivateKeys]

[Hotkey/AltTriggerKeys]

[Behavior]
ActiveByDefault=False
ShareInputState=All
ShowInputMethodInformation=False
ShowFirstInputMethodInformation=False
EOF
    else
        echo "kept existing $FCONF — make sure ShareInputState=All and the Super/Ctrl+Space hotkeys are cleared"
    fi
    [ "$running" = 1 ] && { setsid -f fcitx5 -d --replace >/dev/null 2>&1; sleep 1; }
    echo "fcitx5 groups: ${L[*]} ja"
}

case "${1:-}" in
    "")         cycle ;;
    --current)  current ;;
    --list)     cur="$(current)"; IFS=',' read -r -a M <<<"$(layouts)"; have_ja && M+=(ja)
                for m in "${M[@]}"; do printf '%s\t%s\t%s\n' "$m" "$(label "$m")" "$([ "$m" = "$cur" ] && echo 1 || echo 0)"; done ;;
    --sign)     keyboard '((.layout // "") | split(",")) as $l | .active_layout_index as $i | select(($l | length) > 1)
                    | "\($l[$i]) \((.variant // "") | split(",")[$i] // "")" | gsub("[()_ ]+"; " ")' ;;
    --setup)    setup ;;
    -h|--help)  sed -n '2,19p' "$0" ;;
    *)          set_mode "$1" ;;
esac
