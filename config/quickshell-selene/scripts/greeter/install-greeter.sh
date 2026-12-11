#!/usr/bin/env bash
# install-greeter.sh — stage the Selene login screen for greetd. It does NOT switch your login
# manager: after a test it prints the two commands that would. Needs sudo for /usr/share + /etc.
#
#   scripts/greeter/install-greeter.sh [account-to-preselect]
#
# Try it first inside your session: `qs -p <selene>/config/quickshell-selene/greeter.qml`
# (preview mode — greetd isn't running there, Ctrl+Q quits).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHELL_DIR="$(cd "$HERE/../.." && pwd)"          # …/config/quickshell-selene
DEST=/usr/share/selene-greeter
USER_PICK="${1:-$(id -un)}"

command -v greetd >/dev/null || { echo "greetd is not installed (pacman -S greetd)"; exit 1; }
command -v qs >/dev/null      || { echo "quickshell (qs) is not installed"; exit 1; }

echo "→ copying the shell (themes, strings, lock visuals) to $DEST"
sudo install -d -m755 "$DEST"
sudo rsync -a --delete --exclude='.git' "$SHELL_DIR/" "$DEST/quickshell-selene/"
sudo install -m644 "$HERE/hyprland-greeter.lua" "$DEST/hyprland-greeter.lua"

CONF=/etc/greetd/config.toml
echo "→ writing $CONF (a backup of the old one is kept as $CONF.bak)"
[ -f "$CONF" ] && sudo cp -n "$CONF" "$CONF.bak"
sudo tee "$CONF" >/dev/null <<TOML
[terminal]
vt = 1

[default_session]
command = "env SELENE_GREETER_USER=$USER_PICK start-hyprland -- -c $DEST/hyprland-greeter.lua"
user = "greeter"
TOML

cat <<MSG

✓ Selene greeter staged (your current login manager is unchanged).
  Avatars come from /var/lib/AccountsService/icons/<user> (set one in your desktop's
  account settings, or: sudo install -m644 ~/.face /var/lib/AccountsService/icons/$USER_PICK).

  To switch to it (keep a TTY at hand — Ctrl+Alt+F2 — in case anything goes wrong):
      sudo systemctl disable sddm      # or gdm / ly / whatever you use now
      sudo systemctl enable greetd
  To go back: sudo systemctl disable greetd && sudo systemctl enable sddm
MSG
