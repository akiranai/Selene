#!/usr/bin/env bash
# selene-upgrade-fixer.sh - rebuild what a system update breaks, then say so.
#
# Three pieces of this desktop are compiled against exact system versions:
#   - quickshell uses Qt's private API: any Qt point release kills the shell
#     until quickshell is rebuilt against the new Qt. Repos sometimes ship a build
#     made for an older Qt, so quickshell is always built here, from Arch's recipe,
#     with an epoch that outranks the repos' versions (pacman -Syu never swaps it
#     back); a new release in Arch's recipe triggers a rebuild too;
#   - the hyprimate and dynamic-cursors Hyprland plugins refuse to load after
#     any Hyprland upgrade (even a pkgrel bump) until they are rebuilt.
#
# A systemd user path unit watches pacman's package database; after every
# transaction this script compares what is installed with what the three
# pieces were built for and rebuilds only what is stale. Nothing here needs
# root: the plugins install into $HOME, and the freshly built quickshell
# package waits for you - the notification's "Install" button opens a terminal
# with the one sudo command.
#
#   selene-upgrade-fixer.sh              check + rebuild what is stale (the service runs this)
#   selene-upgrade-fixer.sh status       print what is stale, build nothing
#   selene-upgrade-fixer.sh install-quickshell   install the waiting package (asks for sudo), restart the shell
#   selene-upgrade-fixer.sh --install    enable the watcher (systemd user units)
#   selene-upgrade-fixer.sh --uninstall  remove the watcher
#
# Testing knobs: SELENE_FIXER_FORCE=qs,plugins (treat as stale),
#                SELENE_FIXER_DRY=1 (log the builds instead of running them).
set -uo pipefail

HERE="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
ME="$HERE/$(basename "${BASH_SOURCE[0]}")"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/selene/upgrade-fixer"
LOG="$STATE/fixer.log"
STAMP="$STATE/plugins-built-for"       # `pacman -Q hyprland` the plugins were built against; $STAMP.<so-name>: each one alone
PENDING="$STATE/quickshell-pending"    # path of a built package waiting for sudo pacman -U
PLUGDIR="$HOME/.local/share/hyprland-plugins"
QS_PKGDIR="$HOME/.local/src/quickshell-pkg"
QS_PKGREPO="https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git"
QS_EPOCH=9                             # our build's epoch: pacman ranks 9:x above any repo x
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
UNIT="selene-upgrade-fixer"
mkdir -p "$STATE"
HINT=""

log() { printf '%s  %s\n' "$(date '+%F %T')" "$*" | tee -a "$LOG"; }
forced() { case ",${SELENE_FIXER_FORCE:-}," in *",$1,"*) return 0 ;; esac; return 1; }

# ── what is stale? ──────────────────────────────────────────────────────────
qt_version() { pacman -Q qt6-base 2>/dev/null | awk '{print $2}' | sed 's/-.*//; s/^[0-9]*://'; }
# The Qt version a quickshell binary was compiled against is baked in as a bare string.
qs_built_for() { strings "$1" 2>/dev/null | grep -xE '6\.[0-9]+\.[0-9]+' | head -1; }
hypr_version() { pacman -Q hyprland 2>/dev/null; }

qs_installed() { pacman -Q quickshell 2>/dev/null | awk '{print $2}'; }    # e.g. 9:0.3.2-1

# pkgver-pkgrel of Arch's current quickshell recipe (fetched once per run; empty offline).
QS_RECIPE=""
qs_recipe_version() {
    if [ -z "$QS_RECIPE" ] && [ -d "$QS_PKGDIR/.git" ]; then
        timeout 20 git -C "$QS_PKGDIR" fetch -q origin 2>/dev/null
        local pb; pb="$(git -C "$QS_PKGDIR" show '@{upstream}:PKGBUILD' 2>/dev/null)" || pb="$(cat "$QS_PKGDIR/PKGBUILD" 2>/dev/null)"
        local v r; v="$(sed -n 's/^pkgver=//p' <<<"$pb" | head -1)"; r="$(sed -n 's/^pkgrel=//p' <<<"$pb" | head -1)"
        [ -n "$v" ] && [ -n "$r" ] && QS_RECIPE="$v-$r"
    fi
    printf '%s' "$QS_RECIPE"
}

