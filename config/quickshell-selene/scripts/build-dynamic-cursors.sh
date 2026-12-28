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

# Always from clean: pacman installs Hyprland's headers with their packaging-time dates,
# so make sees nothing newer than the old objects and would relink a plugin still
# Refuse to install a plugin built for another Hyprland. Hyprland compares the commit hash
# and each hypr* library version compiled into the plugin; those are string literals in
# the .so, so every one from the installed headers must be present.
check_stamp() {  # check_stamp <plugin.so>
    local h=/usr/include/hyprland/src/version.h have want
    have="$(strings "$1")"
    for want in $(sed -n 's/^#define \(GIT_COMMIT_HASH\|AQUAMARINE_VERSION\|HYPRUTILS_VERSION\|HYPRGRAPHICS_VERSION\|HYPRCURSOR_VERSION\|HYPRLANG_VERSION\) *"\(.*\)"/\2/p' "$h"); do
        if ! grep -qxF "$want" <<<"$have"; then
            echo "built plugin does not match the installed Hyprland (missing $want) - not installing" >&2
            exit 1
        fi
    done
}

# stamped with the previous version (Hyprland then refuses it: "version mismatch").
make -C "$SRC" clean
make -C "$SRC" all

check_stamp "$SRC/out/dynamic-cursors.so"
mkdir -p "$OUT"
install -m 644 "$SRC/out/dynamic-cursors.so" "$OUT/dynamic-cursors.so"
echo "installed: $OUT/dynamic-cursors.so"
echo "load now:  hyprctl plugin load $OUT/dynamic-cursors.so"
