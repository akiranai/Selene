# scripts/ — helpers

| Script | Purpose | Called by |
|---|---|---|
| `selene-reload.sh` | **The only safe way to restart the shell** — kill all instances, wait, launch exactly one, verify count + clean log. Hot reload can segfault mid-animation and race the crash handler. | SUPER+SHIFT+R, dev workflow |
| `audit-snapshot.sh <label>` | Append quickshell + Hyprland RSS/CPU snapshots to `docs/audit/resources.log` (dir created on demand) | performance work |
| `telemetry.sh <interval> <sort>` | Long-lived JSON/line system feed: per-core CPU, RAM/swap, net, disks, temps, top-10 processes, GPU, battery | `SystemTelemetry.qml` (astrolabe open) |
| `parse-binds.py` | hyprland.lua keybinds → JSON | `BindingModel.qml` |
| `rebind.py` | Rewrite a keybind combo in hyprland.lua | SeleneControl key editor |
| `apply-palette.sh` | Cascade the active palette to external apps (terminal/editor/telegram templates) | Config/Vision/Lunaison |
| `apply-idle.sh` | Apply idle timeouts (hypridle) | SeleneControl |
| `icon-resolve.py` | Batched GTK icon-theme lookups | `Config.qml` (debounced) |
| `build-ui-assets.py` / `build-switcher-assets.py` / `build-decor.sh` | Pre-render PNG assets (switcher crystals, decor pack, UI pieces) | manual, asset changes |
| `gen-star-catalog.py` | Star catalog for SkyChart | manual |
| `lock-chibi-frames.sh` | Decompose the lock chibi GIF into frames | lock engage (warm) |
| `history-sample.sh` / `collect-events.py` | telemetry history & calendar events helpers | HistoryStore / LunarCalendar |

Conventions:
- Network calls always carry `--max-time` (curl) — never an unbounded fetch.
- Anything spawned from QML that calls back into `qs ipc` is wrapped `timeout 3`.
- Long-lived loops must die on tool failure (`while hyprctl …; do` — not `while :`).
