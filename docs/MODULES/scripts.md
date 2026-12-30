# scripts/ — helpers

| Script | Purpose | Called by |
|---|---|---|
| `selene-reload.sh` | **The only safe way to restart the shell** — end all instances (also one that hangs), wait, launch exactly one, verify count + clean log. Hot reload can segfault mid-animation and race the crash handler. | Super+Ctrl+R, dev workflow |
| `selene-run.sh` | Starts the shell, and once more when Hyprland has cut its connection (Hyprland up to 0.57.2 does that when a window closes in the moment its picture is asked for). A locked screen is locked again at once. If the shell stays down behind the lock, `hyprlock` takes its place, so that the password still opens the screen. | hyprland.lua at login, `selene-reload.sh` |
| `lock-cover.sh on\|off` | No window is seen while one lock takes the place of another (the shell crashed or was thrown out behind it and comes back, or `hyprlock` stands in): Hyprland shows its black notice instead. `off` brings back the value of `misc:lockdead_screen_delay` from before. | `LockScreen.qml`, `selene-run.sh` |
| `audit-snapshot.sh <label>` | Append quickshell + Hyprland RSS/CPU snapshots to `docs/audit/resources.log` (dir created on demand) | performance work |
| `telemetry.sh <interval> <sort>` | Long-lived JSON/line system feed: per-core CPU, RAM/swap, net, disks, temps, top-10 processes, GPU, battery | `SystemTelemetry.qml` (astrolabe open) |
| `parse-binds.py` | hyprland.lua keybinds → JSON | `BindingModel.qml` |
| `rebind.py` | Rewrite a keybind combo in hyprland.lua | SeleneControl key editor |
| `apply-palette.sh` | Cascade the active palette to other programs (terminal, editor, GTK, Qt and more) | Config/Vision/Lunaison |
| `apply-idle.sh` | Apply idle timeouts (hypridle) | SeleneControl |
| `icon-resolve.py` | Batched GTK icon-theme lookups | `Config.qml` (debounced) |
| `build-ui-assets.py` / `build-switcher-assets.py` / `build-decor-assets.py` | Pre-render PNG assets (switcher crystals, decor pack, UI pieces) | manual, asset changes |
| `gen-star-catalog.py` | Star catalog for SkyChart | manual |
| `screens.py` | Screen layouts: `list`, `try`, `keep`, `revert`, `apply` (one kept per set of screens, in `~/.config/selene/screens.json` and `.lua`) | ScreensPanel, hyprland.lua |
| `hypr-options.py` | Hyprland options offered in Settings: `list`, `try` (goes back after 15 s), `keep`, `revert`; kept in `~/.config/selene/hypr.json` and `hypr.lua`, read last by hyprland.lua | HyprOptions |
| `screens.py main` | The main screen (workspaces 1-10, games): writes `~/.config/selene/screen-order`, read by hyprland.lua and `workspace-switch.sh` | ScreensPanel |
| `end-program.sh` | Ends a program; refuses what the desktop stands on, other users' processes, reused numbers | Astrolabe |
| `replay.sh` / `drives.sh` / `claude-sessions.sh` | Replay buffer, USB drives, Claude's status files | ReplayState / DriveState / ClaudeState |
| `check-*.sh` | Tests with stand-ins, all run by `selene-check.sh` | before a deploy |
| `lock-chibi-frames.sh` | Decompose the lock chibi GIF into frames | lock engage (warm) |
| `history-sample.sh` | telemetry history helper | HistoryStore |

Conventions:
- Network calls always carry `--max-time` (curl) — never an unbounded fetch.
- Anything spawned from QML that calls back into `qs ipc` is wrapped `timeout 3`.
- Long-lived loops must die on tool failure (`while hyprctl …; do` — not `while :`).
