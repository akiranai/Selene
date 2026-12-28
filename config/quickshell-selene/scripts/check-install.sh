#!/usr/bin/env bash
# check-install.sh - the installer gives a new desktop the keyboard its owner has now, not the author's.
cd "$(dirname "${BASH_SOURCE[0]}")/../../.." || exit 1
fail=0; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir "$T/bin"
is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1: got '$2', want '$3'"; fail=1; fi; }
eval "$(sed -n '/^keyboard_now()/,/^}/p;/^apply_keyboard()/,/^}/p' install.sh)"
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
[ $fail = 0 ] && echo "all good"; exit $fail
