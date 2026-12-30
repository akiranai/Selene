# bar/ — the per-monitor bar

Instantiated once per screen via `Variants` in `shell.qml`, on the Top layer,
stacked above `BarBackdrop` (frosted-glass strip).

| File | Purpose |
|---|---|
| `Bar.qml` | The bar itself. Left: workspaces and window titles. Middle: day, clock, weather, and the moon under them. Right: what plays, light sync, chips, tray, status signs. Along the lower edge the blossoming twig (`shaders/bar-twig.frag`); news runs along it as a light. Click targets call the matching surfaces in the same process. |
| `BarPanes.qml` | The other shape of the bar (`barShape: "panes"`, Settings, Bar): three panes of glass (`shaders/bar-pane.frag`), each with a twig of its own (`shaders/bar-pane-twig.frag`), the wallpaper free between them. Loaded only while it is chosen. The signs stay those of `Bar.qml`; this file says how long the panes are, where the pointer belongs to the bar, and what is blurred. |
| `BarBackdrop.qml` | Full-width backdrop strip behind the bar (blur + faint northern light). While the panes stand it is empty and lets the pointer through, but stays mapped: a surface that is mapped again would lie over the bar. |
| `BarBloom.qml` | One workspace as a blossom: bud (empty), half open (windows), open (you are here); a blossom that closes lets a petal go. |
| `MoonWidget.qml` | Tonight's moon (`shaders/lake-moon.frag`). `bezel` 0 hanging free (bar), 1 in its brass ring in the middle of a clock, 2 on a small dial of its own. The phase comes from `Painted.moon`. |
| `MediaComet.qml` | What plays: spinning vinyl with album art (36px decode) and an album-tinted breathing glow. Glow and vinyl share one running gate (`playing && active && Motion.on`) and snap to rest when stopped. |
| `SyncWidget.qml` | Light sync: the running effect of SeleneSync. Click: play or pause, wheel: brightness. |
| `EarlyKeys.qml` | Keys typed while a menu is still opening. |

Notes:
- The bar's `layer.enabled` use is intentionally narrow: only the small BreathGlow
  text copies get a blur layer, never the whole strip.
- Everything that loops (glow breathing, comet spin) is gated on
  `Config.animations` / `Motion.on` and quiets in `Effects.gamesActive`.
- From one shape to the other (`wanted`, `panes`, `ground` in `Bar.qml`): the signs go, the strip draws up behind the edge of the
  screen or comes down from there, the signs come again (`wake`). The space kept free for the bar is the same for both, so no window moves.
  Chosen in a menu (which covers the bar), it waits until the menu has gone (`due`).
- Per-screen cost is small (two monitors = two bars); heavy state lives in
  singletons, not per-bar.
