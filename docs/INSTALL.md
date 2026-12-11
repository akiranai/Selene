# Installing Selene

Selene is a Quickshell config for Hyprland. This guide covers the dependencies, wiring it into a
Hyprland session, and the handful of machine-specific values you must change (monitor names,
wallpaper path). It targets Arch/CachyOS package names; adapt for your distro.

> **Shortcut:** `./install.sh` (in the repo root) automates §4–6 below — dependency report + opt-in
> install, the symlinks, the `hypr/` copy with your home path rewritten, monitor remap, ddcBuses, and
> the cursor theme. This page is the reference for what it does and for a fully manual install.

> **Design note — graceful degradation.** Selene detects its optional tools at startup
> (`command -v`). A missing tool **silently disables just its feature** — the shell still runs.
> Settings → **Integrations → System tools** shows what was found (gold ●) vs missing (rose ○).
> So you can start minimal and add tools later.

---

## 1. Core dependencies (required)

Without these the shell won't start or will be badly broken.

| Package | Provides | Without it |
|---|---|---|
| `hyprland` | the compositor | nothing runs |
| `quickshell` (git) | the shell runtime (`qs`) | no shell |
| `qt6-base`, `qt6-declarative`, `qt6-5compat` | Qt 6 / QML | no shell |
| `python` | asset builders, keybind parser, cursor polling | palette regen + keybinds fail |
| `jq` | JSON parsing in the helper scripts | wallpapers / config scripts fail |

## 2. Recommended (feature-complete desktop)

Each maps to a visible feature. Missing ones auto-disable (see the note above).

| Package | Feature it powers |
|---|---|
| `networkmanager` (`nmcli`) | Wi-Fi / Ethernet status + Wi-Fi picker |
| `curl` | weather (bar, Météore, lock screen), aurora Kp index |
| `cliphist` + `wl-clipboard` (`wl-copy`/`wl-paste`) | clipboard history |
| `playerctl` | now-playing (lock screen, Console) — plus native MPRIS in the bar |
| `pipewire` / `wireplumber` (`pw-play`, `wpctl`) | UI chimes, volume control |
| `brightnessctl` | laptop backlight |
| `ddcutil` | external-monitor brightness (needs `i2c-dev` module + `i2c` group) |
| `grim`, `slurp`, `imagemagick` (`magick`) | Prisme colour eyedropper |
| `gpu-screen-recorder` | screen recording (Console / `record` keybind) |
| `kitty` | terminal (Win+Q) |
| `yazi` | file manager (Win+E, runs in kitty) |
| `zed` (`zeditor`) | text editor — exported as `$EDITOR` / `$VISUAL` |
| `qt6ct` | Qt app style (Fusion) — `QT_QPA_PLATFORMTHEME=qt6ct`, no KDE theming |
| `hypridle` | idle → Selene's lock screen, lock before sleep, DPMS off |
| `xdg-desktop-portal-hyprland` | file pickers, screenshots portal |

## 3. Optional

| Package | Feature |
|---|---|
| `awww` (or your static wallpaper daemon) | static wallpapers |
| `linux-wallpaperengine-git` | live Wallpaper Engine wallpapers |
| `gammastep` | night-light |
| `xembed-sni-proxy-standalone-git` (AUR, `xembedsniproxy`) | legacy XEmbed tray icons (Wine/Proton apps) — standalone build, no Plasma needed |
| `7zip` | archive preview / extract in Yazi |
| `fcitx5` + `fcitx5-mozc` | Japanese input — `Super+Alt+Space` cycles the layouts in `kb_layout` and then 日本語 |
| `ttf-...` — a serif, sans & mono (Selene uses Cinzel / Rubik / a Nerd Font by default) | correct typography |

---

## 4. Wire it into Hyprland

The repo keeps everything under `selene/config/`. Symlink the three trees into place:

```bash
REPO=~/Documents/projects/selene/config     # wherever you cloned it
ln -s "$REPO/quickshell-selene" ~/.config/quickshell/selene
ln -s "$REPO/selene"            ~/.config/selene
# Hyprland config — merge or symlink; back up your own first
ln -s "$REPO/hypr"             ~/.config/hypr
```

`~/.config/selene/selene.json` is created with defaults on first run (and mirrored to `.bak`).

Launch is handled by `hyprland.lua`'s startup block (`qs -c selene -n`, plus hypridle, the
wallpaper daemon, clipboard watchers, etc.). To restart the shell safely at any time:

```bash
~/.config/quickshell/selene/scripts/selene-reload.sh   # bound to Super+Shift+R
```

Never launch `qs` by hand while an instance is running — the reload script serialises kill→relaunch
to avoid duplicate bars.

