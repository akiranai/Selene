# bar/ — the per-monitor bar

Instantiated once per screen via `Variants` in `shell.qml`, on the Top layer,
stacked above `BarBackdrop` (frosted-glass strip).

| File | Purpose |
|---|---|
| `Bar.qml` (~790 lines) | The bar itself: workspaces, clock (+BreathGlow), date, weather pill, net pill, volume/brightness pillars, tray, media comet, power pip. Timers: 1s clock, 5s status refresh, 15-min telemetry. Click targets IPC-toggle the matching surfaces (`timeout 3 qs ipc …`). |
| `BarBackdrop.qml` | Full-width backdrop strip behind the bar (blur + nebula glow). |
| `MoonWidget.qml` | Moon-phase glyph; breathing glow + sparkle animators (gated); 30-min recompute. |
| `MediaComet.qml` | Now-playing comet: spinning vinyl with album art (36px decode), album-tinted breathing glow. Glow and vinyl share one running gate (`playing && active && Motion.on`) and snap to rest when stopped. |
| `BarSlider.qml` | Half-arc gauge slider (volume/brightness pillars + flyouts). |
| `OrbitStat.qml` | Thin orbital arc dial (0..1) — sleep timer countdown etc. |

Notes:
- The bar's `layer.enabled` use is intentionally narrow: only the small BreathGlow
  text copies get a blur layer, never the whole strip.
- Everything that loops (glow breathing, comet spin) is gated on
  `Config.animations` / `Motion.on` and quiets in `Effects.gamesActive`.
- Per-screen cost is small (two monitors = two bars); heavy state lives in
  singletons, not per-bar.