# Why quickshell needs a rebuild (empty: it doesn't).
qs_stale_reason() {
    forced qs && { echo "forced"; return; }
    local bin; bin="$(command -v quickshell)" || return     # not installed: nothing to fix
    local built qt; built="$(qs_built_for "$bin")"; qt="$(qt_version)"
    if [ -n "$built" ] && [ -n "$qt" ] && [ "$built" != "$qt" ]; then echo "built for Qt $built, system has $qt"; return; fi
    local inst; inst="$(qs_installed)"
    case "$inst" in "$QS_EPOCH":*) ;; *) echo "installed $inst is not Selene's build"; return ;; esac
    local want; want="$(qs_recipe_version)"
    [ -n "$want" ] && [ "$inst" != "$QS_EPOCH:$want" ] && echo "Arch's recipe is at $want, installed $inst"
}
qs_stale() { [ -n "$(qs_stale_reason)" ]; }

# A package already built for the current Qt (and the current recipe) still waiting to be installed?
qs_pending_ok() {
    [ -f "$PENDING" ] || return 1
    local pkg want; pkg="$(cat "$PENDING")"; want="$(qs_recipe_version)"
    [ -f "$pkg" ] && [ "$(cat "$PENDING.qt" 2>/dev/null)" = "$(qt_version)" ] || return 1
    case "$(basename "$pkg")" in "quickshell-$QS_EPOCH:"*) ;; *) return 1 ;; esac
    [ -z "$want" ] || case "$(basename "$pkg")" in "quickshell-$QS_EPOCH:$want-"*) ;; *) return 1 ;; esac
}

plugins_present() { [ -f "$PLUGDIR/hyprimate.so" ] || [ -f "$PLUGDIR/dynamic-cursors.so" ]; }
plugins_stale() {
    forced plugins && return 0
    plugins_present || return 1
    [ -n "$(hypr_version)" ] && [ "$(cat "$STAMP" 2>/dev/null)" != "$(hypr_version)" ]
}

# ── builds ──────────────────────────────────────────────────────────────────
run_build() {   # run_build <label> <command...>  → 0 ok / 1 failed, output in the log
    local label="$1"; shift
    log "── $label: $*"
    if [ -n "${SELENE_FIXER_DRY:-}" ]; then log "   (dry run, skipped)"; return 0; fi
    local rc=0
    "$@" >>"$LOG" 2>&1 || rc=$?
    if [ $rc = 0 ]; then log "── $label: ok"; return 0; fi
    log "── $label: FAILED (exit $rc)"; return 1
}

build_plugin() {   # build_plugin <so-name> <script>; keeps the previous .so as .prev
    local so="$PLUGDIR/$1" script="$HERE/$2"
    [ -f "$so" ] || return 2                       # not used on this machine
    [ -x "$script" ] || { log "$2 missing"; return 1; }
    [ -n "${SELENE_FIXER_DRY:-}" ] || cp -p "$so" "$so.prev"
    run_build "$1" "$script"
}

# Upstream's archive download is sometimes down while its git server is fine: make
# the source tarball makepkg expects from the release tag instead.
qs_source_from_git() {
    local ver url tmp
    ver="$(sed -n 's/^pkgver=//p' "$QS_PKGDIR/PKGBUILD" | head -1)"
    [ -n "$ver" ] || return 1
    tmp="$(mktemp -d "$STATE/qs-src.XXXXXX")" || return 1
    for url in "https://git.outfoxxed.me/quickshell/quickshell" "https://github.com/quickshell-mirror/quickshell"; do
        rm -rf "$tmp/src"
        if run_build "quickshell: source from git ($url)" \
               git -c advice.detachedHead=false clone --depth 1 --branch "v$ver" "$url" "$tmp/src" \
           && git -C "$tmp/src" archive --format=tar.gz --prefix=quickshell/ \
                  -o "$QS_PKGDIR/quickshell-$ver.tar.gz" HEAD; then
            rm -rf "$tmp"; return 0
        fi
    done
    rm -rf "$tmp"; return 1
}

