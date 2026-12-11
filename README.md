# Selene

A desktop shell for **Hyprland**, built with **Quickshell** (QML).

Instead of a bar from one project, a launcher from another and five mismatched popups, Selene
ships the whole desktop as one matching set: a status bar with a moon pendant in the middle,
full-screen "disc" menus you flip through like a carousel, a lock screen, an idle screensaver,
and a palette editor that re-themes the shell, its terminal, editor and GTK apps at once.

The look is navy, gold and lavender. English by default, French included, translatable to
anything. Current version: `v0.8.0`.

![Launcher](art/screenshots/launcher.png)

---

## What's in it

### The bar

A slim bar per monitor. The moon in the centre shows the real lunar phase, glints when a
notification lands, and can chime on the hour. Around it: workspaces drawn as a
little constellation, wifi/volume/mic/brightness pips with hover flyouts, keyboard layout, tray,
now-playing, notifications, Bluetooth, power, clock. There's an optional network-rate pill and an
RGB sync indicator if you use those.

### The carousel

The big menus are 520px discs floating over an animated nebula. You can flip between them with
arrows on either side, or jump straight in:

| Surface | Keybind | What it is |
|---|---|---|
| **Launcher** | `Super+Space` | App launcher with live search, recents and favourites |
| **Switcher** | `Super+Tab` | Window switcher. Windows arrive as comet streaks and condense into burning crystal cards fanned along a golden arc — live previews, blue rim fire, a flare when you confirm |
| **Console** | `Super+K` | Quick actions: wifi, bluetooth, volume, brightness, night light, recording, keep-awake |
| **Calendar** | `Super+A` | A lunar almanac. Each day orbits the rim at its real moon phase |
| **Overview** | `Super+W` | Workspace map with window lists |
| **Astrolabe** | `Super+M` | System monitor. CPU/RAM/GPU/disk/net as orbits, with sparklines and top processes |
| **Sky Chart** | `Super+Y` | The actual night sky at your location: stars, constellations, planets, the Moon |
| **Météore** | `Super+T` | Weather as a time-disc. 7 days, hourly, sun/moon rise and set, aurora Kp |

![Console](art/screenshots/console.png)
![Sky Chart](art/screenshots/skychart.png)

### Smaller tools

- **Vision** (`Super+G`) palette picker and editor (more below)
- **Sigils** (`Super+.`) glyph and emoji picker
- **Prisme** (`Super+Shift+C`) screen colour eyedropper
- **Clipboard** (`Super+Shift+V`) history with pinning and image previews
- **Keyboard** (`Super+Alt+Space`, or click the bar chip) cycles your layouts and then 日本語 (Japanese via fcitx5 + Mozc)
- **Shortcuts** (`Super+H`) a cheat sheet of every keybind, parsed from your actual Hyprland config
- **Settings** (`Super+,`) twelve chapters of knobs
- **Journal** notification history

![Météore](art/screenshots/meteore.png)
![Astrolabe](art/screenshots/astrolabe.png)

### The ambient stuff

Toasts, volume/brightness OSD, a cosmic backdrop that survives menu swaps, a cursor trail (six
styles, from a woven gold braid to a comet with stardust), a PAM lock screen, and a screensaver
that deals your open windows out of the moon as burning crystal cards, orbiting on golden rings
among drifting worlds. Critical notifications burn rose until you acknowledge them; the big
discs greet you with a gold flare lapping their rim. If you want, the ambience reacts to the
weather outside: rain, snow, lightning, fog.

Selene is also your polkit agent: when an app asks for administrator rights, the password
prompt is a Selene panel. The same moonlit scene can greet you at login too, as an optional
greetd login screen. Network status comes live from NetworkManager, and Hyprland 0.57's new
looks are one click away: eleven blur styles (from classic frost to aurora, raindrops or a
fluid jar), a native comet glow around the focused window, and wobbly windows.

Windows can open and close by coming apart: they crumble into stardust, tear into a comet's
tail, lift away as aurora ribbons, wrap into a setting moon, flip over in slats behind a
rising dawn line, shatter into a constellation, or spiral into a smoking void, and the
blur behind the window follows the pieces. They run on the
[hyprimate](https://github.com/JustinBacher/hyprimate) compositor plugin (optional; the
installer offers the build), whose own eight styles are selectable too. Pick an effect for
opening and another for closing in Settings ▸ Motion; they follow your palette.

