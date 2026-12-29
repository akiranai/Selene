#!/usr/bin/env bash
# check-plugins.sh - rebuilding the Hyprland plugins after an update: build-dynamic-cursors.sh and
# selene-upgrade-fixer.sh with an invented plugin source and invented packages in a throw-away home.
# No network; nothing of the real desktop is touched.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
version=/usr/include/hyprland/src/version.h
[ -f "$version" ] || { echo "plugins: no Hyprland headers on this PC, nothing to check"; exit 0; }
t="$(mktemp -d)"; mkdir -p "$t/bin" "$t/scripts"; export T="$t"
bad=0; is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got '$2', want '$3')"; bad=1; fi; }

# ── the cursor plugin: which version of its source gets built ───────────────
up="$t/upstream"; git init -q -b main "$up"
ug() { git -C "$up" -c user.name=x -c user.email=x@localhost "$@"; }
here_hash="$(sed -n 's/^#define GIT_COMMIT_HASH *"\(.*\)"/\1/p' "$version")"
# release NAME fits|broken|other [PIN] : a new version of the source. PIN = the version that hyprpm.toml names for the Hyprland of this PC
release() {
    echo "$1" > "$up/name"
    { printf 'clean:\n\trm -rf out\nall:\n'
      case $2 in
          fits)   printf '\tmkdir -p out; { sed -n "s/.*\\"\\(.*\\)\\".*/\\1/p" %s; cat name; } > out/dynamic-cursors.so\n' "$version" ;;
          other)  printf '\tmkdir -p out; { echo made for another Hyprland; cat name; } > out/dynamic-cursors.so\n' ;;
          broken) printf '\t@echo "fatal error: hyprland/src/output/Damage.hpp: No such file or directory" >&2; exit 1\n' ;;
      esac; } > "$up/Makefile"
    { printf '[repository]\nname = "dynamic-cursors"\ncommit_pins = [\n    # hyprland, dynamic-cursors\n    ["%040d", "%040d"], # v0.1.0\n' 1 2
      [ -z "${3:-}" ] || printf '    ["%s", "%s"], # this one\n' "$here_hash" "$(ug rev-parse "$3")"
      printf ']\n'; } > "$up/hyprpm.toml"
    ug add -A; ug commit -q -m "$1"; ug tag "$1"
}
new_home() { home="$t/home.$1"; mkdir -p "$home"; src="$home/.local/src/hypr-dynamic-cursors"; so="$home/.local/share/hyprland-plugins/dynamic-cursors.so"; }
build() {
    HOME="$home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.file://$up.insteadOf" \
        GIT_CONFIG_VALUE_0=https://github.com/VirtCode/hypr-dynamic-cursors bash "$here/build-dynamic-cursors.sh" > "$t/build.log" 2>&1
}
built() { tail -1 "$so" 2>/dev/null; }

echo "the cursor plugin"
release one fits
new_home old; build;                        is "the newest one, when no other is named"       "$? $(built)" "0 one"
release two fits; release three broken two
build;                                      is "the one named for this Hyprland, not the newest" "$? $(built)" "0 two"
build;                                      is "the same a second time"                       "$? $(built)" "0 two"
new_home fresh; build;                      is "on a new PC too"                              "$? $(built)" "0 two"
new_home left; git clone -q --depth 1 "file://$up" "$src"; git -C "$src" checkout -q --detach
build;                                      is "a source that was left at the newest version" "$? $(built)" "0 two"
new_home full; git clone -q "file://$up" "$src"
build;                                      is "a source with its whole history"              "$? $(built)" "0 two"
is "it keeps its history"                   "$(git -C "$src" rev-parse --is-shallow-repository)" false
release four fits; release five broken four
build;                                      is "a newer one is named later"                   "$? $(built)" "0 four"
release six other; build;                   is "one made for another Hyprland is not taken"   "$? $(built)" "1 four"

# ── the helper that runs after every update ─────────────────────────────────
cp "$here/selene-upgrade-fixer.sh" "$t/scripts/"
for n in hyprimate dynamic-cursors; do
    printf '#!/usr/bin/env bash\necho x >> "$T/built-%s"; exit "$(cat "$T/rc-%s" 2>/dev/null || echo 0)"\n' $n $n > "$t/scripts/build-$n.sh"
done
cat > "$t/bin/pacman" <<'F'
#!/usr/bin/env bash
case "$2" in hyprland) echo "hyprland $(cat "$T/hyprland")" ;; qt6-base) echo "qt6-base 6.12.1-1" ;; quickshell) echo "quickshell 9:0.3.2-1" ;; esac
F
printf '#!/bin/sh\nexit 0\n' > "$t/bin/sleep"; printf '#!/bin/sh\nexit 1\n' > "$t/bin/busctl"
printf '#!/bin/sh\n# made for Qt\n6.12.1\n' > "$t/bin/quickshell"; printf '#!/bin/sh\necho "$@" >> "$T/shown"\n' > "$t/bin/notify-send"
chmod +x "$t"/bin/* "$t"/scripts/*
new_home helper; mkdir -p "$(dirname "$so")"; echo old > "$so"; echo old > "${so%/*}/hyprimate.so"
state="$home/state/selene/upgrade-fixer"
update() { : > "$t/built-hyprimate"; : > "$t/built-dynamic-cursors"; HOME="$home" XDG_STATE_HOME="$home/state" PATH="$t/bin:$PATH" bash "$t/scripts/selene-upgrade-fixer.sh" "$@" > "$t/run.log" 2>&1; }
times() { echo "$(grep -c x "$t/built-hyprimate") $(grep -c x "$t/built-dynamic-cursors")"; }

echo "the helper after an update"
echo 0.57.2-6 > "$t/hyprland"
update; is "both are built"                                  "$? $(times)" "0 1 1"
update; is "not again without an update"                     "$? $(times)" "0 0 0"
echo 0.57.2-6.1 > "$t/hyprland"; echo 2 > "$t/rc-dynamic-cursors"
update; is "one of them fails"                               "$? $(times)" "1 1 1"
is "it says which one"                                       "$(grep -o 'FAILED: [a-z-]*' "$t/run.log")" "FAILED: dynamic-cursors"
update; is "the next time only that one is tried again"      "$? $(times)" "1 0 1"
is "the other one is not called rebuilt"                     "$(grep -c 'Rebuilt: ' "$t/run.log")" 0
echo 0 > "$t/rc-dynamic-cursors"
update; is "now it goes well"                                "$? $(times)" "0 0 1"
update; is "and then there is nothing left to do"            "$? $(times)" "0 0 0"
update status; is "the overview says so"                     "$(grep -c 'plugins are fine' "$t/run.log")" 1
SELENE_FIXER_FORCE=plugins update; is "both when asked for"  "$? $(times)" "0 1 1"
echo 0.57.3-1 > "$t/hyprland"
update; is "both after the next update"                      "$? $(times)" "0 1 1"

rm -rf "$t"; [ $bad = 0 ] && echo "plugins: all good"; exit $bad
