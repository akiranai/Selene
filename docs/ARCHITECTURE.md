# Selene architecture

## Big picture

```
Hyprland (compositor)
 │  events: Hyprland.rawEvent, toplevels, workspaces      dispatch: hyprctl
 ▼
quickshell (qs -c selene) — one process, shell.qml is the entry, Later.qml the second half
 ├─ per-monitor (Variants over Quickshell.screens)
 │    BarBackdrop → Bar → PointerTrail → IdleScreensaver
 ├─ single-instance windows (eagerly created, visible:false until summoned)
 │    CosmicBackdropWindow (shared nebula) · 9 carousel surfaces · switcher ·
 │    popovers/flyouts/OSD/toasts/journal · vision/clipboard/sigils/prisme ·
 │    LockScreen (Loader → LockContent on engage) · LockPreview
 └─ singletons (state owners — see MODULES/singletons.md)
```

- **Tech**: Quickshell (Wayland layer-shell windows from QML), Qt 6 QML/Quick,
  GLSL fragment shaders baked to `.qsb`, bash/python helper scripts, Hyprland IPC.
- Everything is **eagerly instantiated at startup** (~30 windows). This is deliberate:
  each surface owns its `IpcHandler`, and `qs ipc call <target> …` only works while
  the handler object exists. Lazy `Loader`s would unregister IPC targets.
- The start has **two steps**: `shell.qml` builds what an empty desktop shows (wallpaper, bar) and what
  must never be missing (the receiver of notifications).
  Meanwhile a thread reads `Later.qml` with everything else, and that is built right after, about
  half a second later. New surfaces go into `Later.qml`.

## Wayland layers (bottom → top)

| Layer | Windows |
|---|---|
| Background/Bottom | (wallpaper — outside Selene) |
| Top | BarBackdrop, Bar, **CosmicBackdropWindow** (`selene:backdrop`, click-through) |
| Overlay | carousel surfaces, switcher, launcher, popovers, OSD, toasts, journal, CarouselTransition, screensaver |
| ext-session-lock | LockScreen → LockContent (own window tree; cannot share shell windows) |

## Core contracts

### ModalState — one exclusive surface at a time
`ModalState.qml`. A surface calls `requestOpen(name)` on open and `released(name)` on
close; every surface watches `active` and closes itself when another name lands there.
This prevents two exclusive-keyboard surfaces from deadlocking focus.
Chimes: fresh open (`""→name`) plays *open*, full close (`name→""`) plays *close*;
carousel swaps (name→name) stay silent by construction.

**Ambience channels** (written by the open surface via `Binding { when: visible }`,
read by the backdrop): `parX/parY` (pointer parallax, −1..1), `pulse` (music bass from
the Console's cava feed), `dawn` (unlock counter → bar wake).
⚠ The Binding handoff between surfaces bounces these through 0 at swap time —
`CosmicBackdropWindow` therefore reads **held copies** that freeze during
`CarouselManager.transitioning` and glide on release. Any new consumer of these
channels must do the same or it will jolt on every swap.

### Carousel — 9 sibling surfaces
`CarouselManager.qml` owns the order and signature colors (a/b pair per surface):
launcher, calendar, console, overview, power, astrolabe, skychart, meteore, settings.
Ctrl+◂/▸ (or `qs ipc -c selene call carousel next/prev`) runs `navigate()`:
600ms progress clock → at 32% `doSwap()` IPC-toggles the target (ModalState
mutual-exclusion closes the old) → comet streak + spatial tint wipe on the shared
backdrop → post-flight *settle* clock keeps the seconds clock alive until the
trailing wipe lands.

### The shared cosmic backdrop
One `CosmicBackdropWindow` (Top layer, input-masked) lives across all carousel
surfaces and the switcher: the nebula never restarts between menus.
**Invariants — hold these when touching the backdrop or any animated shader:**
1. **Phase clock**: `iTime` is advanced in QML by `frameTime * driftSpeed`. Never
   multiply accumulated time by a live speed uniform in the shader — any speed
   change would teleport the whole pattern.
2. **Tint changes are spatial**: per-surface palettes wipe across the sky trailing
   the comet (`cometWipe()` + `tintPrimaryFrom/tintAccentFrom`), never a global
   recolor (reads as a reset).
3. **No decaying positional warps tied to swaps**: a fading displacement must
   return the smoke to origin → perceived reset. The carousel comet is a pure
   light streak; only ambient meteors keep gentle wakes.

### Open/close choreography (every animated surface)
Standard trio (applied shell-wide; keep it for new surfaces):
```qml
function open()   { closeAnim.stop(); eclipseGlow = 0; /* …state reset… */ visible = true; openAnim.restart() }
function close()  { if (closeAnim.running) return; openAnim.stop(); ModalState.released("x"); closeAnim.restart() }
function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed
```
`closeAnim` ends with `visible = false` — windows must stay visible while the
close animation plays (a `visible:` binding to open-state alone hard-pops).

## IPC targets

`qs ipc -c selene call <target> <fn>` — handlers live in the surface files:
`launcher` `calendar` `console` `overview` `power` `astrolabe` `skychart` `meteore`
`settings` `switcher` `carousel` (next/prev) `journal` `notifications` `clipboard`
`vision` `sigils` `prisme` `shortcuts` `osd` `lock` `lockpreview` `sleeptimer`
`lunaison` `idle` (enter/exit, from hypridle).

## External processes Selene spawns

Long-lived: the pointer's place (`cursor-poll.py`, up to 144 times a second, only while a trail is on), cava
(console open + playing), `telemetry.sh` (astrolabe open). Periodic: weather/Kp/TLE
curl fetches (all `--max-time 8`), ddcutil/pw probes (Wi-Fi needs none: `NetState` listens to NetworkManager). One-shot: pw-play chimes,
apply-palette.sh, parse-binds.py/rebind.py, cliphist, grim, icon-resolve.py.
Convention: anything calling back into `qs ipc` is wrapped in `timeout 3`.

## i18n & theming

- Strings: `Config.t(key)` → `strings/fr.json` (+ user lexicon overrides in
  `~/.config/selene/`). Add keys to both the bundled file and the lexicon docs.
- Palette: `Theme.qml` tokens (gold, crystal, rose, aurora, …) with 420ms global
  crossfade; moon-phase auto-accent via `Lunaison.qml`; cascade to external apps
  via `scripts/apply-palette.sh`.
- Decor packs: PNG slots resolved by `Config.decorUrl(slot)` (see EXTENDING.md).

## Config & hot reload

`~/.config/selene/selene.json` is the single user config, watched by a `FileView`
in `Config.qml` (hot-reloads). `SeleneControl` (settings surface) writes it.
QML changes need `scripts/selene-reload.sh` — Quickshell's hot reload can segfault
mid-animation and race its crash handler (two bars); the script serializes
kill → wait → single launch → verify. qmldir changes are never hot-reloaded.
There are **three qmldirs** (root, `bar/`, `overlays/`) — register new shared
types in every qmldir they're used from.