build_quickshell() {
    local owner; owner="$(pacman -Qqo "$(command -v quickshell)" 2>/dev/null)"
    if [ "$owner" != quickshell ]; then
        log "quickshell comes from package '$owner', not Arch's 'quickshell': rebuild it your usual way"
        return 1
    fi
    if [ -n "${SELENE_FIXER_DRY:-}" ]; then log "── quickshell: (dry run, skipped)"; return 0; fi
    if [ -d "$QS_PKGDIR/.git" ]; then
        run_build "quickshell: update packaging" git -C "$QS_PKGDIR" pull --ff-only || return 1
    else
        mkdir -p "$(dirname "$QS_PKGDIR")"
        run_build "quickshell: fetch packaging" git clone "$QS_PKGREPO" "$QS_PKGDIR" || return 1
    fi
    # Arch's recipe plus our epoch, in a side file so `git pull` never conflicts.
    sed -e '/^epoch=/d' -e "/^pkgrel=/a epoch=$QS_EPOCH" "$QS_PKGDIR/PKGBUILD" >"$QS_PKGDIR/PKGBUILD.selene"
    # -C: start from clean sources; reused objects would keep the old Qt's private headers.
    # No -s: installing missing build dependencies needs sudo; a missing one fails here
    # and the log names it.
    local from; from="$(wc -l <"$LOG")" built_ok=0
    ( cd "$QS_PKGDIR" && run_build "quickshell: makepkg" makepkg -p PKGBUILD.selene -C -f --noconfirm ) && built_ok=1
    if [ $built_ok = 0 ] && tail -n +"$((from + 1))" "$LOG" | grep -q 'Failure while downloading' \
       && qs_source_from_git; then
        # The tarball was made locally from upstream's release tag, so it cannot match
        # the recipe's checksum of the server-made archive.
        from="$(wc -l <"$LOG")"
        ( cd "$QS_PKGDIR" && run_build "quickshell: makepkg (source from git tag)" \
            makepkg -p PKGBUILD.selene -C -f --noconfirm --skipchecksums ) && built_ok=1
    fi
    if [ $built_ok = 0 ]; then
        # The usual cause: a build-only dependency was cleaned up as an orphan.
        local deps
        deps="$(tail -n +"$((from + 1))" "$LOG" | sed -n '/Missing dependencies/,/^==>.*ERROR/s/^ *-> \([A-Za-z0-9@._+-]*\).*/\1/p' | sort -u | tr '\n' ' ')"
        [ -n "${deps// /}" ] && HINT="Build tools missing. Run: sudo pacman -S --asdeps ${deps% }"
        tail -n +"$((from + 1))" "$LOG" | grep -q 'Failure while downloading' \
            && HINT="The quickshell source download failed (server error). It retries after the next update, or run: $ME"
        return 1
    fi
    local pkg
    pkg="$(cd "$QS_PKGDIR" && makepkg -p PKGBUILD.selene --packagelist 2>/dev/null | grep -v -- '-debug-' | head -1)"
    [ -f "$pkg" ] || { log "makepkg finished but no package file found"; return 1; }
    local built; built="$(qs_built_for "$QS_PKGDIR/pkg/quickshell/usr/bin/quickshell")"
    if ! forced qs && [ "$built" != "$(qt_version)" ]; then
        log "built package targets Qt '$built', system has '$(qt_version)'"; return 1
    fi
    echo "$pkg" >"$PENDING"; qt_version >"$PENDING.qt"
    log "quickshell package ready: $pkg"
}

# ── telling the user ────────────────────────────────────────────────────────
have_notifier() { busctl --user status org.freedesktop.Notifications >/dev/null 2>&1; }
# When the service ends, systemd ends all it has started. What has to stay gets a unit of its own, with the display
# of whoever runs this (systemd may not know it); and a shell started from the terminal outlives the terminal.
alone() {
    command -v systemd-run >/dev/null 2>&1 || return 1
    local v env=()
    for v in PATH HOME XDG_STATE_HOME XDG_RUNTIME_DIR XDG_CURRENT_DESKTOP WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE; do
        [ -z "${!v:-}" ] || env+=("--setenv=$v")
    done
    systemd-run --user --collect --quiet -p KillMode=process "${env[@]}" -- "$@" >/dev/null 2>&1 9>&-
}
open_install_terminal() {
    local kitty; kitty="$(command -v kitty)" || return 1
    set -- "$kitty" --class selene-upgrade-fixer --title "Selene upgrade fixer" "$ME" install-quickshell
    alone "$@" || setsid -f "$@" >/dev/null 2>&1 9>&-
}
ask_install() {   # ask_install <title> <body>: the notification with the "Install" button, and waits for it
    local choice
    choice="$(timeout 900 notify-send -a "Selene" -u critical -i system-software-update \
          --wait -A install="Install" "$1" "$2" 2>/dev/null)"
    [ "$choice" = install ] && open_install_terminal
}

