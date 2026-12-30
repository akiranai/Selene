#!/usr/bin/env bash
# install-greeter.sh — stage the Selene login screen for greetd. If another login manager is in use
# it is NOT switched: the two commands that would are printed. If greetd is already the one in use,
# the new screen shows at the next start, so it asks first. Needs sudo for /usr/share, /var/lib, /etc.
#
#   scripts/greeter/install-greeter.sh [account-to-preselect]
#   scripts/greeter/install-greeter.sh --render <dir>     only write the generated files there (no sudo)
#
# Try it first inside your session: `qs -p <selene>/config/quickshell-selene/greeter.qml`
# (preview mode — greetd isn't running there, Ctrl+Q quits).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHELL_DIR="$(cd "$HERE/../.." && pwd)"          # …/config/quickshell-selene
DEST=/usr/share/selene-greeter
GHOME=/var/lib/selene-greeter                   # the login screen's own home

opt() { hyprctl -j getoption "input:$1" 2>/dev/null | jq -r '.str // empty' 2>/dev/null || true; }
x11() { localectl status 2>/dev/null | sed -n "s/^ *X11 $1: *//p" || true; }
render() {   # render <dir>: hyprland-greeter.lua and home/, from this account's settings
    local layout variant session
    # keyboard: a password typed with another layout is a wrong password
    layout="$(opt kb_layout)"; variant="$(opt kb_variant)"
    [ -n "$layout" ] || { layout="$(x11 Layout)"; variant="$(x11 Variant)"; }
    [[ "$layout" =~ ^[A-Za-z0-9_,-]+$ ]] || layout=us
    [[ "$variant" =~ ^[A-Za-z0-9_,-]*$ ]] || variant=""
    # session: through uwsm when this one is
    session="${SELENE_GREETER_SESSION:-}"
    if [ -z "$session" ]; then
        session=start-hyprland
        [ -z "$(systemctl --user list-units 'wayland-wm@*' --state=active --no-legend 2>/dev/null || true)" ] \
            || session="uwsm start -e -D Hyprland hyprland.desktop"
    fi
    mkdir -p "$1"
    LAYOUT="$layout" VARIANT="$variant" SESSION="$session" GHOME="$GHOME" python3 "$HERE/render-greeter.py" "$HERE/hyprland-greeter.lua" "$1"
}
if [ "${1:-}" = --render ]; then render "${2:?--render needs a folder}"; exit 0; fi
USER_PICK="${1:-$(id -un)}"

command -v greetd >/dev/null || { echo "greetd is not installed (pacman -S greetd)"; exit 1; }
command -v qs >/dev/null      || { echo "quickshell (qs) is not installed"; exit 1; }
getent passwd greeter >/dev/null || { echo "the 'greeter' account is missing (the greetd package creates it)"; exit 1; }
IN_USE=""; if systemctl is-enabled -q greetd 2>/dev/null; then IN_USE=1; fi
if [ -n "$IN_USE" ]; then
    printf 'greetd already runs your login screen: Selene takes its place at the next start. Continue? [y/N] '
    a=""; read -r a </dev/tty || true
    [[ "$a" =~ ^[Yy]$ ]] || { echo "nothing changed"; exit 0; }
fi
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
render "$TMP"

echo "→ copying the shell (themes, strings, lock visuals) to $DEST"
# It sees every password typed at the start, so it belongs to root and none of your programs can change it afterwards. Always a whole new
# copy: one from before belonged to you, nothing in it can be trusted. It changes places with the old one when it is complete, in one step:
# stopped wherever it may be (Ctrl+C, a wrong word for sudo), there is always a whole login screen.
sudo install -d -m755 "$DEST"
sudo rm -rf "$DEST/new"
sudo rsync -a --safe-links --chown=root:root --chmod=D755,Fug-s,Fa+rX,Fgo-w --exclude='.git' --exclude='dev-*' "$SHELL_DIR/" "$DEST/new/"
(cd "$SHELL_DIR" && find . -type l ! -path '*/dev-*') | while read -r l; do [ -L "$DEST/new/$l" ] || echo "  left out, the link leads out of the folder: $l"; done
swap=""; if [ -e "$DEST/quickshell-selene" ]; then swap=--exchange; fi
sudo mv -T $swap "$DEST/new" "$DEST/quickshell-selene"
sudo rm -rf "$DEST/new"
sudo install -m644 "$TMP/hyprland-greeter.lua" "$DEST/hyprland-greeter.lua"
echo "→ giving the login screen its own home in $GHOME"
sudo install -d -m750 -o greeter -g greeter "$GHOME" "$GHOME/.config" "$GHOME/.config/selene"
sudo install -m640 -o greeter -g greeter "$TMP"/home/.config/selene/* "$GHOME/.config/selene/"      # settings, language, own lock picture

CONF=/etc/greetd/config.toml
echo "→ writing $CONF (a backup of the old one is kept as $CONF.bak)"
[ -f "$CONF" ] && sudo cp -n "$CONF" "$CONF.bak"
sudo tee "$CONF" >/dev/null <<TOML
[terminal]
vt = 1

[default_session]
command = "env HOME=$GHOME SELENE_GREETER_USER=$USER_PICK start-hyprland -- -c $DEST/hyprland-greeter.lua"
user = "greeter"
TOML

if [ -n "$IN_USE" ]; then cat <<MSG

✓ Selene is the login screen from the next start. If anything goes wrong: Ctrl+Alt+F3, sign in, then
      sudo cp $CONF.bak $CONF
MSG
else cat <<MSG

✓ Selene greeter staged (your current login manager is unchanged).
  To switch to it (keep a TTY at hand — Ctrl+Alt+F3 — in case anything goes wrong):
      sudo systemctl disable sddm      # or gdm / ly / whatever you use now
      sudo systemctl enable greetd
  To go back: sudo systemctl disable greetd && sudo systemctl enable sddm
MSG
fi
cat <<MSG
  Avatars come from /var/lib/AccountsService/icons/<user> (set one in your desktop's
  account settings, or: sudo install -m644 ~/.face /var/lib/AccountsService/icons/$USER_PICK).
MSG
