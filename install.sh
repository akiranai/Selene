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
ask()     { local a=""; { read -r -p "  $* [y/N] " a </dev/tty; } 2>/dev/null || a=""; [[ "$a" =~ ^[Yy]$ ]]; }
prompt()  { local v=""; { read -r -p "  $1 " v </dev/tty; } 2>/dev/null || v=""; printf '%s' "$v"; }

# ── preflight ───────────────────────────────────────────────────────────────
[ "$(id -u)" -eq 0 ] && die "Run as your normal user, not root (the script uses sudo/AUR only when you approve)."
[ -d "$REPO/quickshell-selene" ] || die "config/ not found next to install.sh - run this from the cloned repo."

PACMAN=""; AUR=""
command -v pacman >/dev/null 2>&1 && PACMAN=1
for h in paru yay; do command -v "$h" >/dev/null 2>&1 && { AUR="$h"; break; }; done

printf '%sSelene installer%s - repo: %s\n' "$B" "$RST" "$SELF_DIR"

# ── 1. dependencies ─────────────────────────────────────────────────────────
# entry = "cmd|pkg|repo|label"  (cmd empty → detect by package only)
CORE=(
    "hyprctl|hyprland|repo|Hyprland compositor"
    "qs|quickshell-git|aur|Quickshell runtime (qs)"
    "|qt6-base|repo|Qt 6 base"
    "|qt6-declarative|repo|Qt 6 QML"
    "|qt6-5compat|repo|Qt 6 5compat"
    "python3|python|repo|Python (asset builders, keybind parser)"
    "jq|jq|repo|jq (JSON in helper scripts)"
)
RECO=(
    "nmcli|networkmanager|repo|Wi-Fi / Ethernet"
    "curl|curl|repo|Weather / aurora Kp"
    "cliphist|cliphist|repo|Clipboard history"
    "wl-copy|wl-clipboard|repo|Clipboard copy/paste"
    "playerctl|playerctl|repo|Now-playing"
    "pw-play|pipewire|repo|UI chimes (PipeWire)"
    "wpctl|wireplumber|repo|Volume control"
    "brightnessctl|brightnessctl|repo|Laptop backlight"
    "ddcutil|ddcutil|repo|External-monitor brightness"
    "grim|grim|repo|Screen capture"
    "slurp|slurp|repo|Region select"
    "magick|imagemagick|repo|Colour eyedropper"
    "gpu-screen-recorder|gpu-screen-recorder|aur|Screen recording"
    "hypridle|hypridle|repo|Idle management"
    "|xdg-desktop-portal-hyprland|repo|Portals (file pickers)"
    "kitty|kitty|repo|Terminal (Win+Q)"
    "yazi|yazi|repo|File manager (Win+E, in kitty)"
    "zeditor|zed|repo|Text editor (\$EDITOR / \$VISUAL)"
    "qt6ct|qt6ct|repo|Qt app style (QT_QPA_PLATFORMTHEME=qt6ct)"
)
OPT=(
    "awww|awww|aur|Static wallpapers"
    "linux-wallpaperengine|linux-wallpaperengine-git|aur|Live wallpapers"
    "gammastep|gammastep|repo|Night light"
    "xembedsniproxy|xembed-sni-proxy-standalone-git|aur|Legacy tray icons (Wine/Proton apps)"
    "7z|7zip|repo|Archive preview/extract in Yazi"
    "fcitx5|fcitx5|repo|Japanese input (Super+Alt+Space)"
    "|fcitx5-mozc|repo|Japanese converter (Mozc)"
    "rsvg-convert|librsvg|repo|Cursor theme build"
    "xcursorgen|xorg-xcursorgen|repo|Cursor theme build"
    "|hyprcursor|repo|Cursor theme format"
    "|python-pillow|repo|Themed-asset rendering (PIL)"
    "|python-numpy|repo|Finds the moon in a sky picture (aurora crown)"
)