Optional: the window open/close effects run on the [hyprimate](https://github.com/JustinBacher/hyprimate)
compositor plugin. Selene's seven effects are hyprimate effect packages in `config/hypr/effects/`;
the build script fetches a pinned hyprimate, applies Selene's small fixes from
`config/quickshell-selene/scripts/hyprimate-patches/` and installs the plugin:

```bash
config/quickshell-selene/scripts/build-hyprimate.sh   # needs git, cmake, ninja and the Hyprland headers
```

`hyprland.lua` loads `~/.local/share/hyprland-plugins/hyprimate.so` at startup if present and skips it otherwise. Rebuild after
every Hyprland upgrade (a stale `.so` refuses to load; the shell falls back to native
animations). Selectable in Settings ▸ Motion ▸ Window effects.

Selene is a **polkit authentication agent** while it runs (password prompts for pkexec, disk
mounts, GParted…). Only one agent can register per session, so remove any other agent you
start yourself (`hyprpolkitagent`, `polkit-gnome`, `lxqt-policykit`…) from your autostart.

Optional: **Selene login screen** (greetd). It reuses the lock screen's scene, lists the regular
accounts (Tab switches) and starts your Hyprland session. Preview it inside your session first —
`qs -p config/quickshell-selene/greeter.qml` (Ctrl+Q quits) — then stage it:

```bash
config/quickshell-selene/scripts/greeter/install-greeter.sh    # needs greetd; does not switch login managers
```

The script copies the shell to `/usr/share/selene-greeter`, writes `/etc/greetd/config.toml`
(backing up the old one) and prints the two `systemctl` commands that switch from your current
login manager, and the two that switch back. Keep a TTY handy (Ctrl+Alt+F2) the first time.

---

## 5. Machine-specific edits (do these before first login)

Selene was built for a specific two-monitor rig. Change these to match yours:

**Monitor names** — the config hardcodes `DP-2` (primary) and `DP-1` (secondary). Grep and replace:

| File | What |
|---|---|
| `config/hypr/hyprland.lua` | `hl.monitor{}` blocks (resolution/position/refresh) + `workspace_rule` pinning (`DP-2` → workspaces 1-10, `DP-1` → 11-20) + the `swap_monitors` bind |
| `config/hypr/hyprland.lua` (workspace pinning) | which output owns workspaces 1-10 vs 11-20 |

Run `hyprctl monitors` to get your output names, resolutions and positions. (Selene's overlays
auto-detect the *focused* monitor at runtime, so only the compositor-level `hyprland.lua` values are
hardcoded.)

**External-monitor brightness (`ddcutil`)** — set the `/dev/i2c-*` buses in `selene.json`:

```json
"ddcBuses": [4, 5]
```

Find yours with `ddcutil detect` (the "I2C bus" line per monitor). Defaults to `[4, 5]` if absent.

**Wallpaper directory** — defaults to `~/Pictures/Wallpapers/Selene/`. Drop images there, or set
per-monitor wallpapers in Settings → Wallpapers. The directory is auto-created.

**Optional personal touches** (all degrade gracefully if absent):
- `~/.face` — lock-screen / dashboard avatar image
- `lockChibi` (Settings) — a GIF/PNG centrepiece for the lock screen (falls back to a breathing moon)
- `~/.local/bin/selenesync` — an optional companion RGB-controller app (not published); the bar's
  SeleneSync pill and the `barSync` toggle stay off/quiet without it

---

## 6. First-run checklist

1. `selene-reload.sh` → a bar should appear on each monitor.
2. `Super+Space` → the launcher opens. `Super+,` → Settings.
3. Settings → **Integrations → System tools**: verify the tools you installed show gold ●.
   Anything rose ○ just means that feature is off until you install it.
4. `Super+G` → Vision → pick a palette to confirm the live re-theme works.

If the bar doesn't appear, check the log: `cat $XDG_RUNTIME_DIR/selene-reload.log`.

---

## Updating

The repo's history is linear — updating is a plain pull:

1. `git pull` in your clone.
2. `./install.sh` again. It's idempotent: it reports newly-required packages, re-wires any
   config that moved, and offers the optional builds (cursor theme, the hyprimate window-effects
   plugin). Since the config trees are symlinked into `~/.config`, most changes are live the
   moment you pull.
3. Rebuild hyprimate if you use it: the installer offers it, or manually
   `config/quickshell-selene/scripts/build-hyprimate.sh`.
   (Also required after every Hyprland upgrade — a stale `.so` refuses to load and the shell
   falls back to native animations.)
4. Log out and back in, so Hyprland reloads its config and plugins. For shell-only changes,
   `~/.config/quickshell/selene/scripts/selene-reload.sh` is enough.
5. **If you use a custom palette**: re-apply it once in Vision (`Super+G` → your palette →
   apply). Releases can add new generated art, and your themed copies in
   `~/.config/selene/themed-assets/` only pick them up on a regen — until then the new pieces
   would render blank. (Equivalent manual command, from `config/quickshell-selene/`:
   `O="$HOME/.config/selene/themed-assets" ; for s in build-ui-assets build-decor-assets build-switcher-assets; do SELENE_ASSET_OUT="$O" python3 "scripts/$s.py"; done`)
6. Sanity-check any time with `~/.config/quickshell/selene/scripts/selene-doctor.sh`
   (headless — verifies tools, shaders, config wiring).
