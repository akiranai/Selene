#!/bin/bash
# Guard the Selene config against corruption-on-startup. If ~/.config/selene/selene.json is missing
# or not valid JSON, restore it from the last-known-good backup (selene.json.bak, written by
# Config.qml on every successful load). Run at Hyprland start BEFORE qs launches - otherwise
# Quickshell's `onLoadFailed: writeAdapter()` would overwrite a corrupt file with JsonAdapter
# DEFAULTS, silently wiping every setting.
J="$HOME/.config/selene/selene.json"
B="$J.bak"

# already valid → nothing to do
if [ -s "$J" ] && jq -e 'type == "object"' "$J" >/dev/null 2>&1; then
    exit 0
fi

# corrupt or missing → restore from a valid backup if we have one
if [ -s "$B" ] && jq -e 'type == "object"' "$B" >/dev/null 2>&1; then
    cp -f "$B" "$J"
    echo "[selene-config-guard] selene.json was invalid/missing - restored from backup"
else
    echo "[selene-config-guard] selene.json invalid and no usable backup - Selene will recreate defaults"
fi
