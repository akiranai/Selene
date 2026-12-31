# shaders/: what each one draws

Shaders for Qt: GLSL (`#version 440`) with one block of values, baked to a `.qsb` file that a `ShaderEffect` in QML loads.
Every file says at its top what it draws.

## After a change: bake it

```bash
cd config/quickshell-selene/shaders
/usr/lib/qt6/bin/qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o x.frag.qsb x.frag
```

Then restart the shell (`scripts/selene-reload.sh`): a baked file is only read at the start. Three have a rule of their own:

- `lock-tree.glsl` is the night of the lock screen and is baked twice: as `lock-tree.frag`, and as `lock-tree-light.frag` for battery and
  "Lighter scenes", with less than half the work and nearly the same picture. After a change bake both.
- `night-pieces.glsl` goes behind the functions of `moon-gate.frag`: `scripts/night-kit.sh bake`.
- `trail-path.glsl` and `trail-twig.glsl` are shared by several trails: bake all that include them.

Every value in the block (after `qt_Matrix` and `qt_Opacity`) is filled by the property of the same name in the `ShaderEffect`. Put new
values at the end of the block. A `.vert` and its `.frag` need the very same block. `scripts/check-shaders.py` tells when a file was
not baked again, when two halves differ, and when a value is asked for that nobody gives (it would silently be 0).

## The bar

| Shader | Drawn by | |
|---|---|---|
| `bar-twig` | `Bar.qml`, `Journal.qml` | The blossoming twig; `flash`: news runs along it as light. Pieces: `scripts/build-bar-twig.py` |
| `bar-silver` | `Bar.qml` | Tray icons in silver; `own` 1: pointed at, in their own colours. A red mark in a right corner stays red |
| `bar-sheen` | `BarBackdrop.qml` | Faint northern light in the strip |
| `bar-pane`, `bar-pane-twig` | `BarPanes.qml` | One pane of glass (it flows round the moon), and the twig that grows out of its rim. Pieces: `scripts/build-bar-pane.py` |
| `lake-moon` | `MoonWidget.qml` | Tonight's moon, wherever there is one. `bezel`: 0 free, 1 in its ring, 2 on a small dial. The ground: `assets/painted/moon-relief.png` |
| `level-moon` | `LevelMoon.qml` | The same moon as a level |

## The menus

| Shader | Drawn by | |
|---|---|---|
| `menu-lake` | `MenuLake.qml` | The lake from above |
| `moon-wings` | `MoonWings.qml` | Butterflies of light over it |
| `dial-face` | `DialFace.qml` | The clock. Its wheels are pictures of their relief (`scripts/build-clockwork.py`), lit here |
| `disc-veil` | `DiscVeil.qml` | The first opening of a day: the shadow of an eclipse moves off |
| `moon-dust` | `DiscCrown.qml` | Silver dust round the moon in the middle |
| `house-moon` | `HouseMoon.qml` | The round glass of an icon |
| `dial-twig`, `dial-bloom` | `TwigLine.qml` | A level: the wood, and its blossoms with what drifts about them (all in one mesh). Pieces: `scripts/build-dial-twig.py`, `scripts/build-dial-blossom.py` |
| `panel-rim` | `PanelFrame.qml` | The frame of a window: the band of the clock made narrow |
| `sheet` | `Sheet.qml` | How a window opens and closes |
| `engrave-tint` | `Engraved.qml` | Gold pieces in the accent of the palette |
| `vision-light`, `vision-star` | `VisionNight.qml` | A palette as a light on the water, a colour as a star |
| `cosmic-backdrop` | `CosmicBackdrop.qml` | The nebula. `iTime` is time that QML has already multiplied by the speed; `sweep` the seconds of the comet between two menus. `cometWipe()` and `carouselComet()` have to stay alike: the colours follow the comet |
| `aurora`, `sky-grade` | `AuroraLayer.qml`, `SpaceBackdrop.qml` | Northern light over the nebula; your own picture in the colours of the hour |
| `carousel-anchor` | `CarouselTransition.qml` | The light in the middle of a change (nebula only) |

## Window switcher and screensaver

