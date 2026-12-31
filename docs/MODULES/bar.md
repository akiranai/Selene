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
| `MediaComet.qml` | What plays: a small record with the cover, a ring around it that fills as the song goes on, title and artist. Pointing at it brings its buttons and the line to seek on. |
| `SyncWidget.qml` | Light sync: the running effect of SeleneSync. Click: play or pause, wheel: brightness. |
| `EarlyKeys.qml` | Keys typed while a menu is still opening. |

Notes:
- `BarBackdrop` is a window of its own because the whole strip is blurred, but not the room under it, where the moon hangs.
- What goes round without end rests during games (`Effects.gamesActive`) and while the screensaver or the lock hides it (`Motion.covered`).
- From one shape to the other (`wanted`, `panes`, `ground` in `Bar.qml`): the signs go, the strip draws up behind the edge of the
  screen or comes down from there, the signs come again (`wake`). The space kept free for the bar is the same for both, so no window moves.
  Chosen in a menu (which covers the bar), it waits until the menu has gone (`due`).
- One bar for each screen: what they show lives in singletons, not in the bar.
