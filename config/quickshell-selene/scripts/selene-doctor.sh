#!/usr/bin/env bash
# selene-doctor.sh - headless health check for a Selene install.
#
# Verifies the wiring, config, assets and shaders without launching the shell -
# runs anywhere (over SSH, in a VM, no compositor needed). Use it after
# ./install.sh, or to sanity-check a fresh machine / a config edit.
#
#   ~/.config/quickshell/selene/scripts/selene-doctor.sh
#
# Exit 0 = healthy (warnings allowed); exit 1 = one or more hard failures.
set -uo pipefail

SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHELL_DIR="$(cd "$SELF/.." && pwd)"          # …/quickshell-selene (resolves through the symlink)
SELENE_CFG="${SELENE_CFG:-$HOME/.config/selene}"
HYPR="$HOME/.config/hypr"

if [ -t 1 ]; then B=$'\e[1m'; GRN=$'\e[32m'; YEL=$'\e[33m'; RED=$'\e[31m'; CYA=$'\e[36m'; RST=$'\e[0m'
else B=""; GRN=""; YEL=""; RED=""; CYA=""; RST=""; fi
P=0; W=0; F=0
section() { printf '\n%s══ %s ══%s\n' "$B$CYA" "$*" "$RST"; }
pass() { P=$((P+1)); printf '  %s●%s %s\n' "$GRN" "$RST" "$*"; }
warn() { W=$((W+1)); printf '  %s○%s %s\n' "$YEL" "$RST" "$*"; }
fail() { F=$((F+1)); printf '  %s✗%s %s\n' "$RED" "$RST" "$*"; }
info() { printf '    %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

JQ=""; have jq && JQ=1
PY=""; have python3 && PY=1
json_ok() {  # json_ok <file> → 0 if valid JSON
    [ -n "$JQ" ] && { jq empty "$1" >/dev/null 2>&1; return; }
    [ -n "$PY" ] && { python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$1" >/dev/null 2>&1; return; }
    return 2   # no validator available
}

printf '%sSelene doctor%s - shell: %s\n' "$B" "$RST" "$SHELL_DIR"

# ── 1. config wiring ────────────────────────────────────────────────────────
section "Config wiring"
if [ -L "$HOME/.config/quickshell/selene" ] && [ -f "$HOME/.config/quickshell/selene/shell.qml" ]; then
    pass "~/.config/quickshell/selene → $(readlink "$HOME/.config/quickshell/selene")"
elif [ -f "$HOME/.config/quickshell/selene/shell.qml" ]; then
    warn "~/.config/quickshell/selene exists but is not a symlink (copy?)"
else
    fail "~/.config/quickshell/selene missing or has no shell.qml - run install.sh"
fi
if [ -d "$SELENE_CFG" ]; then pass "~/.config/selene present"; else fail "~/.config/selene missing - run install.sh"; fi
if [ -f "$HYPR/hyprland.lua" ]; then pass "~/.config/hypr/hyprland.lua present"
else warn "~/.config/hypr/hyprland.lua missing - the shell won't autostart (wire hypr/ per INSTALL.md)"; fi

# ── 2. JSON validity ────────────────────────────────────────────────────────
section "JSON validity"
if [ -z "$JQ$PY" ]; then warn "no jq or python3 - skipping JSON validation"
else
    FR="$SHELL_DIR/strings/fr.json"; EN="$SELENE_CFG/lexicon.en.json"; SJ="$SELENE_CFG/selene.json"
    for f in "$FR" "$EN"; do
        if [ ! -f "$f" ]; then fail "missing lexicon: $f"
        elif json_ok "$f"; then pass "valid JSON: ${f/#$HOME/\~}"
        else fail "INVALID JSON: ${f/#$HOME/\~}"; fi
    done
    if [ -f "$SJ" ]; then
        json_ok "$SJ" && pass "valid JSON: ~/.config/selene/selene.json" || fail "INVALID JSON: selene.json (guard restores from .bak on next start)"
    else info "selene.json not created yet - the shell writes it with defaults on first run"; fi
fi

# ── 3. lexicon parity (fr base vs en override) ──────────────────────────────
section "Lexicon parity (fr ↔ en)"
if [ -n "$JQ" ] && [ -f "$SHELL_DIR/strings/fr.json" ] && [ -f "$SELENE_CFG/lexicon.en.json" ]; then
    fr_only=$(jq -r --slurpfile e "$SELENE_CFG/lexicon.en.json" 'keys - ($e[0]|keys) | .[]' "$SHELL_DIR/strings/fr.json" 2>/dev/null)
    en_only=$(jq -r --slurpfile f "$SHELL_DIR/strings/fr.json" 'keys - ($f[0]|keys) | .[]' "$SELENE_CFG/lexicon.en.json" 2>/dev/null)
    if [ -z "$fr_only" ] && [ -z "$en_only" ]; then pass "fr.json and lexicon.en.json have identical key sets"
    else
        fail "lexicon key mismatch"
        [ -n "$fr_only" ] && info "fr-only: $(echo "$fr_only" | tr '\n' ' ')"
        [ -n "$en_only" ] && info "en-only: $(echo "$en_only" | tr '\n' ' ')"
    fi
else warn "need jq + both lexicons to check parity - skipped"; fi

# ── 4. shaders: every .frag has a baked .qsb, and none is stale ─────────────
section "Shaders (.frag → .qsb)"
shopt -s nullglob
baked="$(mktemp)"; trap 'rm -f "$baked"' EXIT
for frag in "$SHELL_DIR"/shaders/*.frag; do
    qsb="$frag.qsb"
    if [ ! -f "$qsb" ]; then fail "missing bake: $(basename "$qsb") - run qsb (see docs/MODULES/shaders.md)"
    elif [ -x /usr/lib/qt6/bin/qsb ]; then      # bake it again and compare: dates mean nothing after a git checkout
        /usr/lib/qt6/bin/qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O "$frag" -o "$baked" >/dev/null 2>&1
        if cmp -s "$baked" "$qsb"; then pass "$(basename "$frag") ✓ baked"; else warn "$(basename "$qsb") is not what $(basename "$frag") gives here (edited, or another Qt version) - rebake it"; fi
    elif [ "$frag" -nt "$qsb" ]; then warn "$(basename "$frag") newer than its .qsb - rebake before it ships"
    else pass "$(basename "$frag") ✓ baked"; fi
done
shopt -u nullglob

# ── scripts that Hyprland or the shell start by path must be executable ─────
section "Scripts can run"
bad=""
for f in "$SHELL_DIR"/scripts/*.sh "$SHELL_DIR"/scripts/*.py "$SHELL_DIR"/../hypr/scripts/*.sh "$HOME"/.config/hypr/scripts/*.sh; do
    [ -f "$f" ] && [ ! -x "$f" ] && [ "$(head -c2 "$f")" = '#!' ] && bad="$bad $(basename "$f")"
done
if [ -n "$bad" ]; then fail "not executable:$bad - chmod +x them"; else pass "all executable"; fi

# ── the pointer hyprland.lua asks for is built on each machine ──────────────
section "Pointer"
ptr="$HOME/.local/share/icons/Selene-cursors"
if [ ! -d "$ptr" ]; then warn "Selene's pointer is not built - run scripts/build-cursor-theme.sh"
elif ! grep -qF " $(sha1sum < "$SHELL_DIR/scripts/pointer-theme.py" | cut -c1-12) " "$ptr/drawn-with" 2>/dev/null; then warn "the pointer in use is of an older Selene - run scripts/build-cursor-theme.sh"
elif [ ! -e "$ptr/cursors/default" ]; then warn "programs that bring their own pointer do not have Selene's - install xorg-xcursorgen and librsvg, then run scripts/build-cursor-theme.sh"
else pass "Selene-cursors is built"; fi

# ── 5. committed assets present & non-empty ─────────────────────────────────
section "Assets"
crit=( "assets/painted/moon-relief.png" "overlays/StarCatalog.js" )
for d in assets/ui assets/decor/selene assets/switcher assets/sounds; do
    n=$(find "$SHELL_DIR/$d" -type f 2>/dev/null | wc -l)
    if [ "$n" -gt 0 ]; then pass "$d ($n files)"; else fail "$d empty or missing"; fi
done
for c in "${crit[@]}"; do
    [ -s "$SHELL_DIR/$c" ] && pass "$c" || fail "missing/empty: $c"
done
empties=$(find "$SHELL_DIR/assets" -type f -empty 2>/dev/null | wc -l)
[ "$empties" -eq 0 ] && pass "no zero-byte asset files" || warn "$empties zero-byte file(s) under assets/"

# ── 6. qmldir entries resolve ───────────────────────────────────────────────
section "qmldir integrity"
qd_fail=0
while IFS= read -r qd; do
    dir="$(dirname "$qd")"
    # lines: "[singleton] Name Version relpath"
    while read -r a b c d _; do
        rel=""; [ "$a" = "singleton" ] && rel="$d" || { [ -n "${c:-}" ] && rel="$c"; }
        [ -z "$rel" ] && continue
        case "$rel" in *.qml) [ -f "$dir/$rel" ] || { fail "qmldir: $(basename "$qd") → missing $rel"; qd_fail=1; };; esac
    done < <(grep -vE '^\s*(#|module|$)' "$qd")
done < <(find "$SHELL_DIR" -name qmldir)
[ "$qd_fail" -eq 0 ] && pass "all qmldir type files resolve"

# ── 7. no foreign /home/<user> paths in the hypr config ─────────────────────
section "Hardcoded paths"
if [ -d "$HYPR" ]; then
    stray=$(grep -rhoE '/home/[a-z_][a-z0-9_-]*' "$HYPR" \
              --exclude='*.bak' --exclude='*-bak' --exclude='*.back' 2>/dev/null \
            | sort -u | grep -vx "$HOME" || true)
    if [ -z "$stray" ]; then pass "no foreign /home/<user> paths in ~/.config/hypr"
    else fail "hypr config references a different user's home: $(echo "$stray" | tr '\n' ' ')"; info "re-run install.sh (rewrites /home/… → \$HOME) or edit by hand"; fi
else info "~/.config/hypr absent - skipped"; fi

# ── 8. IPC surface (source-level) ───────────────────────────────────────────
section "IPC handlers"
# quoted `target: "…"` is IpcHandler-specific here (Binding/animations use bare ids), incl. multi-line
targets=$(grep -rhoE 'target: *"[a-z]+"' "$SHELL_DIR" 2>/dev/null | grep -oE '"[a-z]+"' | tr -d '"' | sort -u)
tn=$(echo "$targets" | grep -c . || echo 0)
if [ "$tn" -gt 0 ]; then pass "$tn IPC targets defined"; info "$(echo "$targets" | tr '\n' ' ')"
else warn "no IpcHandler targets found (grep pattern drift?)"; fi

# ── 9. external tools (mirrors the shell's startup scan) ────────────────────
section "External tools (Settings ▸ Profiles and about ▸ Programs Selene uses)"
found=""; missing=""
while IFS='|' read -r _ cmd pkg _ label; do
    [ -n "$cmd" ] || continue
    case "$cmd" in
        font:*) if fc-list "${cmd#font:}" 2>/dev/null | grep -q .; then found="$found, ${cmd#font:}"
                else fail "font missing: ${cmd#font:} ($label) - install $pkg"; fi ;;
        *) if have "$cmd"; then found="$found, $cmd"; else missing="$missing, $cmd ($pkg)"; fi ;;
    esac
done < <(grep -v '^#' "$SHELL_DIR/deps.list")
printf '  %s●%s found:  %s\n' "$GRN" "$RST" "${found#, }"
[ -n "$missing" ] && printf '  %s○%s absent: %s\n' "$YEL" "$RST" "${missing#, }"
info "absent tools switch off their feature - not a failure."
for f in DMSerifDisplay-Regular DMSans SpaceGrotesk; do [ -s "$SHELL_DIR/assets/fonts/$f.ttf" ] || fail "bundled font missing: assets/fonts/$f.ttf"; done
have python3 && { python3 -c 'import PIL' 2>/dev/null && info "python-pillow present (themed-asset regen OK)" || warn "python-pillow missing - palette regen of themed assets will fail (bundled assets still work)"; }
have python3 && { python3 -c 'import numpy' 2>/dev/null && info "python-numpy present (sky moon finder OK)" || warn "python-numpy missing - the aurora crown can't find the moon in a sky picture"; }

# ── verdict ─────────────────────────────────────────────────────────────────
section "Summary"
printf '  %s%d passed%s · %s%d warnings%s · %s%d failures%s\n' "$GRN" "$P" "$RST" "$YEL" "$W" "$RST" "$RED" "$F" "$RST"
if [ "$F" -eq 0 ]; then printf '%s✓ Selene looks healthy.%s\n' "$B$GRN" "$RST"; exit 0
else printf '%s✗ %d issue(s) need attention.%s\n' "$B$RED" "$F" "$RST"; exit 1; fi
