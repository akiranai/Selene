#!/usr/bin/env bash
# is-game.sh - is the window in front surely a game? "yes" or "no" (Effects.gameForSure: only then the idle lock waits).
# Yes: Hyprland knows its content or its tag as a game (Proton sets "proton-game"), or a game starter stands in the
# environment of its process. Only whether the NAME is there is looked at; no value is printed or kept.
# Anything unclear is "no", and the PC locks as usual.
IFS='|' read -r pid type tag < <(hyprctl activewindow -j 2>/dev/null | jq -r '"\(.pid // 0)|\(.contentType // "")|\(.xdgTag // "")"' 2>/dev/null)
case "$type|$tag" in game\|*|*\|*game*) echo yes; exit 0 ;; esac
case "$pid" in ''|0*|*[!0-9]*) echo no; exit 0 ;; esac
if grep -qzE '^(SteamGameId|SteamAppId|LUTRIS_GAME_UUID|HEROIC_APP_NAME|INST_MC_DIR)=.' "${SELENE_PROC:-/proc}/$pid/environ" 2>/dev/null; then echo yes; else echo no; fi
