# Architecture

How Selene is put together, for those who want to change it. What the single files do is in the pages of [MODULES](README.md#the-parts).

## Big picture

```
Hyprland (compositor)
 │  tells: windows, workspaces, screens                 is told: hyprctl
 ▼
quickshell -c selene: one process, started by scripts/selene-run.sh
 ├─ shell.qml     first what one sees: wallpaper, bar, notifications
 ├─ Later.qml     half a second later what waits for a call: menus, window switcher,
 │                small windows, lock, screensaver, the trail of the pointer
 └─ singletons    the state, one owner for each thing
```

Quickshell shows windows written in QML (Qt 6) in the layers of Wayland. The paintings are kept in grey; shaders (GLSL)
colour them, light them and move them. The helpers are bash and Python.

- **New windows go into `Later.qml`.** A thread of its own reads that file while the bar is being built.
- **Every window is there from the start and hidden until it is called.** `qs ipc call` only finds a handler that exists,
  so no `Loader` round a window that has one. What is heavy inside a window may well sit in a `Loader`.

## Layers

| From below | What lies there |
|---|---|
| Background | wallpapers that are pictures (awww) or Wallpaper Engine scenes |
| Bottom | the wallpapers Selene paints itself (`PaintedWallpapers`); `Moonrise` while the wallpaper changes |
| Top | `BarBackdrop`, `Bar`, what opens below the bar, `OSD`, notifications (one layer higher while a menu or a fullscreen window is open) |
| Overlay | `CosmicBackdropWindow`, the scene behind the menus; on it the menus, the window switcher, the small windows, the screensaver; above all the trail of the pointer (a rule in `hyprland.lua`) |
| Session lock | `LockScreen`. Nothing else can lie over it |

## One menu at a time

`ModalState.active` is the name of the open menu. A menu calls `requestOpen(name)` when it opens and `released(name)` when
it closes, and it closes itself when another name stands there. So two windows never fight for the keyboard. From inside the
shell one opens a menu with `ModalState.call(name)`. The sounds of opening, changing and closing are played here as well.

The open menu also tells the scene behind it a few things: where the pointer is (`parX`, `parY`), how loud the music is
(`pulse`), how far the launcher's night has fallen (`nightfall`), and where something was chosen (`touched`, a ring runs over
the water from there).

**A trap:** when one menu takes over from another, `parX`, `parY` and `pulse` drop to 0 for a moment. Whoever reads them keeps
the last values as long as `CarouselManager.transitioning` is true (`CosmicBackdropWindow` shows how). Otherwise the whole
scene jumps at every change.

## From one menu to the next

`CarouselManager` knows the nine menus, their order and their colours: launcher, calendar, console, spaces, power, astrolabe,
sky chart, weather, settings. `Ctrl+◂` and `Ctrl+▸` go round, and so does `qs ipc -c selene call carousel next`.

They share one clock. Both menus draw the very same one (`Dial`), each in its own window, so it stays where it is while the
things on it turn by one hour (`DiscVeil`) and the little moon walks on. One can press again before the next menu is there,
go back, or close in the middle: everything continues from what is seen at that moment.

With the look "nebula" (Settings, Menus) there is no common clock. The menus fade into each other, and a comet wipes the new
colours over the sky.

## The scene behind the menus

`CosmicBackdropWindow` is one window for all menus and lets every click through. It holds the lake seen from above
(`MenuLake`) or the nebula (`SpaceBackdrop`), each in the light of the menu's hour (`SkyHours`). It stays while the menus
change, so the scene never starts again.

Learned the hard way about things that move by themselves:

1. **Add up the time in QML** (`time += passed * speed`). A shader that multiplies the time by a speed jumps as soon as the speed changes.
2. **New colours come from somewhere**: as light from the moon (`LightTurn`), or behind the comet. If everything changes
   colour at once, it looks as if the scene had started again.
3. **What was pushed aside does not slide back.** That looks like a new start too.
4. **What never ends moves in steps** (`SlowPhase` on the bar, `StepOnly` on wallpaper and screensaver). `loops: Animation.Infinite`
   draws the whole window again at the full rate of the screen, for as long as it runs.
5. **A scene that costs much goes into `Lighter { }`**, for small graphics chips.

## Opening and closing

Every menu has these three:

```qml
function open()   { closeAnim.stop(); ModalState.requestOpen("x"); visible = true; openAnim.restart() }
function close()  { if (closeAnim.running) return; openAnim.stop(); ModalState.released("x"); closeAnim.start() }
function toggle() { (visible && !closeAnim.running) ? close() : open() }      // called back while it closes
```

`closeAnim` sets `visible = false` at its end. Tie `visible` to "is open", and the window is gone before it has closed.
The small windows get their opening and closing from `Sheet`.

## Programs it starts

- As long as they are needed: `cursor-poll.py` (a trail is on), cava (music plays: for the moon in the bar, and with more bands for the console while it is open), `telemetry.sh` (the astrolabe is open).
- Now and then: weather, northern lights and satellites with `curl --max-time 8`.
- For one moment: `pw-play`, `apply-palette.sh`, `parse-binds.py`, `icon-resolve.py`, `cliphist`, `grim`.

What calls back into the shell does it with `timeout 3 qs ipc …`, so that nothing hangs while the shell restarts.
`qs ipc -c selene show` lists everything that can be called.

## Settings, words, colours

- `~/.config/selene/selene.json` holds every setting. `Config.qml` watches the file, so a change counts at once.
- Words: `Config.t("some.key")`, French in `strings/fr.json`, English in `config/selene/lexicon.en.json`. A new key goes into both.
- Colours: `Theme.qml` holds the palette, `Painted.qml` works out the colours of the paintings from it, and
  `scripts/apply-palette.sh` passes it on to other programs. `Lunaison.qml` lets the accent follow the moon, if one likes.

## After a change

Restart with `scripts/selene-reload.sh` (Super+Ctrl+R). When Quickshell reloads by itself in the middle of an animation it can
crash, and then two bars may stand there. Write a new type into each `qmldir` it is used from: there is one in the main folder and
one each in `bar`, `overlays`, `overlays/settings` and `overlays/trails`. `scripts/selene-check.sh` runs all tests.
