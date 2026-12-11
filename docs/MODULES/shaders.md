# shaders/ — GLSL fragment shaders

Qt RHI shaders: written as Vulkan-style GLSL (`#version 440`, std140 uniform
block), baked to `.qsb` bundles that the QML `ShaderEffect`s load.

## Build (required after ANY .frag edit)

```bash
/usr/lib/qt6/bin/qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O <name>.frag -o <name>.frag.qsb
```
Then restart the shell (`scripts/selene-reload.sh`) — qsb bundles are not hot-reloaded.

QML ↔ shader plumbing: every member of the uniform block (after `qt_Matrix` /
`qt_Opacity`) is auto-bound by name to a property of the ShaderEffect.
Append new uniforms at the END of the block.

## Inventory

| Shader | Used by | Key uniforms |
|---|---|---|
| `cosmic-backdrop.frag` | `CosmicBackdrop.qml` (shared backdrop, lock, screensaver, shortcuts) | `iTime` (PHASE seconds — already drift-scaled by the QML clock), `tintPrimary/Accent` + `tintPrimaryFrom/AccentFrom` (spatial wipe), `intensity`, `driftSpeed` (gates only), `starAmount`, `seed`, `sweep/sweepDir/sweepSeed/sweepFlight` (carousel comet, SECONDS), `skyOffset`, `pulse`, `overlayMode` |
| `moon-phase.frag` | MoonWidget / power disc moon | phase, tint |
| `carousel-anchor.frag` | `CarouselTransition.qml` | progress-driven center accent |
| `card-life.frag` | `ArcanumSwitcher.qml` / `IdleScreensaver.qml` (per-card) | `time` (PHASE, QML clock 0→200π/700s), `boost` (rim-life strength), `smokeAmp`, `flash` (landing flare, 1→0 as the launch streak arrives), `topExt` (extra quad headroom above the texture canvas), `seed` (per-card de-sync), `surge` (one-shot selection wave lapping the rim), `goldC/starC/astralC/crystalC`, samplers `rimTex` (crystal-rim art) + `maskTex` (hex mask) — burning-blue rim fire (tongues licking inward/up, crystalC), crown plume, rising embers, traveling rim highlight, border sparkle pops, rising interior smoke |
| (parked) `aura-void.frag` | `parked/aura-void-open/` | superseded by the hyprimate window effects (`config/hypr/effects/`) |
| (cursor trail / misc) | `CursorTrailOverlay` etc. | see file headers |

## Invariants (learned the hard way)

1. **Never `iTime * speedUniform`** for animated patterns: accumulate phase in QML
   (`iTime += frameTime * driftSpeed`) so speed changes can't teleport the pattern.
2. **Tint transitions are spatial** (the comet wipe), not global lerps — a global
   recolor reads as the backdrop resetting.
3. **No decaying positional warps tied to one-shot events** — the smoke must not
   slide back. The carousel comet is a pure streak; ambient meteors keep subtle wakes.
4. The comet/wipe share geometry — `cometWipe()` must stay in sync with
   `carouselComet()` (same per-swap hash randoms).
