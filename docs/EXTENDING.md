# Extending Selene — cookbooks

## Without touching Selene: extensions, chips and commands

**An extension** is a folder with one file, `~/.config/selene/extensions/<name>/Extension.qml`, turned on in
Settings, Orbit. Start from [extension-example/dice](extension-example/dice/Extension.qml), which uses everything:

| In your `QtObject` | What it does |
|---|---|
| `required property var selene` | given to you: `gold crystal rose text muted panel font serif motion language`, `exec([…])`, `notify(title, text)`, `openDisc(name)`, `closeDisc()` |
| `property Component chip` | shown in the bar, at most 220 × 20 |
| `function search(q)` and `function run(item)` | launcher results `[{title, subtitle, icon}]`; called at each key, so be quick |
| `property Component disc`, `property string title` | a disc, 380 × 340 inside; `qs ipc -c selene call extension open <name>` |

A mistake is shown under its switch in Settings. An extension that takes Selene down while starting stays off next time.
It runs with all your rights: read it before turning it on. After editing one, restart with `scripts/selene-reload.sh`.

**A chip from a script:** `qs ipc -c selene call chip set backup cloud_sync "3 files" gold`, then `chip clear backup`.
The icon is a Material Symbols name or codepoint; the colour a theme colour or `#rrggbb`.

**A command on an event:** Settings, Orbit. It is given `SELENE_EVENT` and `SELENE_VALUE`.

## Add a carousel surface

1. **Create** `overlays/MySurface.qml` — copy the skeleton of a small one
   (`Meteore.qml` is a good template). You need:
   - `PanelWindow` on the Overlay layer, `visible: false`, exclusive keyboard focus
     while open.
   - `IpcHandler { target: "mysurface"; function toggle(): void { root.toggle() } }`
   - The **open/close trio** (mandatory — see ARCHITECTURE.md):
     `open()` stops closeAnim + resets eclipseGlow + `ModalState.requestOpen("mysurface")`;
     `close()` guards `closeAnim.running`, stops the open anim, `released()`;
     `toggle()` treats mid-eclipse as closed.
   - A `Connections` on ModalState that closes you when `active` becomes another name.
   - Disc-family choreography: `prog` (0..1) summon/eclipse + `eclipseGlow` flash.
   - Ambience (optional): `Binding { target: ModalState; property: "parX"; value: …; when: root.visible && Motion.on }`.
2. **Register** in `overlays/qmldir` (and any other qmldir you import it from —
   there are three: root, `bar/`, `overlays/`).
3. **Instantiate** it in `shell.qml` (eager — the IpcHandler must exist for IPC).
4. **Add to the carousel**: append `{ name: "mysurface", label: Config.t("carousel.mysurface"), a: Theme.X, b: Theme.Y }`
   to `CarouselManager.surfaces` — the `a/b` colors are the nebula tint signature.
   Add the label key to `strings/fr.json` + the en lexicon.
5. **Keybind** (optional): add to hyprland.lua → `exec qs ipc -c selene call mysurface toggle`;
   `parse-binds.py` picks it up for the shortcuts visualizer.
6. **Restart** with `scripts/selene-reload.sh` (qmldir changes are never hot-reloaded).
7. Test: `qs ipc -c selene call mysurface toggle`, then Ctrl+◂/▸ from it.

## Add a bar widget

1. Create `bar/MyWidget.qml`; register in `bar/qmldir`.
2. Mount it in `Bar.qml`'s row; gate visibility on a new `Config.barMyWidget` flag
   (add the flag to Config.qml defaults + a toggle in SeleneControl's bar chapter).
3. Loops/animators must be gated on `Config.animations`/`Motion.on` and quiet in
   `Effects.gamesActive`. Click actions that open surfaces go through
   `timeout 3 qs ipc -c selene call <target> toggle`.

## Add or modify a shader

1. Edit/create `shaders/x.frag` (`#version 440`, std140 block; new uniforms at the
   block END; matching property names on the ShaderEffect).
2. Bake: `/usr/lib/qt6/bin/qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O x.frag -o x.frag.qsb`
3. Respect the animation invariants in MODULES/shaders.md (phase clock, spatial
   tints, no event-tied decaying warps).
   - **Loops that never stop use `SlowPhase`**, not `loops: Animation.Infinite`: that redraws its whole
     window at the monitor's refresh rate for as long as it runs. Opens, hovers and flares keep real animations.
   - **An item in a closed panel still has `visible: true`.** Gate on the panel's own `root.visible`, or in a
     shared piece on `Window.window.visible`. And a bare `visible` inside an animation is not the item
     it sits in; use an id. `scripts/selene-check.sh` fails when the shell costs too much at rest.
4. `scripts/selene-reload.sh`.

## Add a decor pack

A folder of PNG slots under `assets/decor/<pack>/` (or the user dir):
`disc-frame`, `rune-ring`, `divider`, `moon-cradle`, optional `sky`. Select via Config (`decorPack`) /
SeleneControl ▸ Surfaces. `Config.decorUrl(slot)` resolves slots; missing slots
degrade gracefully. Give images sane sizes — they're decoded at display size by
the Decor components.

## Add a sound

Drop `name.wav` in `~/.config/selene/sounds/` (overrides bundled `assets/sounds/`).
Play with `Sounds.play("name")` — pw-play, rate-limited.

## Add an i18n string

Add the key to `strings/fr.json` and the English lexicon
(`config/selene/lexicon.en.json`); use `Config.t("my.key")` in QML. User overrides
live in `~/.config/selene/lexicon.<lang>.json`.

## Golden rules

- Surfaces are **eager**, IPC handlers must always exist — no Loaders around
  IPC-bearing windows.
- Every animated open/close uses the trio contract; windows stay visible while
  the close animation plays.
- Long-running processes: lifecycle-gate with `running:` bindings; loops must die
  on tool failure; curl always has `--max-time`.
- New consumers of `ModalState.parX/parY/pulse` must hold values through
  `CarouselManager.transitioning` (Binding handoff bounces through 0).
- Images: set `sourceSize` at (near) display size; avoid `cache: true` on
  session-scoped full-screen images.
- After changing qmldirs or shaders: full `selene-reload.sh`, never hot reload.
