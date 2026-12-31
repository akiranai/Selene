#!/usr/bin/env bash
# selene/install.sh - fresh-machine installer for the Selene desktop shell.
#
# Wires the repo into ~/.config, rewrites the author's machine-specifics to yours,
# and reports (optionally installs) dependencies. Safe & idempotent: existing
# configs are backed up (never clobbered), and missing tools just self-disable
# their feature (the shell detects tools at startup). Targets Arch/CachyOS for
# package installs; on other distros it reports and you install deps yourself.
#
#   cd selene && ./install.sh
#
# See docs/INSTALL.md for the manual steps this automates.
set -euo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$SELF_DIR/config"
TS="$(date +%Y%m%d-%H%M%S)"
HD="$HOME/.config/hypr"

# ── output helpers ──────────────────────────────────────────────────────────
if [ -t 1 ]; then
    B=$'\e[1m'; GRN=$'\e[32m'; YEL=$'\e[33m'; RED=$'\e[31m'; CYA=$'\e[36m'; RST=$'\e[0m'
else B=""; GRN=""; YEL=""; RED=""; CYA=""; RST=""; fi
section() { printf '\n%s══ %s ══%s\n' "$B$CYA" "$*" "$RST"; }
ok()      { printf '  %s●%s %s\n' "$GRN" "$RST" "$*"; }
miss()    { printf '  %s○%s %s\n' "$YEL" "$RST" "$*"; }
info()    { printf '    %s\n' "$*"; }
warn()    { printf '  %s!%s %s\n' "$YEL" "$RST" "$*"; }
die()     { printf '%sx %s%s\n' "$RED" "$*" "$RST" >&2; exit 1; }
ask()     { local a=""; { printf '  %s [y/N] ' "$*" >/dev/tty; read -r a </dev/tty; } 2>/dev/null || a=""; [[ "$a" =~ ^[Yy]$ ]]; }
prompt()  { local v=""; { printf '  %s ' "$1" >/dev/tty; read -r v </dev/tty; } 2>/dev/null || v=""; printf '%s' "$v"; }
# Ctrl+C means stop, also when the program in front (pacman) ends by itself and reports a failure
trap 'printf "\nbroken off - run ./install.sh again to finish.\n"; exit 130' INT

# ── preflight ───────────────────────────────────────────────────────────────
[ "$(id -u)" -eq 0 ] && die "Run as your normal user, not root (the script uses sudo/AUR only when you approve)."
[ -d "$REPO/quickshell-selene" ] || die "config/ not found next to install.sh - run this from the cloned repo."

PACMAN=""; AUR=""
command -v pacman >/dev/null 2>&1 && PACMAN=1
for h in paru yay; do command -v "$h" >/dev/null 2>&1 && { AUR="$h"; break; }; done

printf '%sSelene installer%s - repo: %s\n' "$B" "$RST" "$SELF_DIR"

# ── 1. dependencies ─────────────────────────────────────────────────────────
# the list lives in config/quickshell-selene/deps.list
CORE=(); while IFS= read -r l; do CORE+=("${l#*|}"); done < <(grep "^core|" "$REPO/quickshell-selene/deps.list")
RECO=(); while IFS= read -r l; do RECO+=("${l#*|}"); done < <(grep "^reco|" "$REPO/quickshell-selene/deps.list")
OPT=(); while IFS= read -r l; do OPT+=("${l#*|}"); done < <(grep "^opt|" "$REPO/quickshell-selene/deps.list")

present() {  # present <cmd> <pkg> → 0 if command exists OR package installed
    local cmd="$1" pkg="$2"
    case "$cmd" in font:*) fc-list "${cmd#font:}" 2>/dev/null | grep -q . && return 0 ;; esac
    [ -n "$cmd" ] && command -v "$cmd" >/dev/null 2>&1 && return 0
    [ -n "$pkg" ] && [ -n "$PACMAN" ] && pacman -Qq "$pkg" >/dev/null 2>&1 && return 0
    return 1
}

declare -a MISS_REPO=() MISS_AUR=()
report_group() {  # report_group <title> <collect?> <entries...>
    local title="$1" collect="$2"; shift 2
    section "$title"
    local e cmd pkg repo label
    for e in "$@"; do
        IFS='|' read -r cmd pkg repo label <<<"$e"
        if present "$cmd" "$pkg"; then ok "$label  ${CYA}($pkg)${RST}"
        else
            miss "$label  ${CYA}($pkg)${RST}"
            if [ "$collect" = "1" ]; then
                if [ "$repo" = "aur" ]; then MISS_AUR+=("$pkg"); else MISS_REPO+=("$pkg"); fi
            fi
        fi
    done
}
report_group "Core dependencies (required)"        1 "${CORE[@]}"
report_group "Recommended (feature-complete)"      1 "${RECO[@]}"
report_group "Optional"                            0 "${OPT[@]}"

