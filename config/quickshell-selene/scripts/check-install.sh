#!/usr/bin/env bash
# check-install.sh - the installer gives a new desktop the keyboard its owner has now, not the author's, and each set of workspaces a screen of its own;
# an update brings the new Hyprland files and keeps what the owner changed (hypr/scripts/adopt-update.py, on a small made-up release).
cd "$(dirname "${BASH_SOURCE[0]}")/../../.." || exit 1
fail=0; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir "$T/bin"
is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1: got '$2', want '$3'"; fail=1; fi; }
eval "$(sed -n '/^keyboard_now()/,/^}/p;/^apply_keyboard()/,/^}/p;/^pick()/,/^}/p' install.sh)"
type keyboard_now apply_keyboard > /dev/null 2>&1 || { echo "  FAIL  the installer has no keyboard step"; exit 1; }
ok() { :; }
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }      # a stand-in for a program
now() { PATH="$T/bin:$PATH" keyboard_now; }
stub localectl 'printf "   System Locale: LANG=de_DE.UTF-8\n       X11 Layout: de\n      X11 Variant: nodeadkeys\n"'
stub hyprctl 'case "$*" in *kb_layout*) echo "{\"option\":\"input:kb_layout\",\"str\":\"fr,us\"}";; *) echo "{\"option\":\"input:kb_variant\",\"str\":\"bepo,\"}";; esac'
is "in a running Hyprland: the layout in use"      "$(now)" "fr,us|bepo,"
stub hyprctl 'exit 1'
is "elsewhere: the layout of the system"           "$(now)" "de|nodeadkeys"
stub localectl 'printf "       X11 Layout: (unset)\n"'
is "nothing known: us"                             "$(now)" "us|"
stub localectl 'printf "       X11 Layout: us\"; os.execute(\"x\n"'
is "nothing that could be more than a layout"      "$(now)" "us|"
cp config/hypr/hyprland.lua "$T/h.lua"; apply_keyboard "$T/h.lua" "de" "nodeadkeys"
is "written into the new config"                   "$(sed -nE 's/^ *kb_(layout|variant) *= *"([^"]*)".*/\2/p' "$T/h.lua" | paste -sd'|')" "de|nodeadkeys"
is "and nothing else is changed"                   "$(diff config/hypr/hyprland.lua "$T/h.lua" | grep -c '^>')" "2"
MONS=(eDP-1 HDMI-A-1 DP-3); P() { local a b; a="$(pick "$1" "")"; b="$(pick "$2" "$a")"; echo "${MONS[$a]} ${MONS[$b]}"; }
is "two screens by their numbers"                  "$(P 2 0)" "DP-3 eDP-1"
is "Enter twice: the first and the second"         "$(P "" "")" "eDP-1 HDMI-A-1"
is "never both sets on one screen"                 "$(P 1 ""; P 1 01)" $'HDMI-A-1 eDP-1\nHDMI-A-1 eDP-1'
is "a number that is not there, a word, a command" "$(P 7 x; P 'a[$(touch "$T/ran")]' 99999999999999999999; cat "$T/ran" 2>&1 | grep -c "No such")" $'eDP-1 HDMI-A-1\neDP-1 HDMI-A-1\n1'
# an update: a small repository with an old and a new release, and a copy that somebody made their own
is "the installer asks it on an update"            "$(grep -c 'scripts/adopt-update.py' install.sh)" 1
U="$PWD/config/hypr/scripts/adopt-update.py"; V=$T/repo/config/hypr; C=$T/home/.config/hypr
G() { git -C "$T/repo" -c user.name=t -c user.email=t@example.invalid "$@" > /dev/null 2>&1; }
mkdir -p "$V/scripts" "$T/home"; G init
printf '%s\n' 'local screens = { "DP-2", "DP-1" }' '-- a' 'local kb = {' '    kb_layout = "us",  -- old words' '}' '-- b' 'local lock = "old"' '-- c' 'local dim = 1' '-- d' > "$V/hyprland.lua"
printf 'echo old\n' > "$V/scripts/a.sh"; G add -A; G commit -m old
sed -i -e 's/old words/new words/' -e 's/"old"/"new"/' -e 's/dim = 1/dim = 2/' "$V/hyprland.lua"; printf 'local added = true\n' >> "$V/hyprland.lua"
printf 'echo new\n' > "$V/scripts/a.sh"; printf 'echo more\n' > "$V/scripts/b.sh"; chmod +x "$V/scripts/b.sh"; G add -A; G commit -m new
person() {  # the old release as the installer wrote it for two other screens and a Belgian keyboard, then changed by hand
    rm -rf "$C" "$C".bak-*; mkdir -p "$C/scripts"; printf 'echo old\n' > "$C/scripts/a.sh"
    git -C "$T/repo" show HEAD~:config/hypr/hyprland.lua | sed -e 's/"DP-2", "DP-1"/"eDP-1", "HDMI-A-1"/' -e 's/kb_layout = "us"/kb_layout = "be"/' > "$C/hyprland.lua"
    printf 'local own = 1\n' >> "$C/hyprland.lua"
}
up() { HOME=$T/home python3 "$U" "$T/repo" "$C" now 2>&1; }
line() { grep -cF -- "$1" "$C/hyprland.lua"; }
person; out=$(up)
is "update: the new lines come in"                 "$(line 'lock = "new"'),$(line 'dim = 2'),$(line 'added = true')" "1,1,1"
is "update: screens, keyboard and own line stay"   "$(line '"eDP-1", "HDMI-A-1"'),$(line '"be"'),$(line 'own = 1')" "1,1,1"
is "update: scripts you never changed are new"     "$(cat "$C/scripts/a.sh" "$C/scripts/b.sh" | paste -sd' '),$([ -x "$C/scripts/b.sh" ] && echo runs)" "echo new echo more,runs"
is "update: a copy of how it was"                  "$(cat "$C".bak-now/scripts/a.sh)" "echo old"
sum=$(cat "$C/hyprland.lua"); up > /dev/null
is "update: a second run changes nothing"          "$([ "$sum" = "$(cat "$C/hyprland.lua")" ] && echo same),$(ls -d "$C".bak-* | wc -l)" "same,1"
person; sed -i 's/"old"/"mine"/' "$C/hyprland.lua"; out=$(up)
is "update: changed by both, yours stays"          "$(line '"mine"'),$(line 'dim = 2'),$(grep -c 'line 7: local lock = "mine"' <<<"$out")" "1,1,1"
person; sed -i '/"old"/a local beside = 1' "$C/hyprland.lua"; out=$(up)
is "update: a line next to a new one is no clash"  "$(line 'lock = "new"'),$(line 'beside = 1'),$(grep -c 'same lines' <<<"$out")" "1,1,0"
person; chmod a-w "$C/hyprland.lua"; sum=$(cat "$C/hyprland.lua"); out=$(up)
is "update: a read-only file is left, and named"   "$([ "$sum" = "$(cat "$C/hyprland.lua")" ] && echo same),$(grep -c 'read-only' <<<"$out")" "same,1"
person; printf 'local broken = = 1\n' >> "$V/hyprland.lua"; G commit -am broken; sum=$(cat "$C/hyprland.lua"); out=$(up); G reset --hard HEAD~
is "update: a merge that does not load is not written" "$([ "$sum" = "$(cat "$C/hyprland.lua")" ] && echo same),$(grep -c 'YOURS stays' <<<"$out")" "same,1"
person; rm -rf "$C"; ln -s "$V" "$C"; out=$(up)
is "update: a link into the repository"            "$(grep -c 'nothing to do' <<<"$out"),$(git -C "$T/repo" status --porcelain | wc -l)" "1,0"
rm "$C"; person; rm -rf "$T/repo/.git"; sum=$(cat "$C/hyprland.lua"); up > /dev/null; rc=$?
is "update: without history it says it cannot"     "$rc,$([ "$sum" = "$(cat "$C/hyprland.lua")" ] && echo same)" "3,same"
[ $fail = 0 ] && echo "all good"; exit $fail
