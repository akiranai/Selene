#!/usr/bin/env bash
# check-is-game.sh - does scripts/is-game.sh say yes only when a window is surely a game?
# A fake hyprctl and made-up process folders: no real window or process is looked at.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
t="$(mktemp -d)"; mkdir -p "$t/bin" "$t/proc/7"; export PATH="$t/bin:$PATH" SELENE_PROC="$t/proc" T="$t"
printf '#!/bin/sh\ncat "$T/win"\n' > "$t/bin/hyprctl"; chmod +x "$t/bin/hyprctl"
bad=0; is() { got="$(bash "$here/is-game.sh" 2>&1)"; if [ "$got" = "$2" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got '$got', want '$2')"; bad=1; fi; }
win() { printf '{"pid":%s,"contentType":"%s","xdgTag":"%s"}' "$1" "$2" "$3" > "$t/win"; }
env_of() { printf '%s\0' "$@" > "$t/proc/7/environ"; }
env_of HOME=/x TERM=y
win 7 none "";           is "a plain window" no
win 7 game "";           is "its content is a game" yes
win 7 none proton-game;  is "its tag is a game" yes
for n in SteamGameId SteamAppId LUTRIS_GAME_UUID HEROIC_APP_NAME INST_MC_DIR; do env_of HOME=/x "$n=12"; win 7 none ""; is "started with $n" yes; done
env_of SteamAppId= HOME=/x;           is "an empty id" no
env_of "A=SteamAppId=1" MySteamAppId=1; is "the name only inside something else" no
win -1 none "";          is "no process id" no
win 8 none "";           is "a process that cannot be read" no
: > "$t/win";            is "no answer from Hyprland" no
rm -rf "$t"; [ $bad = 0 ] && echo "is-game: all good"; exit $bad