report() {   # report <title> <body> <want-install-button: 0|1>
    local title="$1" body="$2" install="$3"
    log "report: $title | ${body//$'\n'/ / }"
    if ! have_notifier; then
        # The shell itself is down (that is what a Qt bump does), so no toast can show.
        [ "$install" = 1 ] && open_install_terminal
        return
    fi
    if [ "$install" = 1 ]; then
        alone "$ME" ask-install "$title" "$body" && return
        ( ask_install "$title" "$body" ) 9>&- &   # 9>&-: don't hold the run lock while waiting
        disown
    else
        notify-send -a "Selene" -i system-software-update "$title" "$body" 2>/dev/null
    fi
}

# ── commands ────────────────────────────────────────────────────────────────
cmd_status() {
    echo "Qt installed:            $(qt_version)"
    echo "quickshell built for Qt: $(qs_built_for "$(command -v quickshell)")"
    echo "quickshell installed:    $(qs_installed)  (Selene's build = $QS_EPOCH:<version>; Arch recipe: $(qs_recipe_version))"
    echo "Hyprland installed:      $(hypr_version)"
    echo "plugins built for:       $(cat "$STAMP" 2>/dev/null || echo '(never recorded)')"
    local why; why="$(qs_stale_reason)"
    [ -n "$why" ] && echo "→ quickshell needs a rebuild ($why)" || echo "→ quickshell is fine"
    qs_pending_ok && echo "→ a rebuilt quickshell package is waiting: $(cat "$PENDING")"
    plugins_stale && echo "→ Hyprland plugins need a rebuild" || echo "→ Hyprland plugins are fine"
    echo "log: $LOG"
}

