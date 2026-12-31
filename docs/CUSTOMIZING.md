# Making it yours

Most of it is in Settings (`Super+,`). This page is about what lies beside that window: files of your own.

## Colours

Vision (`Super+G`) changes the 16 colours below; Settings, Appearance also makes a palette from a picture or from a `.gpl` or base16 file.

| Name | Default | Where |
|---|---|---|
| `void` | `#060818` | deepest background, abyss |
| `midnight` | `#0c1230` | base panel surfaces |
| `indigo` | `#141d44` | raised surfaces / cards |
| `nebula` | `#3a2f6e` | cloud-sea, soft fills |
| `astral` | `#5a4a9c` | nebula glow, secondary accent |
| `magenta` | `#9d5bd2` | aurora pop |
| `crystal` | `#5b8fe6` | locked-card blue |
| `cyan` | `#8fd0ff` | energy glow, comet body |
| `starlight` | `#bfe3ff` | star / edge highlights |
| `gold` | `#e2b96a` | frames, rune rings, active accent |
| `deepgold` | `#b8923f` | gold shadow / gradient end |
| `moonstone` | `#f5ede4` | primary text, moon face |
| `rose` | `#d4899a` | alerts, urgent |
| `teal` | `#6abfbf` | ok / healthy data |
| `aurora` | `#7fdcb0` | rare success |
| *(accent)* | `= gold` | the single "active" colour used across the shell |

### Other programs

Every change of colours also reaches these (`scripts/apply-palette.sh`):

| Program | File | From when |
|---|---|---|
| Hyprland: window borders and shadow | | at once |
| Mouse pointer | `~/.local/share/icons/Selene-cursors/` | at once |
| kitty | `~/.config/kitty/selene-colors.conf` | at once |
| Zed | `~/.config/zed/themes/selene.json` | at once, when that theme is chosen |
| btop | `~/.config/btop/themes/selene.theme` | at once; chosen by itself while btop is on "Default" |
| Luciole | `~/.config/luciole/colors.toml`, only if you have none | at once |
| Japanese input | `~/.local/share/fcitx5/themes/selene`, only if you have no `classicui.conf` | at once |
| GTK 3 and 4 | a marked block in `gtk.css` | when the program starts |
| Qt 6 | `~/.config/qt6ct/colors/Selene.conf` | when the program starts. Chosen by itself only if qt6ct has no colours yet; else once `SELENE_QT=1 scripts/apply-palette.sh` |
| mpv, imv | their main file, only if you have none | when the program starts |
| OBS | `~/.config/obs-studio/themes/Yami_Selene.ovt` | choose *Yami, style Selene* once |
| Starship, wofi, fuzzel | `~/.config/selene/apps/` | once you point them there: `source ~/.config/selene/apps/prompt.zsh` before `starship init`; `@import url("../selene/apps/wofi.css");` in wofi's style; `include=~/.config/selene/apps/fuzzel.ini` in fuzzel's |

These files are written anew each time, so do not edit them by hand.

### Skins of your own

Skins for Zen, Discord, Telegram, Steam and others have repositories of their own. Whoever writes one can follow Selene's colours: read, and
watch, one of these two. They are replaced in one step, so nobody ever reads half a file; watch the folder or the name, not the open file.

| File | |
|---|---|
| `~/.config/selene/palette.json` | `{ "version": 1, "accent": "#rrggbb", "tokens": { "void": "#rrggbb", … } }` |
| `~/.config/selene/palette.css` | `:root { --selene-void: #rrggbb; … --selene-accent: #rrggbb; }` |

Besides the colours of the table they hold `muted` (quiet words) and `lavender` (borders, links). If their form ever has to change, so does `version`.

## Pictures

| What | Where |
|---|---|
| Wallpapers | `~/Pictures/Wallpapers/Selene/`, one for each screen in Settings, Wallpaper. Also there: the wallpapers Selene paints itself, and those of Wallpaper Engine |
| Look of the menus | Settings, Menus: the painted lake with its clock, or the nebula with its rings |
| Sky of the menus, the window switcher and the lock screen | Settings, Menus, *Your pictures as sky*. Seen in place of the nebula; GIFs move |
| Behind the lock screen | Settings, Lock and sleep: the tree by the lake with its season, weather and fireflies, your own picture, or the nebula |
| Above the password | Settings, Lock and sleep, *Picture in the middle*: a GIF or PNG |
| Your portrait | `~/.face` |

## Ornaments

A folder of PNGs. Any of the four is enough, Selene draws what is missing:

```
~/.config/selene/decor/<name>/
    disc-frame.png   rune-ring.png   moon-cradle.png   sky.png
```

Then choose it in Settings, Menus, *Ornaments*.

## Sounds

Switch them on in Settings, Motion and sound. A `.wav` of the same name in `~/.config/selene/sounds/` takes the place of Selene's:
`open`, `change`, `close`, `message`, `urgent`, `reminder`, `saved`, `lock`, `unlock`, `wrong`, and `tick-0` to `tick-10` for the volume
(or one `tick.wav` for all of them).

## Screens

Settings, Screens arranges, scales, turns, copies and switches them off, and says which is the main one (workspaces 1 to 10, games).
A layout is kept for each set of screens you plug in, in `~/.config/selene/screens.json`, and wins over the blocks in `hyprland.lua`. To go
back to those, delete `screens.json` and `screens.lua`.

## Keyboard layouts and Japanese

`kb_layout` in `hyprland.lua` lists your layouts, for example `"be,us"`. `Super+Alt+Space`, or a click on the sign in the bar, goes through
them and then to **日本語**, Japanese typed with Mozc (`fcitx5`, `fcitx5-mozc`). After changing `kb_layout`:

```sh
~/.config/hypr/scripts/keyboard-layout.sh --setup
```

In Japanese type romaji, `Space` converts and `Enter` takes it. On the lock screen the key leaves Japanese out, because a password is typed key
by key. Discord and other Electron programs need `--enable-wayland-ime` before they accept it.

The layout itself belongs to Hyprland, so it works everywhere, also in games. fcitx5 would mix up keys if its layout were another one, so
`--setup` gives it one group for each of yours, and the key switches both. It also clears fcitx5's own shortcuts, which would take
`Super+Space` and `Ctrl+Space` away.

## Words and languages

English and French are there (Settings, Appearance, *Language*). For another one:

```bash
cp ~/.config/selene/lexicon.en.json ~/.config/selene/lexicon.de.json
```

Translate what stands on the right, then choose it in Settings like the others. What is missing appears in French.

Want to change more than files? [EXTENDING](EXTENDING.md).
