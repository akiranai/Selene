#!/usr/bin/env bash
# Install/update the hypr-dynamic-cursors plugin (pointer rotate/tilt/stretch pose +
# shake-to-magnify): clone/pull upstream and build against the SYSTEM Hyprland headers.
# hyprland.lua loads ~/.local/share/hyprland-plugins/dynamic-cursors.so by hand (no
# hyprpm). Re-run after every Hyprland upgrade, including pkgrel-only rebuilds - a
# stale .so silently refuses to load. Upstream master must support your Hyprland
# version (it tracks the latest release).
set -euo pipefail

REPO="https://github.com/VirtCode/hypr-dynamic-cursors"
SRC="$HOME/.local/src/hypr-dynamic-cursors"
OUT="$HOME/.local/share/hyprland-plugins"

if [ -d "$SRC/.git" ]; then
    git -C "$SRC" pull --ff-only
else
    mkdir -p "$(dirname "$SRC")"
    git clone --depth 1 "$REPO" "$SRC"
fi

make -C "$SRC" all

mkdir -p "$OUT"
install -m 644 "$SRC/out/dynamic-cursors.so" "$OUT/dynamic-cursors.so"
echo "installed: $OUT/dynamic-cursors.so"
echo "load now:  hyprctl plugin load $OUT/dynamic-cursors.so"