![Lock screen](art/screenshots/lockscreen.png)

---

## Theming

Open Vision, drag any of the 16 colour tokens (or import a `.gpl`, or generate a palette from
your wallpaper) and the shell crossfades to the new colours while you watch. When you commit the
palette, it also gets pushed outside the shell: kitty, Zed, GTK, the cursor theme and the window
borders. App skins (browser, chat apps…) live in their own repos and can follow the same colours
through `~/.config/selene/palette.json` / `palette.css`.

Most of Selene's art is generated by scripts rather than drawn once, which is what makes this
possible: crystal cards, disc frames, seat glows, sky panoramas and the cursors are all rebuilt
in your palette and hot-swapped without a restart. The default palette reproduces the shipped
artwork exactly.

![Vision palette editor](art/screenshots/settings.png)

---

## Generated vs hand-made

| Asset group | How it's made | Palette-aware? |
|---|---|---|
| UI art (`assets/ui/`): seats, frames, gems, guides | `scripts/build-ui-assets.py` | yes, regenerated |
| Decor pack (`assets/decor/selene/`): rings, filigree, sky | `scripts/build-decor-assets.py` | yes, regenerated |
| Switcher art (`assets/switcher/`): cards, clouds, panorama | `scripts/build-switcher-assets.py` | yes, regenerated |
| Cursor theme | `scripts/build-cursor-theme.sh` | yes, regenerated |
| UI sounds | `scripts/build-sounds.py` | procedural audio |
| Star catalogue (Sky Chart) | `scripts/gen-star-catalog.py` | astronomical data |
| Moon surface (`assets/moon-surface.png`) | hand-painted greyscale, shaded live | swap the file |
| Wallpapers | your own images | swap the files |
| Lock chibi | your own GIF/PNG (`lockChibi` setting) | swap the file |
| Avatar (`~/.face`) | your own image | swap the file |

The layered `.ora` sources for the hand-made pieces live in `art/ora/` if you want to open them
in Krita or GIMP. [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md) covers all of this.

---

## Install

You need Hyprland and Quickshell. Everything else is optional: missing tools disable their own
feature at startup (you can see what was found in Settings, under Integrations) instead of
breaking the shell.

On Arch or CachyOS, clone the repo and run:

```bash
cd selene && ./install.sh
```

The installer reports what's missing and offers to install it, wires the config into `~/.config`
while backing up anything it would replace, rewrites the repo's machine-specific paths to yours, and asks
about your monitor layout. You can run it again safely.

If you'd rather do it by hand, [docs/INSTALL.md](docs/INSTALL.md) lists every step the script
automates.

### Updating

```bash
git pull && ./install.sh
```

The installer is safe to re-run: it reports new dependencies, re-wires anything that moved,
and offers the optional builds (like the hyprimate window-effects plugin). Then log out and back
in so Hyprland reloads its config and plugins. **If you use a custom palette**, re-apply it
once in Vision (`Super+G`) afterwards — new releases can add generated art, and the re-apply
rebuilds your themed copies. Details and a manual checklist in
[docs/INSTALL.md](docs/INSTALL.md#updating).

---

## Documentation

- [docs/INSTALL.md](docs/INSTALL.md): dependencies, setup, machine-specific edits
- [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md): palettes, decor packs, translations, sounds, images
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): how it's built
- [docs/EXTENDING.md](docs/EXTENDING.md): add a surface, widget, shader or language

## Language

English by default, French built in. Switch `uiLocale` in Settings. To translate, copy
`strings/fr.json` to `~/.config/selene/lexicon.<code>.json` and translate the values.

## License

GPL-3.0 (see [LICENSE](LICENSE)). The bundled cursor theme in
`config/quickshell-selene/assets/cursors/` derives from volantes-cursors and stays GPL-2.0, with
its own LICENSE and AUTHORS files next to it. The window effects run on
[hyprimate](https://github.com/JustinBacher/hyprimate) (Apache-2.0), which the build script
fetches; the patches in `config/quickshell-selene/scripts/hyprimate-patches/` modify it and
are under its Apache-2.0 license.