if [ ${#MISS_REPO[@]} -gt 0 ] || [ ${#MISS_AUR[@]} -gt 0 ]; then
    section "Install missing dependencies?"
    [ ${#MISS_REPO[@]} -gt 0 ] && info "repo: ${MISS_REPO[*]}"
    [ ${#MISS_AUR[@]}  -gt 0 ] && info "AUR:  ${MISS_AUR[*]}"
    if [ -z "$PACMAN" ]; then
        warn "Not an Arch-family system - install the above with your package manager, then re-run."
    else
        if [ ${#MISS_REPO[@]} -gt 0 ] && ask "Install repo packages via pacman?"; then
            sudo pacman -S --needed "${MISS_REPO[@]}" || warn "pacman did not finish - going on; run ./install.sh again for the packages."
        fi
        if [ ${#MISS_AUR[@]} -gt 0 ]; then
            if [ -n "$AUR" ]; then
                if ask "Install AUR packages via $AUR?"; then
                    "$AUR" -S --needed "${MISS_AUR[@]}" || warn "$AUR did not finish - going on; run ./install.sh again for the packages."
                fi
            else
                warn "No AUR helper (paru/yay) found - install manually: ${MISS_AUR[*]}"
            fi
        fi
    fi
else
    ok "All core & recommended dependencies present."
fi

# ── 2. symlink the shell trees (backup-safe) ────────────────────────────────
section "Wiring config"
link() {  # link <repo-subdir> <target>
    local src="$REPO/$1" tgt="$2"
    if [ -L "$tgt" ] && [ "$(readlink -f "$tgt")" = "$(readlink -f "$src")" ]; then
        ok "$tgt already linked"; return
    fi
    mkdir -p "$(dirname "$tgt")"
    if [ -e "$tgt" ] || [ -L "$tgt" ]; then mv "$tgt" "$tgt.bak-$TS"; warn "backed up $tgt → $tgt.bak-$TS"; fi
    ln -s "$src" "$tgt"; ok "linked $tgt → $src"
}
link quickshell-selene "$HOME/.config/quickshell/selene"
link selene            "$HOME/.config/selene"

# asked before the files change: a running Hyprland reads new ones at once and would answer with the author's
keyboard_now() {  # "layout|variant" in use: of the running Hyprland, else of the system, else us
    local l v
    l="$(hyprctl getoption input:kb_layout -j 2>/dev/null | jq -r '.str // empty' 2>/dev/null)"
    v="$(hyprctl getoption input:kb_variant -j 2>/dev/null | jq -r '.str // empty' 2>/dev/null)"
    if [ -z "$l" ]; then
        l="$(localectl status 2>/dev/null | sed -n 's/^ *X11 Layout: *//p' | head -1)"
        v="$(localectl status 2>/dev/null | sed -n 's/^ *X11 Variant: *//p' | head -1)"
    fi
    [[ "$l" =~ ^[a-z][a-z0-9_,]*$ ]] || { l=us; v=""; }
    [[ "$v" =~ ^[a-zA-Z0-9_,-]*$ ]] || v=""
    printf '%s|%s' "$l" "$v"
}
KB="$(keyboard_now)"

# ── 3. hypr: copy (not symlink) + rewrite machine-specifics + back up; on an update, merge ──
if [ -f "$HD/hyprland.lua" ] && grep -q 'Selene' "$HD/hyprland.lua" 2>/dev/null; then
    # an update: the new files come in, your changes stay (3: there is no git history to tell them apart)
    section "Hyprland files"
    KEEP_HYPR=1; rc=0
    python3 "$REPO/hypr/scripts/adopt-update.py" "$SELF_DIR" "$HD" "$TS" || rc=$?
    if [ "$rc" != 0 ]; then
        warn "Without the git history your changes cannot be told from Selene's. Replacing $HD"
        info "loses them there (keyboard layout, shortcuts, monitors); they are kept as a backup."
        info "Keeping it means the new start line, shortcuts and scripts are missing. A full git clone updates by itself."
        if ask "Replace them?"; then KEEP_HYPR=""; else ok "kept $HD as it is - without what is new in it"; fi
    fi
fi
if [ -z "${KEEP_HYPR:-}" ]; then
if [ -e "$HD" ] || [ -L "$HD" ]; then mv "$HD" "$HD.bak-$TS"; warn "backed up $HD → $HD.bak-$TS"; fi
mkdir -p "$HD"
cp -aT "$REPO/hypr" "$HD"
find "$HD" \( -name '*.bak' -o -name '*-bak' -o -name '__pycache__' \) -exec rm -rf {} + 2>/dev/null || true
ok "copied hypr config → $HD"
# rewrite any hardcoded /home/<user> path to yours, wherever it appears in the copy
# (tracked files are templatized to ~ these days; this catches stragglers left by
# whichever machine the config came from)
if grep -rlZE '/home/[a-z_][a-z0-9_-]*/' "$HD" >/dev/null 2>&1; then
    grep -rlZE '/home/[a-z_][a-z0-9_-]*/' "$HD" | xargs -0 sed -i -E "s#/home/[a-z_][a-z0-9_-]*/#$HOME/#g"
    ok "rewrote /home/<user> paths → $HOME in the hypr copy"
fi

fi      # KEEP_HYPR

# ── 3b. keyboard ────────────────────────────────────────────────────────────
# before the monitor questions: a run broken off there must not leave the author's keyboard behind
apply_keyboard() {  # apply_keyboard <hyprland.lua> <layout> <variant>
    sed -i -E -e "s/^( *kb_layout *= *)\"[^\"]*\",.*/\1\"$2\",  -- several with commas: Super+Alt+Space cycles them/" \
              -e "s/^( *kb_variant *= *)\"[^\"]*\",.*/\1\"$3\",/" "$1"
    ok "keyboard set - $2${3:+ ($3)}"
}
if [ -z "${KEEP_HYPR:-}" ] && [ -f "$HD/hyprland.lua" ]; then
    section "Keyboard"
    apply_keyboard "$HD/hyprland.lua" "${KB%%|*}" "${KB#*|}"
    info "change it in $HD/hyprland.lua (kb_layout)"
fi

# ── 4. monitors (interactive, safe) ─────────────────────────────────────────
section "Monitors"
apply_monitors() {  # $1 primary (→DP-2)  $2 secondary (→DP-1)
    local p="$1" s="$2" f
    for f in "$HD/hyprland.lua" "$HD/scripts/workspace-switch.sh"; do
        [ -f "$f" ] || continue
        sed -i -e 's/DP-2/__SEL_PRI__/g' -e 's/DP-1/__SEL_SEC__/g' \
               -e "s/__SEL_PRI__/$p/g" -e "s/__SEL_SEC__/$s/g" "$f"
    done
    # the shipped modes/positions describe the author's two screens: write the layout you have now
    hyprctl monitors -j | python3 "$SELF_DIR/config/hypr/scripts/adopt-monitors.py" "$HD/hyprland.lua" --fresh
    ok "monitors set - primary=$p (workspaces 1-10), secondary=$s (11-20)"
}
pick() {  # pick <answer> <taken>: a number of the list that is still free; anything else: the first free one
    local i n=""
    [[ $1 =~ ^[0-9]{1,2}$ ]] && n=$((10#$1))
    if [ -n "$n" ] && [ "$n" != "$2" ] && [ -n "${MONS[$n]:-}" ]; then echo "$n"; return; fi
    for i in "${!MONS[@]}"; do [ "$i" = "$2" ] || { echo "$i"; return; }; done
}
if [ -n "${KEEP_HYPR:-}" ]; then ok "kept your monitor setup"
elif command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 && hyprctl monitors -j >/dev/null 2>&1; then
    mapfile -t MONS < <(hyprctl monitors -j | jq -r '.[].name')
    info "detected: ${MONS[*]}"
    if [ "${#MONS[@]}" -eq 1 ]; then
        other=DP-1; [ "${MONS[0]}" = DP-1 ] && other=DP-2      # a second screen plugged in later gets 11-20
        if ask "Single monitor '${MONS[0]}' - use it as the main one ($other becomes the second, if you plug one in)?"; then apply_monitors "${MONS[0]}" "$other"; fi
    elif printf '%s\n' "${MONS[@]}" | grep -qx 'DP-2' && printf '%s\n' "${MONS[@]}" | grep -qx 'DP-1'; then
        hyprctl monitors -j | python3 "$SELF_DIR/config/hypr/scripts/adopt-monitors.py" "$HD/hyprland.lua" --fresh
        ok "layout already uses DP-2/DP-1 - kept your current modes and positions"
    else
        if ask "Remap DP-2/DP-1 to your outputs?"; then
            for i in "${!MONS[@]}"; do info "  [$i] ${MONS[$i]}"; done
            pi="$(pick "$(prompt 'primary output # (workspaces 1-10):')" "")"
            si="$(pick "$(prompt 'secondary output # (workspaces 11-20):')" "$pi")"
            apply_monitors "${MONS[$pi]}" "${MONS[$si]}"
        fi
    fi
else
    warn "Not in a Hyprland session (or jq missing) - edit monitor names by hand:"
    info "  $HD/hyprland.lua   (output = \"DP-2\" and \"DP-1\" at the top, and the line: local screens)"
    info "  run 'hyprctl monitors' to see your output names."
fi

# (5. external-monitor brightness needs no setup any more: scripts/brightness.sh finds the screens)

# ── 6. mouse pointer (asked once; after that it follows each update) ─────────
if command -v jq >/dev/null 2>&1; then
    section "Mouse pointer"
    if [ -d "$HOME/.local/share/icons/Selene-cursors" ] || ask "Draw Selene's mouse pointer now?"; then
        bash "$REPO/quickshell-selene/scripts/build-cursor-theme.sh" --if-changed && ok "pointer in place" \
            || warn "it could not be drawn (non-fatal) - run scripts/build-cursor-theme.sh later"
    fi
    info "To let it lean, turn or grow when you shake the mouse, build a plugin for it (again after each Hyprland update):"
    info "  bash $REPO/quickshell-selene/scripts/build-dynamic-cursors.sh"
fi

# ── 7. hyprimate window-effects plugin (optional, opt-in) ──────────────────
# Selene's open/close effects are hyprimate effect packages (config/hypr/effects/,
# deployed with the hypr config). The plugin itself is upstream hyprimate built
# against the system Hyprland headers - rebuild after every Hyprland upgrade (a
# stale .so refuses to load). hyprland.lua skips a missing .so, so declining here
# only means native open/close animations.
HYPRIMATE_SH="$REPO/quickshell-selene/scripts/build-hyprimate.sh"
if command -v cmake >/dev/null 2>&1 && command -v ninja >/dev/null 2>&1 && pkg-config --exists hyprland 2>/dev/null; then
    section "Window effects plugin (hyprimate)"
    info "Shader open/close effects for windows (petals, fireflies, northern light... - Settings ▸ Windows)."
    if ask "Build and install hyprimate now?"; then
        if bash "$HYPRIMATE_SH"; then
            ok "hyprimate installed - loads on next Hyprland start (now: hyprctl plugin load ~/.local/share/hyprland-plugins/hyprimate.so)"
        else
            warn "hyprimate build failed (non-fatal) - re-run it later; Selene works without it"
        fi
    fi
    info "Rebuild after every Hyprland upgrade:  bash $HYPRIMATE_SH"
else
    info "hyprimate window effects skipped (needs cmake, ninja and Hyprland headers) - build later with: bash $HYPRIMATE_SH"
fi

# ── 7b. Japanese input (optional, opt-in) ───────────────────────────────────
# keyboard-layout.sh --setup writes fcitx5 groups matching hyprland.lua's kb_layout plus
# "ja" (Mozc), and clears fcitx5's own hotkeys; it backs up an existing profile first.
if pacman -Qq fcitx5-mozc >/dev/null 2>&1 && command -v hyprctl >/dev/null 2>&1 && hyprctl devices -j >/dev/null 2>&1; then
    section "Japanese input (fcitx5 + Mozc)"
    info "Super+Alt+Space cycles your kb_layout layouts, then 日本語."
    if ask "Set up fcitx5 for your layouts + Japanese now?"; then
        bash "$HD/scripts/keyboard-layout.sh" --setup && ok "fcitx5 groups written - fcitx5 autostarts with Hyprland"
    fi
fi

# ── 8. wallpapers dir + first-run notes ─────────────────────────────────────
mkdir -p "$HOME/Pictures/Wallpapers/Selene"
section "Done - a few manual touches"
info "• Wallpapers: drop images in ~/Pictures/Wallpapers/Selene/ (set per-monitor in Settings ▸ Wallpaper)."
info "• Optional: ~/.face (lock avatar), your own picture on the lock screen (Settings ▸ Lock and sleep)."
info "• RGB pill: the 'selenesync' binary is a separate program (the bar stays quiet without it)."
info "• App skins (Zen, Discord, Telegram, Steam…) are separate repos; they can follow Selene's colours via ~/.config/selene/palette.json."
section "Launch"
info "Log out and back into Hyprland - hyprland.lua autostarts the shell (qs -c selene)."
info "Or, inside a session:  ~/.config/quickshell/selene/scripts/selene-reload.sh"
info "Then: Super+Space launcher · Super+, settings · Super+G palettes."
info "Verify tools in Settings ▸ Profiles and about ▸ Programs Selene uses (gold ● = found)."
info "Sanity-check the install any time (headless, no GUI needed):"
info "  ~/.config/quickshell/selene/scripts/selene-doctor.sh"
printf '\n%s✓ Selene installed.%s\n' "$B$GRN" "$RST"
