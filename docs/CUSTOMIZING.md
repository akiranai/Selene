# Customizing Selene

Everything you can change without touching QML — palettes, decor, translations, sounds, and the
images Selene doesn't generate. Runtime settings live in Settings (`Super+,`); this page covers what
lies outside that dialog.

---

## Palette tokens

Vision (`Super+G`) edits **16 tokens** — the accent plus 15 named colours. Names, defaults, and what
each drives:

| Token | Default | Where it shows |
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

Edit them live in Vision, or **import** a `.gpl` / base16 file, or **generate** a palette from your
wallpaper (buttons in the Appearance chapter). Saved palettes persist in `selene.json`. Committing a
palette also cascades it to external apps and regenerates the themed art (below).

### What a committed palette re-themes outside the shell

`scripts/apply-palette.sh` runs on every commit and rewrites:

| App | Output | When it applies |
|---|---|---|
| kitty | `~/.config/kitty/selene-colors.conf` | **live** (SIGUSR1) |
| Zed | `~/.config/zed/themes/selene.json` | **live** (hot-reload when active) |
| GTK 3 / 4 | `gtk.css` marker block | on next GTK-app launch |
| cursor theme | `~/.local/share/icons/Selene-cursors/` | **live** (`hyprctl setcursor`) — follows the palette's gold/midnight unless overridden in Settings ▸ Cursor ▸ Pointer |
| Hyprland window borders + shadow | `hyprctl eval "hl.config({ … })"` | **live** (the comet gradient re-themes border and shadow; reverts on `hyprctl reload`, re-pushed next apply) |

These files are **generated — don't hand-edit them.** To change the mapping, edit the templates in
`scripts/templates/` (`zed-theme.json`); the literal default-hex values in a template are what
`recolor` swaps for the active palette.

### Colour hand-off for app skins

Selene no longer writes any app's own theme files. App skins (Zen, Discord, Telegram, Steam…) live
in their own repos with their own install scripts. A skin that wants to follow Selene's live colours
reads, and may watch, these two files, which `apply-palette.sh` rewrites on every palette commit:

| File | Shape |
|---|---|
| `~/.config/selene/palette.json` | `{ "version": 1, "accent": "#rrggbb", "tokens": { "void": "#rrggbb", … } }` |
| `~/.config/selene/palette.css` | `:root { --selene-void: #rrggbb; … --selene-accent: #rrggbb; }` |

Both carry the 15 tokens in the table above plus `accent`. They are replaced atomically (written to a
temp file, then renamed), so a watcher never reads half a file. Watch the directory, or the file by
name, rather than an open file handle. New fields may be added under the same `version`; a breaking
change bumps it.

---

## Regenerating the art

Palette-aware art rebuilds automatically on commit into `~/.config/selene/themed-assets/`. To rebuild
the **bundled** (default-palette) art after editing a builder or the shared `artkit.py`:

```bash
cd ~/.config/quickshell/selene/scripts
python3 build-ui-assets.py        # assets/ui  — seats, frames, gems, guides
python3 build-decor-assets.py     # assets/decor/selene — rings, filigree, sky
python3 build-switcher-assets.py  # assets/switcher — crystal cards, clouds, sky
```

Layered source art (`.ora`, editable in Krita/GIMP) is written alongside into `art/ora/`.
The builders reproduce the shipped pixels exactly with the default palette.

---

## Decor packs

Ornaments (disc frames, corner filigree, dividers, moon cradle) come from a **decor pack** — a folder
of PNGs. Selene ships one (`selene`). To add your own:

```
~/.config/selene/decor/<your-pack>/
    disc-frame.png   corner-filigree.png   divider.png   moon-cradle.png   rune-ring.png   sky.png
```

Any subset works — missing pieces fall back to Selene's procedural drawing. Pick the pack in
Settings → Appearance. Scan order (last wins): bundled → your `~/.config/selene/decor/<pack>/` →
palette-themed copies. A pack set to *(none)* uses pure procedural ornaments.

---

## Swapping the hand-made images

These aren't generated — replace the files directly:

