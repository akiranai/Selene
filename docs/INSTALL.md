# Installing Selene

On Arch and its relatives `./install.sh` does all of this and asks before each step. This page is for other systems, for doing it by
hand, and for later: [updating](#updating) and [taking it off again](#taking-it-off-again).

## What it needs

Hyprland 0.57 or newer, Quickshell 0.3 or newer, Qt 6 (`qt6-base`, `qt6-declarative`, `qt6-5compat`), Python and `jq`.
DM Serif Display, DM Sans, Space Grotesk and Noto Serif come with Selene; the icons are the font Material Symbols
(`ttf-material-symbols-variable`).

Everything else is up to you: what is missing switches off its own feature, and the rest goes on working.
[deps.list](../config/quickshell-selene/deps.list) says what each package is for. All that is recommended, on Arch:

```bash
sudo pacman -S --needed $(awk -F'|' '/^(core|reco)/ && $4 == "repo" {print $3}' config/quickshell-selene/deps.list)
```

What is there and what is missing also stands in Settings, Profiles and about.

## By hand

Move your own `~/.config/hypr` away first, then, from the folder you cloned:

```bash
mkdir -p ~/.config/quickshell
ln -s "$PWD/config/quickshell-selene" ~/.config/quickshell/selene
ln -s "$PWD/config/selene"            ~/.config/selene
cp -a "$PWD/config/hypr"              ~/.config/hypr
```

Then in `~/.config/hypr/hyprland.lua`:

- **Screens:** the two `hl.monitor` blocks at the top and the line `local screens = { "DP-2", "DP-1" }` below them, the main screen first.
  `hyprctl monitors` tells the names of yours. More screens than two work without an entry.
- **Keyboard:** `kb_layout`, and `kb_variant` if you use one.

Log out and in again. Selene starts with Hyprland and writes its settings to `~/.config/selene/selene.json`.

**First look:** `Super+Space` opens the launcher, `Super+,` the settings, `Super+H` shows all keys. If no bar appears, this says why:

```bash
~/.config/quickshell/selene/scripts/selene-doctor.sh
cat $XDG_RUNTIME_DIR/selene-reload.log
```

**A second password window?** Selene asks for the password itself when a program needs it. Only one program can do that, so take others
(`hyprpolkitagent`, `polkit-gnome`, `lxqt-policykit`) out of your autostart.

## Good to know

- **Brightness** needs no setting up: the laptop's panel (`brightnessctl`) and monitors (`ddcutil`, with the module `i2c-dev` and you in the
  group `i2c`) are found and dimmed together. To dim only some monitors: `"ddcBuses": [4]` in `selene.json`; `ddcutil detect` lists the numbers.
- **On a laptop** the bar shows the battery; its window has power profile, charge limit and keyboard light. Closing the lid sleeps, or with
  a monitor plugged in only switches the panel off.
- **Fingerprint:** install `fprintd`, run `fprintd-enroll`. The password keeps working.
- **Wallpapers** go into `~/Pictures/Wallpapers/Selene/`, your portrait for the lock screen to `~/.face`.

## Extras

Each is built on your machine, and offered by the installer or started by hand (all in `config/quickshell-selene/scripts/`):

| | |
|---|---|
| `build-hyprimate.sh` | Windows open and close with effects, through the plugin [hyprimate](https://github.com/JustinBacher/hyprimate). Needs git, cmake, ninja |
| `build-dynamic-cursors.sh` | The pointer leans, turns, and grows when you shake it |
| `greeter/install-greeter.sh` | The login screen, for `greetd`. Try it first with `qs -p config/quickshell-selene/greeter.qml` (Ctrl+Q ends it). The script changes nothing about your present login: it prints the commands that switch over, and those that switch back |

The two plugins have to be built again after every update of Hyprland; until then windows open as they do without. On Arch
`selene-upgrade-fixer.sh --install` sees to that after each system update, and also builds Quickshell again when Qt has changed.

## Updating

```bash
git pull
./install.sh
```

Your settings stay. A Hyprland file you never changed is replaced; one you changed is merged, and where both sides changed the same lines
yours stay and the installer names them. A copy of how it was lies beside it. This works in the clone you already have: a new download
does not know what you had, and there the installer asks.

Then log out and in again. If you made your own colours, open Vision (`Super+G`) and take them once more, so that new pieces are drawn in them too.

## Taking it off again

```bash
rm ~/.config/quickshell/selene ~/.config/selene     # only links: your settings lie in the clone, in config/selene
mv ~/.config/hypr ~/.config/hypr-selene
```

The installer kept what was there before as `~/.config/hypr.bak-…` (and the same beside the two links): give it its old name back, then log
out and in. What else may be there: the pointer in `~/.local/share/icons/Selene-cursors`, the plugins in
`~/.local/share/hyprland-plugins`, and what `selene-upgrade-fixer.sh --uninstall` stops.
