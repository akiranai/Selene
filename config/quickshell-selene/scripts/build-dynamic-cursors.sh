#!/usr/bin/env bash
# Install/update the hypr-dynamic-cursors plugin (pointer rotate/tilt/stretch pose +
# shake-to-magnify): fetch upstream and build against the SYSTEM Hyprland headers.
# hyprland.lua loads ~/.local/share/hyprland-plugins/dynamic-cursors.so by hand (no
# hyprpm). Re-run after every Hyprland upgrade, including pkgrel-only rebuilds - a
# stale .so silently refuses to load.
set -euo pipefail

REPO="https://github.com/VirtCode/hypr-dynamic-cursors"
SRC="$HOME/.local/src/hypr-dynamic-cursors"
OUT="$HOME/.local/share/hyprland-plugins"
HYPR=/usr/include/hyprland/src/version.h

if [ ! -d "$SRC/.git" ]; then
    mkdir -p "$(dirname "$SRC")"
    git clone --quiet --depth 1 "$REPO" "$SRC"
fi
# The newest source is written for the newest Hyprland and often does not compile against
# the installed one. Upstream names the commit that fits each release in hyprpm.toml, as
# pairs of ["Hyprland commit", "plugin commit"]. Not in the list: the newest, as hyprpm does.
git -C "$SRC" fetch --quiet origin HEAD
want="$(git -C "$SRC" rev-parse FETCH_HEAD)"
hash="$(sed -n 's/^#define GIT_COMMIT_HASH *"\([0-9a-f]*\)".*/\1/p' "$HYPR")"
pin="$(git -C "$SRC" show "$want:hyprpm.toml" | sed -n "s/^ *\[ *\"${hash:-none}\" *, *\"\([0-9a-f]*\)\".*/\1/p" | tail -1)"
why="the newest"
if [ -n "$pin" ]; then
    want="$pin"; why="the one named for this Hyprland"   # a short clone may not hold it yet
    git -C "$SRC" cat-file -e "$want^{commit}" 2>/dev/null || git -C "$SRC" fetch --quiet --depth 1 origin "$want"
fi
git -C "$SRC" -c advice.detachedHead=false checkout --quiet "$want"
echo "source: $(git -C "$SRC" log -1 --format='%h of %cs') ($why)"

# Refuse to install a plugin built for another Hyprland. Hyprland compares the commit hash
# and each hypr* library version compiled into the plugin; those are string literals in
# the .so, so every one from the installed headers must be present.
check_stamp() {  # check_stamp <plugin.so>
    local have want
    have="$(strings "$1")"
    for want in $(sed -n 's/^#define \(GIT_COMMIT_HASH\|AQUAMARINE_VERSION\|HYPRUTILS_VERSION\|HYPRGRAPHICS_VERSION\|HYPRCURSOR_VERSION\|HYPRLANG_VERSION\) *"\(.*\)"/\2/p' "$HYPR"); do
        if ! grep -qxF "$want" <<<"$have"; then
            echo "built plugin does not match the installed Hyprland (missing $want) - not installing" >&2
            exit 1
        fi
    done
}

# Always from clean: pacman installs Hyprland's headers with their packaging-time dates,
# so make sees nothing newer than the old objects and would relink a plugin still
# stamped with the previous version (Hyprland then refuses it: "version mismatch").
make -C "$SRC" clean
make -C "$SRC" all

check_stamp "$SRC/out/dynamic-cursors.so"
mkdir -p "$OUT"
install -m 644 "$SRC/out/dynamic-cursors.so" "$OUT/dynamic-cursors.so"
echo "installed: $OUT/dynamic-cursors.so"
echo "load now:  hyprctl plugin load $OUT/dynamic-cursors.so"