| Shader | Drawn by | |
|---|---|---|
| `arcanum-sky`, `painted-sea`, `mist`, `dark-world` | `ArcanumSwitcher.qml`, `IdleSky.qml` | The scene: stars and rings of dust, the sea of clouds, mist, the dark globes |
| `cloud-heart`, `light-rings`, `comet` | `ArcanumSwitcher.qml` | The well of light in the clouds, the wave when a card is chosen, the comets of the long opening |
| `card-birth` | `ArcanumSwitcher.qml` | A card comes as gathering light and goes as dust |
| `card-fire`, `frame-tint`, `glow-tint`, `painted-water` | `ArcanumSwitcher.qml`, `IdleCards.qml` | The fire round a card, its frame, its glow, the water behind its glass |
| `card-life` | the same, `PowerMenu.qml`, `WorkspaceOverview.qml`, `DiscSurge.qml` | A burning rim for any shape: `rimTex` its rim, `maskTex` its inside. `boost` how strong, `surge` one wave round it, `seed` so that no two burn alike |
| `idle-card`, `idle-pane`, `idle-orbits`, `idle-luna` | `IdleCards.qml` | A window turns into a card, its picture behind the glass, the two orbits, the moon |

## Notifications

| Shader | Drawn by | |
|---|---|---|
| `note-time` | `NoteTime.qml` | The time a card still stays, as light round its seat |
| `note-branch`, `note-night`, `note-glow`, `soft-ends` | `Journal.qml` | The branch, the night behind the list, the chosen message, the soft ends of the list. Pieces: `scripts/build-note-branch.py` |
| `note-bloom`, `note-light` | `NoteBlooms.qml`, `NoteBloom.qml` | The blossoms on the branch, a small round light |

## Wallpaper

| Shader | Drawn by | |
|---|---|---|
| `moon-gate`, `moon-gate-air` | `PaintedLake.qml` | Moon gate, open lake and the lake of Vision. `moon-gate-air` holds what is soft and slow (mist, clouds, northern light) and is drawn small, which saves two thirds of the work. The clouds are placed in both files: change `bank()` and `past()` together |
| `moonrise`, `wallpaper-change` | `Moonrise.qml` | A new wallpaper: as a rising moon; `kind` 0 with northern light, 1 as stardust, 2 behind a comet |
| `night-pieces` | `scripts/night-kit.sh` | Single pieces of the lake for other programs |

## Lock screen

| Shader | Drawn by | |
|---|---|---|
| `lock-tree`, `lock-picture` | `PaintedNight.qml` | The tree over the lake; your own picture. `dawn` swells at the right password, `open` parts the scene from the moon outwards |
| `lock-wood`, `lock-hollow`, `lock-blossom`, `lock-grow` | `LockLogin.qml` | The twigs of the wreath, its shade, a blossom for each letter, and how they grow. The workspaces in the bar (`BarBloom.qml`) are the same blossom |
| `lock-slip` | `LockSlips.qml`, `LockLayout.qml` | A paper slip: a day of the forecast with its moon, or the tag of the keyboard layout |
| `lock-swarm`, `lock-heron` | `LockLife.qml` | Fireflies, the heron before the moon |
| `sleeper-mirror`, `farewell` | `LockContent.qml`, `LockFarewell.qml` | The sleeper mirrored in the water; everything turning to light when it opens |

## The pointer

| Shader | Drawn by | |
|---|---|---|
| `trail-veil` | `trails/Veil.qml` | The northern light: 128 points of its lower edge, and rays that stand on it |
| `trail-twig`, `trail-bloom`, `trail-petal`, `trail-fly`, `trail-dust` | the other files in `trails/` | Twig, blossoms, petals, fireflies, dust. The way of the pointer comes as points (`trails/pack.js`) and becomes a curve in `trail-path.glsl` |
| `trail-flow`, `trail-smoke`, `trail-mist` | `trails/Mist.qml` | One step of the air, one step of the mist in it, and how it is seen |
| `click-ring`, `click-spark` | `trails/Touch.qml`, `trails/Sparks.qml` | A ring as on still water; a grain of star dust |

What moves in a shader follows the rules in [ARCHITECTURE](../ARCHITECTURE.md#the-scene-behind-the-menus).
