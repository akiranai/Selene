# shaders/ — GLSL fragment shaders

Qt RHI shaders: written as Vulkan-style GLSL (`#version 440`, std140 uniform
block), baked to `.qsb` bundles that the QML `ShaderEffect`s load.

## Build (required after ANY edit of a .frag or .vert)

```bash
/usr/lib/qt6/bin/qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O <name>.frag -o <name>.frag.qsb
```
`lock-tree.glsl` is the night of the lock screen and is baked twice: `lock-tree.frag` as it was painted, `lock-tree-light.frag`
(`LIGHT 1`) for battery and "Lighter scenes", with less than half the work and nearly the same picture. After a change bake both.

Then restart the shell (`scripts/selene-reload.sh`) — qsb bundles are not hot-reloaded.

QML ↔ shader plumbing: every member of the uniform block (after `qt_Matrix` /
`qt_Opacity`) is auto-bound by name to a property of the ShaderEffect.
Append new uniforms at the END of the block. A `.vert` and the `.frag` it goes with need the very same block.
`scripts/check-shaders.py` tells when one was not baked again, when the two halves differ, and when a ShaderEffect does not give
a value its shader asks for (it would silently be 0).

## Inventory

| Shader | Used by | Key uniforms |
|---|---|---|
| `cosmic-backdrop.frag` | `CosmicBackdrop.qml` (shared backdrop, lock, screensaver, shortcuts) | `iTime` (PHASE seconds — already drift-scaled by the QML clock), `tintPrimary/Accent` + `tintPrimaryFrom/AccentFrom` (spatial wipe), `intensity`, `driftSpeed` (gates only), `starAmount`, `seed`, `sweep/sweepDir/sweepSeed/sweepFlight` (carousel comet, SECONDS), `skyOffset`, `pulse`, `overlayMode` |
| `lake-moon.frag` | `MoonWidget.qml` (bar, clocks, calendar, lock) | `phase`, `bezel` (0 free, 1 in its ring, 2 on a small dial), `glow`, `lamp` (music), `flash` (news), palette colours; ground from `assets/painted/moon-relief.png` |
| `level-moon.frag` | `LevelMoon.qml` (small moon on the sliders) | same ground and colours, lit up to the level |
| `moon-dust.vert/.frag` | `DiscCrown.qml` (silver dust round the moon in the middle of a clock) | `way` (radius of its ring), `there` 0→1 while the menu opens, `phase` (dust leaves the bright side), `time` = `Motion.clockTime` |
| `dial-twig.vert/.frag` | `TwigLine.qml` (the wood of a level) | `way`, `from` (where it begins), `row` (which twig), `grown`, `v` (level), `lit` (0 = muted), `rim` (the ring or edge it comes out from behind), `curl` (how its root bends); picture from `scripts/build-dial-twig.py`, which lays the painted twigs of the lock screen on a line |
| `dial-bloom.vert/.frag` | `TwigLine.qml` (its blossoms and what drifts about them) | every blossom is a square of one `GridMesh`: place and size in `b0`…`b9`, the moment it opened (below 0: closed) in `e0`…`e2`; `warm` (the hand is on it), `seat` (how far off the line the wood is there), `drift` (0: no gold dust, no petals) |
| `bar-twig.frag` | `Bar.qml` (the blossoming twig) | `time`, `flash` (news runs along it), palette colours; pieces from `scripts/build-bar-twig.py` |
| `bar-pane.frag` | `BarPanes.qml` (one pane of glass) | `box` where the pane lies, `moon` its middle and radius (the glass flows round it), `aurora` northern light in the glass, `flash` news runs along the rim |
| `bar-pane-twig.frag` | `BarPanes.qml` (the twig of a pane) | `reach` so far the twig goes, `rich` so far blossoms stand on it, `rims` upper and lower edge of the pane; pieces from `scripts/build-bar-pane.py` |
| `bar-silver.frag` | `Bar.qml` (tray icons in the bar's silver) | `own` 1: pointed at, in its full colours; a red mark in a right corner stays red |
| `carousel-anchor.frag` | `CarouselTransition.qml` | progress-driven center accent |
| `moonrise.frag` / `wallpaper-change.frag` | `Moonrise.qml` (new wallpaper) | `p` 0→1, `kind` (0 aurora, 1 stardust, 2 comet), `glow`, `glow2` |
| `card-life.frag` | `ArcanumSwitcher.qml` / `IdleScreensaver.qml` (per-card) | `time` (PHASE, QML clock 0→200π/700s), `boost` (rim-life strength), `smokeAmp`, `flash` (landing flare, 1→0 as the launch streak arrives), `topExt` (extra quad headroom above the texture canvas), `seed` (per-card de-sync), `surge` (one-shot selection wave lapping the rim), `goldC/starC/astralC/crystalC`, samplers `rimTex` (crystal-rim art) + `maskTex` (hex mask) — burning-blue rim fire (tongues licking inward/up, crystalC), crown plume, rising embers, traveling rim highlight, border sparkle pops, rising interior smoke |
| `lock-tree.frag` / `lock-picture.frag` | `PaintedNight.qml` (lock-screen background) | `time`, `dawn` (unlock swell), `open` (parting from the moon), `gain` (brightness), `res`, `moonAt`, palette colours |
| `lock-slip.frag` | `LockSlips.qml`, `LockLayout.qml` | one paper slip of the forecast: paper in the palette, the day's moon in ink; without the moon the tag of the keyboard layout |
| `lock-wood.frag`, `lock-hollow.frag`, `lock-blossom.frag` + `lock-grow.vert` | `LockLogin.qml` | the twigs that weave the wreath, its shade, one blossom per letter |
| `sleeper-mirror.frag` / `farewell.frag` | `LockContent.qml` / `LockFarewell.qml` | reflection in the water; everything turning to dust at unlock |
| `trail-veil` (`.vert/.frag`) | `trails/Veil.qml`, for `trails/North.qml` (northern light) | the hem as 128 points in 64 `mat4`s: `p` x, y, when, how far; `q` top seen from the hem, how bright, how far in front. Every ray is three columns of the mesh |
| `trail-twig`, `trail-bloom`, `trail-petal`, `trail-fly`, `trail-dust` (`.vert/.frag`) | `trails/*.qml` (what follows the pointer) | the path as `mat4`s of points (x, y, when, how far; `trails/pack.js` fills them), laid out by the vertex shader along the curve of `trail-path.glsl` |
| `trail-flow`, `trail-smoke`, `trail-mist` (`.frag`) | `trails/Mist.qml` | one step of the air, one step of the smoke in it, and how it is seen; `grain` = how large a cell is |

## Invariants (learned the hard way)

1. **Never `iTime * speedUniform`** for animated patterns: accumulate phase in QML
   (`iTime += frameTime * driftSpeed`) so speed changes can't teleport the pattern.
2. **Tint transitions are spatial** (the comet wipe), not global lerps — a global
   recolor reads as the backdrop resetting.
3. **No decaying positional warps tied to one-shot events** — the smoke must not
   slide back. The carousel comet is a pure streak; ambient meteors keep subtle wakes.
4. The comet/wipe share geometry — `cometWipe()` must stay in sync with
   `carouselComet()` (same per-swap hash randoms).