present() {  # present <cmd> <pkg> → 0 if command exists OR package installed
    local cmd="$1" pkg="$2"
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
            sudo pacman -S --needed "${MISS_REPO[@]}"
        fi
        if [ ${#MISS_AUR[@]} -gt 0 ]; then
            if [ -n "$AUR" ]; then
                ask "Install AUR packages via $AUR?" && "$AUR" -S --needed "${MISS_AUR[@]}"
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

# ── 3. hypr: copy (not symlink) + rewrite machine-specifics + back up ───────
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

# ── 4. monitors (interactive, safe) ─────────────────────────────────────────
section "Monitors"
apply_monitors() {  # $1 primary (→DP-2)  $2 secondary (→DP-1)
    local p="$1" s="$2" f
    for f in "$HD/hyprland.lua" "$HD/hyprpaper.conf" "$HD/scripts/workspace-switch.sh"; do
        [ -f "$f" ] || continue
        sed -i -e 's/DP-2/__SEL_PRI__/g' -e 's/DP-1/__SEL_SEC__/g' \
               -e "s/__SEL_PRI__/$p/g" -e "s/__SEL_SEC__/$s/g" "$f"
    done
    # the shipped modes/positions describe the author's 3440x1440 + 2560x1440 stack — let
    # Hyprland pick each screen's preferred mode and lay them out automatically instead
    sed -i -E -e 's/^(    mode +=) "[0-9]+x[0-9]+@[0-9.]+"/\1 "preferred"/' \
              -e 's/^(    position +=) "[0-9]+x[0-9]+"/\1 "auto"/' "$HD/hyprland.lua"
    ok "monitors set - primary=$p (workspaces 1-10), secondary=$s (11-20)"
}
if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 && hyprctl monitors -j >/dev/null 2>&1; then
    mapfile -t MONS < <(hyprctl monitors -j | jq -r '.[].name')
    info "detected: ${MONS[*]}"
    if [ "${#MONS[@]}" -eq 1 ]; then
        if ask "Single monitor '${MONS[0]}' - map both roles to it?"; then apply_monitors "${MONS[0]}" "${MONS[0]}"; fi
    elif printf '%s\n' "${MONS[@]}" | grep -qx 'DP-2' && printf '%s\n' "${MONS[@]}" | grep -qx 'DP-1'; then
        ok "layout already uses DP-2/DP-1 - no change needed"
    else
        if ask "Remap DP-2/DP-1 to your outputs?"; then
            for i in "${!MONS[@]}"; do info "  [$i] ${MONS[$i]}"; done
            pi="$(prompt 'primary output # (workspaces 1-10):')"; pi="${pi:-0}"
            si="$(prompt 'secondary output # (workspaces 11-20):')"; si="${si:-0}"
            apply_monitors "${MONS[$pi]:-${MONS[0]}}" "${MONS[$si]:-${MONS[0]}}"
        fi
    fi
else
    warn "Not in a Hyprland session (or jq missing) - edit monitor names by hand:"
    info "  $HD/hyprland.lua   (output = \"DP-2\"/\"DP-1\", workspace_rule, swap_monitors)"
    info "  $HD/hyprpaper.conf (wallpaper = DP-2,… / DP-1,…)"
    info "  run 'hyprctl monitors' to see your output names."
fi

# ── 5. ddcBuses (external-monitor brightness) ───────────────────────────────
if command -v ddcutil >/dev/null 2>&1; then
    section "External-monitor brightness (ddcutil)"
    mapfile -t BUSES < <(ddcutil detect 2>/dev/null | grep -oiE '/dev/i2c-[0-9]+' | grep -oE '[0-9]+$' || true)
    if [ "${#BUSES[@]}" -gt 0 ]; then
        JSON="[$(IFS=,; echo "${BUSES[*]}")]"
        info "detected i2c buses: $JSON"
        SJ="$HOME/.config/selene/selene.json"
        if [ -f "$SJ" ] && command -v jq >/dev/null 2>&1 && ask "Write ddcBuses=$JSON into selene.json?"; then
            tmp="$(mktemp)"; jq --argjson b "$JSON" '.ddcBuses=$b' "$SJ" >"$tmp" && cat "$tmp" >"$SJ"; rm -f "$tmp"
            ok "ddcBuses set"
        else
            info "add to ~/.config/selene/selene.json after first run:  \"ddcBuses\": $JSON"
        fi
    fi
fi

# ── 6. cursor theme (optional, opt-in) ──────────────────────────────────────
if command -v rsvg-convert >/dev/null 2>&1 && command -v xcursorgen >/dev/null 2>&1; then
    section "Cursor theme"
    if ask "Build the Selene cursor theme now?"; then
        bash "$REPO/quickshell-selene/scripts/build-cursor-theme.sh" && ok "cursor theme built" \
            || warn "cursor build failed (non-fatal) - re-run scripts/build-cursor-theme.sh later"
    fi
    info "Dynamic cursor plugin is a separate manual step (needs Hyprland headers, rebuild per update):"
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
    info "Shader open/close effects for windows (stardust, comet, aurora... - Settings ▸ Motion)."
    if ask "Build and install hyprimate now?"; then
        if bash "$HYPRIMATE_SH"; then
            ok "hyprimate installed - loads on next Hyprland start; hyprimate-late-load.sh reloads it after login so close effects draw (now: hyprctl plugin load ~/.local/share/hyprland-plugins/hyprimate.so)"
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
info "• Wallpapers: drop images in ~/Pictures/Wallpapers/Selene/ (set per-monitor in Settings ▸ Wallpapers)."
info "• Optional: ~/.face (lock avatar), a lock chibi GIF (Settings ▸ Lock)."
info "• RGB pill: the 'selenesync' binary comes from the separate aki-rgb project (bar pill stays quiet without it)."
info "• App skins (Zen, Discord, Telegram, Steam…) are separate repos; they can follow Selene's colours via ~/.config/selene/palette.json."
section "Launch"
info "Log out and back into Hyprland - hyprland.lua autostarts the shell (qs -c selene)."
info "Or, inside a session:  ~/.config/quickshell/selene/scripts/selene-reload.sh"
info "Then: Super+Space launcher · Super+, settings · Super+G palettes."
info "Verify tools in Settings ▸ Integrations ▸ System tools (gold ● = found)."
info "Sanity-check the install any time (headless, no GUI needed):"
info "  ~/.config/quickshell/selene/scripts/selene-doctor.sh"
printf '\n%s✓ Selene installed.%s\n' "$B$GRN" "$RST"
