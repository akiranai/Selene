# scripts/: the helpers

bash and Python. Most need nothing but Python itself; `icon-resolve.py` needs `python-gobject` and GTK 3, the painters Pillow and NumPy. Every
script says at its top how it is called.

## Starting, repairing

| Script | | Called by |
|---|---|---|
| `selene-run.sh` | Starts the shell, and once more when Hyprland has cut its connection (up to 0.57.2 it does that when a window closes in the moment its picture is asked for). A locked screen is locked again at once; if the shell stays down behind the lock, `hyprlock` takes its place, so that the password still opens the screen | `hyprland.lua`, `selene-reload.sh` |
| `selene-reload.sh` | The safe way to restart: ends every shell, also one that hangs, starts exactly one and looks whether it is well | Super+Ctrl+R |
| `lock-cover.sh` | No window is seen while one lock takes the place of another | `LockScreen.qml`, `selene-run.sh` |
| `selene-doctor.sh` | Is everything in place? Works without a desktop | you, `install.sh` |
| `selene-upgrade-fixer.sh` | Builds anew what a system update breaks: Quickshell and the two plugins of Hyprland. `--install` lets it watch the updates | a systemd unit |
| `build-hyprimate.sh`, `build-dynamic-cursors.sh` | Those two plugins: windows that open and close with effects, a pointer that turns and grows | `install.sh`, the fixer |
| `greeter/install-greeter.sh` | The login screen | you |

## Colours

| Script | | Called by |
|---|---|---|
| `apply-palette.sh`, `app-colors.sh` | Pass the palette on to terminal, editor, GTK, Qt and more. Templates: `templates/` | every change of palette |
| `palette.py`, `import-palette.py` | Read the palette in use; make one from a file or a picture | the painters, Settings |
| `pointer-theme.py`, `build-cursor-theme.sh` | Draw the mouse pointer and show it at once | `apply-palette.sh`, Settings |
| `night-kit.sh`, `night-kit.qml` | The painted night as pictures for other programs, in `~/.config/selene/night` | `apply-palette.sh` |
| `aurora-map.sh` | A filmed northern light in other colours, for skins of apps | `apply-palette.sh` |
| `find-sky-moon.py` | Where is the moon in your sky picture? | `Config.qml` |

## Desktop

| Script | | Called by |
|---|---|---|
| `parse-binds.py`, `rebind.py` | Read the shortcuts from `hyprland.lua`; change one there | `BindingModel.qml`, Settings |
| `hypr-options.py` | Options of Hyprland: `list`, `try` (goes back after 15 s), `keep`, `revert`. Kept in `~/.config/selene/hypr.lua` | `HyprOptions.qml` |
| `screens.py`, `screen-scale.sh` | The screens, in the same way: one layout for each set of screens. `main` says which is the first one | `ScreensPanel.qml`, `hyprland.lua` |
| `icon-resolve.py` | Finds the files of icons | `Config.qml` |
| `is-game.sh` | Is the window in front surely a game? | `Effects.qml` |
| `focus-pid.sh`, `end-program.sh` | Bring the window of a program forward; end a program (never one the desktop stands on) | bar, astrolabe |
| `cursor-poll.py` | Where the pointer is, as a stream | `Effects.qml`, only for a trail |
| `settings-index.py` | Writes `settings-index.js`, what the search in Settings can find. Run it after changing a row | you |
| `profile-share.py` | Settings to and from a file | Settings |
| `steam-shortcut-entries.py` | Games added to Steam by hand appear in the launcher. `--install` keeps it going | you |
| `lock-chibi-frames.sh` | A GIF as single pictures: a lock screen does not play GIFs | `LockContent.qml` |

## Machine

| Script | | Called by |
|---|---|---|
| `capture.sh`, `record.sh`, `replay.sh` | Pictures, films, the last seconds of a game | `CaptureState.qml`, console, `ReplayState.qml` |
| `clip.sh`, `paste.sh` | Pictures of the clipboard; paste into the window you were in | clipboard, signs, launcher |
| `brightness.sh`, `laptop.sh`, `devices.sh`, `drives.sh` | Every screen's brightness; charge limit and keyboard light; batteries and cameras; USB drives | console, bar |
| `telemetry.sh`, `history-sample.sh` | What the machine is doing, as lines of JSON; one sample a minute for the last day | astrolabe |
| `claude-sessions.sh` | Claude's status files, never its keys | `ClaudeState.qml` |

## Painters

They made what lies in `assets/`, and only run again when a piece changes. `artkit.py` is their common box of tools.

| Script | Makes |
|---|---|
| `build-ui-assets.py`, `build-decor-assets.py`, `build-switcher-assets.py`, `build-dial-assets.py` | Pieces that follow the palette. `Config.qml` runs these too, after a change of colours, into `~/.config/selene/themed-assets` |
| `build-engraved-assets.py` | The gold pieces |
| `build-clockwork.py`, `build-moon-relief.py`, `build-cloud-banks.py`, `build-card-frames.py` | Wheels of the clock, ground of the moon, clouds over the lake, frames of the cards |
| `build-bar-twig.py`, `build-bar-pane.py`, `build-dial-twig.py`, `build-dial-blossom.py`, `build-note-branch.py` | Twigs and blossoms |
| `build-sounds.py` | The sounds, from the recordings in `sounds-src/` |
| `build-emoji.py`, `gen-star-catalog.py` | `emoji.js`, `overlays/StarCatalog.js` |

## Tests

`selene-check.sh` runs every `check-*` file, starts the shell once out of sight and looks what it costs at rest; `--live` also opens every
menu on your screen. `js-check.sh` runs tests for the `.js` files. `check-docs.py` compares these pages with the program.

## House rules

- Every `curl` has a `--max-time`. What calls `qs ipc` back has a `timeout 3`.
- A loop ends when its tool fails: `while hyprctl …; do`, never `while :`.
- Nothing asks again and again while its menu is closed.