cmd_run() {
    exec 9>"$STATE/lock"
    flock -n 9 || exit 0                                   # another run is already on it
    # Triggered while pacman is still writing: wait for the transaction to end.
    local waited=0
    while [ -e /var/lib/pacman/db.lck ] && [ $waited -lt 3600 ]; do sleep 5; waited=$((waited + 5)); done
    sleep 2

    local do_qs=0 do_plug=0
    qs_stale && ! qs_pending_ok && do_qs=1
    plugins_stale && do_plug=1
    if [ $do_qs = 0 ] && [ $do_plug = 0 ]; then
        # Still remind about a built package nobody installed yet.
        if qs_stale && qs_pending_ok; then
            report "Quickshell rebuild is waiting" "Built for Qt $(qt_version). Press Install to finish." 1
        fi
        exit 0
    fi

    log "════ run: qt=$(qt_version) hyprland='$(hypr_version)' qs=$do_qs plugins=$do_plug"
    [ $do_qs = 1 ] && log "   quickshell: $(qs_stale_reason)"
    local ok=() bad=() install=0
    if [ $do_plug = 1 ]; then
        local any_bad=0 rc
        for pair in "hyprimate.so build-hyprimate.sh" "dynamic-cursors.so build-dynamic-cursors.sh"; do
            # Built for this Hyprland in an earlier run, and only the other one failed? Then it is good.
            local mine="$STAMP.${pair%% *}"
            [ "$(cat "$mine" 2>/dev/null)" = "$(hypr_version)" ] && ! forced plugins && continue
            # shellcheck disable=SC2086
            build_plugin $pair; rc=$?
            case $rc in
                0) ok+=("${pair%%.so*}"); [ -n "${SELENE_FIXER_DRY:-}" ] || hypr_version >"$mine" ;;
                1) bad+=("${pair%%.so*}"); any_bad=1 ;;
            esac
        done
        [ $any_bad = 0 ] && [ -z "${SELENE_FIXER_DRY:-}" ] && hypr_version >"$STAMP"
    fi
    if [ $do_qs = 1 ]; then
        if build_quickshell; then ok+=("quickshell"); [ -z "${SELENE_FIXER_DRY:-}" ] && install=1
        else bad+=("quickshell"); fi
    fi

    local body=""
    [ ${#ok[@]} -gt 0 ] && body+="Rebuilt: ${ok[*]}."$'\n'
    [ ${#bad[@]} -gt 0 ] && body+="FAILED: ${bad[*]}. Log: $LOG"$'\n'
    [ -n "$HINT" ] && body+="$HINT"$'\n'
    [ $do_plug = 1 ] && [ ${#ok[@]} -gt 0 ] && body+="Plugins load at your next login."$'\n'
    [ $install = 1 ] && body+="Quickshell is built; press Install to finish (asks for your password)."
    local title="Selene: rebuilt after the update"
    [ ${#bad[@]} -gt 0 ] && title="Selene: a rebuild failed"
    report "$title" "${body%$'\n'}" $install
    [ ${#bad[@]} -eq 0 ]
}

cmd_install_quickshell() {
    # a newer recipe does not matter here; a package made for a Qt that is gone does: the shell would not start
    if [ ! -f "$(cat "$PENDING" 2>/dev/null)" ] || [ "$(cat "$PENDING.qt" 2>/dev/null)" != "$(qt_version)" ]; then
        echo "No rebuilt quickshell package for this Qt is waiting. Run: $ME"; read -rp "Enter to close… " _; exit 1
    fi
    local pkg; pkg="$(cat "$PENDING")"
    echo "Installing the rebuilt quickshell:"; echo "  $pkg"; echo
    if sudo pacman -U "$pkg"; then
        rm -f "$PENDING" "$PENDING.qt"
        echo; echo "Restarting the shell…"
        "$HERE/selene-reload.sh"
        echo "Done."
    else
        echo; echo "Install did not complete; the package is still waiting."
    fi
    read -rp "Enter to close… " _
}

cmd_install_units() {
    mkdir -p "$UNITS"
    cat >"$UNITS/$UNIT.service" <<EOF
[Unit]
Description=Selene: rebuild quickshell / Hyprland plugins after a system update

[Service]
Type=oneshot
Nice=10
ExecStart="$ME"
EOF
    cat >"$UNITS/$UNIT.path" <<EOF
[Unit]
Description=Selene: watch pacman's package database

[Path]
PathChanged=/var/lib/pacman/local
Unit=$UNIT.service

[Install]
WantedBy=default.target
EOF
    # Catches an update done from a TTY or right before a shutdown.
    cat >"$UNITS/$UNIT.timer" <<EOF
[Unit]
Description=Selene: check for stale builds shortly after login

[Timer]
OnStartupSec=3min
Unit=$UNIT.service

[Install]
WantedBy=timers.target
EOF
    # First install: if both plugins are loaded in the running Hyprland and it is
    # the installed version, they are evidently built for it - record that.
    if [ ! -f "$STAMP" ] && command -v hyprctl >/dev/null 2>&1; then
        local running installed loaded
        running="$(hyprctl version 2>/dev/null | sed -n 's/^Hyprland \([0-9.]*\).*/\1/p' | head -1)"
        installed="$(hypr_version | awk '{print $2}' | sed 's/-.*//; s/^[0-9]*://')"
        loaded="$(hyprctl plugin list 2>/dev/null)"
        local all=1
        [ -f "$PLUGDIR/hyprimate.so" ] && ! grep -q '^Plugin hyprimate' <<<"$loaded" && all=0
        [ -f "$PLUGDIR/dynamic-cursors.so" ] && ! grep -q '^Plugin dynamic-cursors' <<<"$loaded" && all=0
        if [ -n "$running" ] && [ "$running" = "$installed" ] && [ $all = 1 ]; then
            hypr_version >"$STAMP"
        fi
    fi
    systemctl --user daemon-reload
    systemctl --user enable --now "$UNIT.path" "$UNIT.timer"
    cmd_status
}

cmd_uninstall_units() {
    systemctl --user disable --now "$UNIT.path" "$UNIT.timer" 2>/dev/null
    rm -f "$UNITS/$UNIT.service" "$UNITS/$UNIT.path" "$UNITS/$UNIT.timer"
    systemctl --user daemon-reload
    echo "watcher removed (state and log kept in $STATE)"
}

case "${1:-run}" in
    run) cmd_run ;;
    status) cmd_status ;;
    install-quickshell) cmd_install_quickshell ;;
    ask-install) ask_install "${2:-}" "${3:-}" ;;
    --install) cmd_install_units ;;
    --uninstall) cmd_uninstall_units ;;
    *) sed -n '2,24p' "$ME" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
