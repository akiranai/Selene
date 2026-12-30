# Singletons (state owners)

All `pragma Singleton`, registered in the qmldirs. Root directory unless noted.

| Singleton | Owns | Background work |
|---|---|---|
| `Config.qml` | User prefs (accent, fonts, bar modules, palettes, decor pack, i18n) — hot-reloads `~/.config/selene/selene.json` via FileView | decor scan + icon-resolve processes (one-shot, debounced) |
| `Theme.qml` | Palette tokens, sizes, corners; 420ms global color crossfade. `textXS…textLG`, `textCard/Panel/Title` are already scaled by the text-size setting; any other size goes through `cfs()`. `mist` (quiet words), `ink`, `panelFill`, `radius/radiusCard/radiusSm/radiusTab` | — |
| `Ornaments.qml` | The engraved ornament set's tints and the classic/engraved switch | — |
| `NetState.qml` | Network status for the bar, the console and the Wi-Fi card | NetworkManager events, no polling |
| `AlmanacState.qml` | Local events, timers, stopwatch, focus sessions. Stored in `calendar-local.json` | one timer to the next moment |
| `CaptureState.qml` | Pictures, films, text and codes taken from the screen | `capture.sh`, only while capturing |
| `SkyHours.qml` | The sky's nine hours: each surface's colour, stars and aurora | — |
| `SeleneSyncState.qml` | Bridge to the SeleneSync lights app | its socket, only with `Config.barSync` |
| `Laptop.qml` | Battery, warnings, power profile, charge limit, keyboard light; `present` is false on a desktop. `SELENE_FAKE_BATTERY=37` pretends | UPower events; `laptop` IPC |
| `Devices.qml` | Microphone and camera in use, batteries of wireless mouse, keyboard and headset | PipeWire, `scripts/devices.sh`, BlueZ |
| `ClaudeState.qml` | Claude sessions on this PC: working, waiting, done | `scripts/claude-sessions.sh` (status files only, never the keys) |
| `HiddenState.qml` | Windows tucked away on special workspaces | Hyprland |
| `DriveState.qml` | USB drives and cards: notice, open, remove | `scripts/drives.sh` (udisks) |
| `ReplayState.qml` | Last seconds of a game kept in memory; `replay save` IPC | `scripts/replay.sh` (gpu-screen-recorder) |
| `NotebookState.qml` | To-dos and notes, `todo add` IPC | `~/.config/selene/notebook.json` |
| `WallpaperState.qml` | The only way to change a wallpaper; favourites with their colours, one per part of the day, turns | `wallpaper` IPC; a minute timer only when automatic |
| `HyprOptions.qml` | Hyprland settings being tried or kept (`overlays/settings/InputPage.qml`, `WindowsPage.qml`; Keep / Go back sit at the foot of SeleneControl) | `scripts/hypr-options.py` |
| `ScreenFilter.qml` | Colour filter over everything (`filters/*.frag`, plain GLSL for Hyprland); set again after each reload | `filter` IPC: `set`, `toggle`, `next`, `state` |
| `AudioState.qml` | Sound outputs; the next one, Bluetooth takes the sound and gives it back | `audio next`, `audio outputs` IPC |
| `OrbitState.qml` | Commands on events, chips from scripts, each workspace's apps, extensions. Stored in `orbit.json`, never in a profile | `chip`, `session`, `extension` IPC |
| `Motion.qml` | Choreography vocabulary: `beat`, `summonDur` (380), `eclipseDur` (240), `riseDur` (420), shared easings, `on` master switch; `ambientTick(dt)`, the shared slow clock (~36/s) for loops that never stop; `covered` (lock or screensaver up) rests the bar | — |
| `SlowPhase.qml` (a type, not a singleton) | A phase stepped by `Motion.ambientTick`: `p` 0→1, `wave` 0→1→0. Use it for anything on the bar that never ends | — |
| `ModalState.qml` | Exclusive-modal tracker (`active`), ambience channels `parX/parY/pulse/dawn`, open/close chimes | — |
| `CarouselManager.qml` | Carousel order + signature colors, swap choreography (progress / sweep / settle clocks) | `qs ipc` toggle at 32% of swap |
| `Effects.qml` | Cursor position (`cx/cy`), `gamesActive` quiet-mode, `windowOpened` signal | `scripts/cursor-poll.py`, up to 144 times a second, only while a trail is on; one-shot `hyprctl -j clients` per window-open |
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

## Shared controls (types, not singletons)

Use these instead of drawing one: `SelButton` (every button and tab; `on`, `tint`, `size`), `MoonToggle` (every
switch), `StarSlider` (every straight slider, `value` 0 to 1), `Sheet` (every window of the shell, however small: plate, frame, and the one way
in which they open and close; `shown`, `radius`, `plate`). Every `Behavior` carries `enabled: Motion.on`, so "Motion off" is complete.
