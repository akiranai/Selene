# Singletons (state owners)

All `pragma Singleton`, registered in the qmldirs. Root directory unless noted.

| Singleton | Owns | Background work |
|---|---|---|
| `Config.qml` | User prefs (accent, fonts, bar modules, palettes, decor pack, i18n) — hot-reloads `~/.config/selene/selene.json` via FileView | decor scan + icon-resolve processes (one-shot, debounced) |
| `Theme.qml` | Palette tokens, typography, scale; 420ms global color crossfade | — |
| `Motion.qml` | Choreography vocabulary: `beat`, `summonDur` (380), `eclipseDur` (240), `riseDur` (420), shared easings, `on` master switch | — |
| `ModalState.qml` | Exclusive-modal tracker (`active`), ambience channels `parX/parY/pulse/dawn`, open/close chimes | — |
| `CarouselManager.qml` | Carousel order + signature colors, swap choreography (progress / sweep / settle clocks) | `qs ipc` toggle at 32% of swap |
| `Effects.qml` | Cursor position (`cx/cy`), `gamesActive` quiet-mode, `windowOpened` signal | 20Hz `hyprctl cursorpos` loop (trail-gated, exits on hyprctl failure); one-shot `hyprctl -j clients` per window-open |
| `Workspaces.qml` | Live Hyprland workspace state, focus dispatch | Instantiator observers (reactive) |
| `Sounds.qml` | UI chimes via `pw-play` (90ms tick rate-limit) | startup sound-dir scan |
| `SleepTimerState.qml` | Power-menu countdown → `systemctl suspend/poweroff` (tick re-checks `armed`) | 1s tick while armed |
| `BindingModel.qml` | Keybinds parsed from hyprland.lua (`parse-binds.py`) | parse process on start + file change |
| `Lunaison.qml` | Moon-phase auto-accent | 30-min recompute; `apply-palette.sh` on change |
| `IdleState.qml` | Screensaver active flag (hypridle IPC enter/exit) | — |
| `JournalState.qml` | Notification history model (cap 500), journal open state | — |
| `FlyoutManager.qml` / `PopoverManager.qml` / `TrayMenuState.qml` | Flyout/popover/tray-menu anchor state | close timers |
| `overlays/LunarConsoleState.qml` | System info (volume/wifi/bt/brightness/media), cava spectrum | pollers gated on console open; cava while playing |
| `overlays/SystemTelemetry.qml` | Astrolabe feed (telemetry.sh, 60-sample history), bar net-pill sampler | feed while astrolabe open (restart debounce 400ms); 2s net tick when pill on |
| `overlays/WeatherData.qml` | Open-Meteo forecast + NOAA Kp index | curl fetches, `--max-time 8`, 10-min refetch while Météore open |
| `overlays/SkyData.qml` | Ephemeris, TLE satellites, observer time | Celestrak TLE fetch (`--max-time 8`), 2s tile timer while chart open |
| `overlays/HistoryStore.qml` | 24h telemetry history persistence | 1-min sample while relevant |

Conventions:
- JSON parsing is always `try/catch` with a safe fallback.
- Long-lived processes are lifecycle-gated by `running:` bindings tied to the
  consuming surface's visibility — nothing polls while its UI is closed.
- Singleton `Connections` live on singletons or long-lived components only.
