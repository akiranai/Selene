#!/usr/bin/env bash
# Build/update the hyprimate Hyprland plugin (window open/close shader effects).
# Selene's effects (petals, fireflies, leaves, northern light, butterflies, stars,
# golden dust, void) are hyprimate effect packages in ~/.config/hypr/effects/; hyprland.lua
# loads the .so by hand and selects the packages from selene.json (Settings ▸ Windows).
#
# Builds against the SYSTEM Hyprland headers - re-run after every Hyprland upgrade,
# including pkgrel-only rebuilds (a stale .so refuses to load; hyprland.lua then just
# falls back to native animations).
#
# Pinned to a known-good upstream commit (override: HYPRIMATE_REF=<rev>), plus Selene's
# local fixes in hyprimate-patches/ (applied as commits on a selene-local branch):
#  - upstream only compiles ContinuationConsumer.cpp in WASM builds, but the non-WASM
#    continuation host references it too (unresolved symbols at load time);
#  - GL errors left pending by Hyprland/other plugins made effect preparation fail
#    ("external effect open: entering program preparation: GLES error 1282");
#  - custom shader effects opted out of blurred windows, and every Selene window is
#    translucent + blurred, so they never played - lifted like the built-in styles;
#    opening windows keep Hyprland's plain blur rectangle under the effect (stock
#    Hyprland can't pair an animated window with an animated blur matte);
#  - packages that declare blur_mask are replayed on Hyprland's blur-matte callback, so
#    an opening window's frosted blur follows the effect instead of popping in at the end;
#  - built-in styles get per-event choices (window.open.style / window.close.style),
#    so open and close can each use a different built-in;
#  - windows with Hyprland's no_anim rule get no open/close effect (Steam's menus are
#    separate XWayland windows, so every menu hover replayed the effect);
#  - the effect of a closing window never came after a login: the plugin, loaded with the
#    config file, heard of the closing before Hyprland had put the window's glow away, so
#    its measure did not fit the picture and it gave up. It now listens last;
#  - it also gave up whenever somebody else had left an unread GL error behind.
set -euo pipefail

REPO="https://github.com/JustinBacher/hyprimate"
REF="${HYPRIMATE_REF:-481139bf2fb64962008e6f89365ee6cf6e8275b0}"
SRC="$HOME/.local/src/ext/hyprimate"
OUT="$HOME/.local/share/hyprland-plugins"

for t in git cmake ninja pkg-config; do
    command -v "$t" >/dev/null 2>&1 || { echo "missing build tool: $t" >&2; exit 1; }
done
pkg-config --exists hyprland || { echo "Hyprland headers not found (pkg-config hyprland)" >&2; exit 1; }

if [ ! -d "$SRC/.git" ]; then
    mkdir -p "$(dirname "$SRC")"
    git clone "$REPO" "$SRC"
fi
PATCHES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/hyprimate-patches"
git -C "$SRC" fetch --quiet origin
# rebuild the selene-local branch unless it already carries these very patches on top of REF
sum="$(git -C "$SRC" rev-parse "$REF^{commit}") $(cat "$PATCHES"/*.patch | sha1sum | cut -c1-40)"
if [ "$(git -C "$SRC" rev-parse --abbrev-ref HEAD)" != selene-local ] \
   || ! git -C "$SRC" merge-base --is-ancestor "$REF" HEAD \
   || [ "$(cat "$SRC/.git/selene-patches" 2>/dev/null)" != "$sum" ]; then
    git -C "$SRC" -c user.name=selene -c user.email=selene@localhost am --abort >/dev/null 2>&1 || true    # one left half done
    rm -f "$SRC/.git/selene-patches"    # written again only when every patch is on
    git -C "$SRC" checkout --quiet -B selene-local "$REF"
    git -C "$SRC" -c user.name=selene -c user.email=selene@localhost am --quiet "$PATCHES"/*.patch
    echo "$sum" > "$SRC/.git/selene-patches"
fi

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

# --fresh: re-detect Hyprland every time. A cached configure once pinned the headers to
# hyprpm's copy (/var/cache/hyprpm/.../headersRoot), which never follows a system update.
cmake --fresh -S "$SRC" -B "$SRC/build" -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo -DBUILD_TESTING=OFF
# --clean-first: pacman keeps the headers' packaging-time dates, so an incremental build
# misses a dependency bump (e.g. hyprgraphics 0.7 -> 0.8) and the plugin keeps the old
# version stamp; Hyprland then refuses it with "version mismatch".
cmake --build "$SRC/build" --target hyprimate --clean-first

SO="$(find "$SRC/build" -name 'hyprimate.so' -type f -print -quit)"
[ -n "$SO" ] || { echo "build produced no hyprimate.so" >&2; exit 1; }
check_stamp "$SO"
mkdir -p "$OUT"
install -m755 "$SO" "$OUT/hyprimate.so"
echo "installed: $OUT/hyprimate.so"
echo "load now:  hyprctl plugin load $OUT/hyprimate.so && hyprctl reload"