| What | Where | Notes |
|---|---|---|
| Wallpapers | `~/Pictures/Wallpapers/Selene/` | or set per-monitor in Settings → Wallpapers; `we:<id>` = a Wallpaper Engine live wallpaper (per-monitor fps/scale/audio+volume, pointer-interaction/parallax/particles toggles, fullscreen-pause mode, and a per-scene *Wallpaper properties* editor driven by the scene's own knobs) |
| Surfaces sky | Settings → Surfaces → *Custom skies* (Browse or path) | backdrop behind every menu, lock & screensaver; **overrides** the generated `decor/selene/sky.png`; empty = generated. Stored as `discSky`. |
| Switcher sky | Settings → Surfaces → *Custom skies* | Alt-Tab panorama; overrides the generated `switcher/switcher-sky.png`; empty = generated. Stored as `switcherSky`. |
| Lock-screen chibi | set `lockChibi` in Settings (abs path to a GIF/PNG) | GIFs are exploded to frames automatically; empty = breathing moon |
| Avatar | `~/.face` | shown on the lock screen / dashboard |
| Moon face | `assets/moon-surface.png` | a greyscale albedo map; the shader tints/shades it live to the palette |

The sky pickers (surfaces / switcher / lock) set an absolute-path override that beats the
generated/themed/bundled sky (so your image survives palette changes); the ✕ resets to the
generated default. The **lock sky** is optional — empty, the lock screen & screensaver follow the
surfaces sky. Each sky also has a **tint layer** (colour + opacity) to darken/recolour a bright
image, and a **blur** slider to soften busy photos. Extras: picking an image auto-suggests a
darkening tint from its brightness (needs imagemagick); **GIFs** animate; thumbnails of your
wallpaper folder + a "current wallpaper" chip give one-click sources; a **Living sky** toggle adds
slow breathing + pointer parallax; and the *Nebula over the sky* slider (Fond cosmique) controls
how strongly the procedural clouds/stars composite over your image.

---

## Custom sounds

The five UI chimes (`summon`, `eclipse`, `toast`, `unlock`, `tick`) are generated by
`scripts/build-sounds.py`. To override any of them, drop a same-named `.wav` in:

```
~/.config/selene/sounds/summon.wav      (etc.)
```

User files win over the bundled ones. Chimes are opt-in — enable "UI sounds" in Settings and set the
volume there. (Playback needs `pw-play`; without it the toggle is inert.)

---

## Keyboard layouts and Japanese input

`input.kb_layout` in `hyprland.lua` lists your layouts (`"be,us"` ships; use your own codes).
`Super+Alt+Space` (or a click on the bar's keyboard chip) runs `hypr/scripts/keyboard-layout.sh`,
which cycles through them and then **日本語**, Japanese typed with Mozc through fcitx5.

Hyprland owns the actual layout, so it works everywhere, games and the lock screen included.
fcitx5 only adds Japanese. On Hyprland it can't change the compositor's layout and mistranslates
keys when its own layout differs, so it gets one group per layout, with the same names, plus a
`ja` group (first layout + Mozc). The script switches both sides together. After you change
`kb_layout`, rebuild the fcitx5 groups:

```sh
~/.config/hypr/scripts/keyboard-layout.sh --setup
```

In Japanese mode, type in romaji; `Space` converts to kanji and `Enter` commits.
The `--setup` step also clears fcitx5's own hotkeys (they would take `Super+Space` and `Ctrl+Space`
inside text fields). Electron apps such as Discord/Vesktop need
`--enable-wayland-ime` on their command line before they accept Japanese input.

## Translating the UI

Selene resolves every string through `Config.t("namespace.key")`, in this order:
**your override → the built-in French base (`strings/fr.json`) → the raw key.**

To add or change a language:

1. Copy the base: `cp strings/fr.json ~/.config/selene/lexicon.<code>.json` (e.g. `lexicon.de.json`).
2. Translate the values (keep the keys).
3. Set `uiLocale` to `<code>` in Settings (or `selene.json`). Changes hot-reload — no restart.

English is the default UI language — its override (`lexicon.en.json`) ships in `config/selene/`
and `uiLocale` defaults to `en` (set it to `fr` for the built-in French). When you add UI strings
in code, add the key to **both** `strings/fr.json` and `lexicon.en.json` to keep them in parity.

For code-level additions (a new surface, widget, shader, or decor mechanism), see
**[EXTENDING.md](EXTENDING.md)**.
