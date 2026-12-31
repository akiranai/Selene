# overlays/: the windows and their parts

What has a target can be called from outside, most of it with `qs ipc -c selene call <target> toggle`. `qs ipc -c selene show` lists
every target with its functions.

## The nine menus

`Ctrl+◂` and `Ctrl+▸` go round them.

| File | Target | |
|---|---|---|
| `ConstellationLauncher.qml` | `launcher` | Programs, web, sums, files; favourites and what was used last |
| `LunarCalendar.qml` | `calendar` | The month. `AlmanacPanels`: beside it timers, focus and stopwatch on the left, the chosen day on the right. Their state and the target `almanac`: `AlmanacState`, events in `calendar-local.json` |
| `LunarConsole.qml` | `console` | Music, sound, brightness, switches. Its state: `LunarConsoleState`, also `media`, `record`, `brightness`, `keepawake` |
| `WorkspaceOverview.qml` | `overview` | The spaces of this screen with small pictures of their windows, which can be dragged from one to another |
| `PowerMenu.qml` | `power` | Lock, suspend, hibernate, log out, restart, power off. What ends the session asks once more. `T`: the sleep timer |
| `Astrolabe.qml` | `astrolabe` | What the PC is doing (`SystemTelemetry`, the last day from `HistoryStore`). A click on a program offers to end it |
| `SkyChart.qml` | `skychart` | The sky above you now: stars, planets, moon, satellites (`SkyData`) |
| `Meteore.qml` | `meteore` | The weather of the day and the week, and the chance of northern lights (`WeatherData`) |
| `SeleneControl.qml` | `settings` | The settings: fifteen chapters, one file each in `settings/`, with a search. Each chapter is made when it is first shown. `ScreensPanel` is the one for the screens: a try goes back by itself after 15 s, as in `settings/InputPage` and `settings/WindowsPage` |

What they are made of:

| File | |
|---|---|
| `DiscVeil` | One whole menu, its clock and the things on it. Turns the things by an hour when the next menu comes |
| `DiscCrown`, `DialFace` | The clock itself: enamel band with the faces of the moon, wheels, a hand for the choice, one for the time. With the look "nebula" an engraved ring, for the launcher three (`DialRings`) |
| `HouseMoon` | The round glass an icon sits in |
| `TwigLine` | A level as a blossoming twig, on the circle of a clock or straight. Give it `value`, `row`, `startA`, `held`, `rim`; `brisk` where it is seen for a moment only |
| `CosmicBackdropWindow` | The scene behind all of them: `MenuLake`, the lake from above, with `MoonWings`, its butterflies of light; or the nebula (`SpaceBackdrop`, `CosmicBackdrop`, `AuroraLayer`) |
| `CarouselNav`, `CarouselTransition` | The arrows at the sides; the target `carousel` and the light in the middle of a change (nebula only) |

## Small windows

Nearly all of them are a `Sheet`: plate, frame, opening and closing. Clipboard, notebook, signs and colour point also darken the desktop
behind them (`Dusk`).

| File | Target | |
|---|---|---|
| `Vision.qml` | `vision` | The colours of the whole shell. On the lake every palette is a night of its own (`VisionNight`) |
| `Clipboard.qml` | `clipboard` | What was copied (cliphist) |
| `Notebook.qml` | `notebook` | To-dos and notes (`NotebookState`, `todo`) |
| `Sigils.qml` | `sigils` | Signs and emoji |
| `Prisme.qml` | `prisme` | The colour of a point on the screen |
| `ShortcutsVisualizer.qml` | `shortcuts` | The map of all shortcuts, read from `hyprland.lua` |
| `Capture.qml` | `capture` | Area, window, screen, film, text, QR code, colour. `CaptureState` does the work, `CaptureCard` shows the result, `CaptureEditor` draws on it, `CaptureMarks` are the corners while an area is filmed |
| `Welcome.qml` | `welcome` | The first evening: language, screens, colours, wallpaper. Opens once by itself |
| `ExtensionDisc.qml` | `extension` | The plate for the disc of an extension |
| `PolkitDialog.qml` | | Asks for the password when a program wants the rights of the administrator |
| `StatusPopovers.qml` | `popover` | What opens below the bar: Wi-Fi, Bluetooth, sound, battery (`BatteryCard`), and the lists behind the other signs (`PipCard`) |
| `BarFlyout.qml` | | The slider under the volume, microphone and brightness sign; the level is a moon on its way (`LevelMoon`) |
| `TrayMenu.qml` | | The menus of programs in the tray |
| `OSD.qml` | `osd` | What has just changed: volume, brightness, song, Caps Lock |

## Notifications

| File | Target | |
|---|---|---|
| `NotificationLayer.qml` | `notifications` | The cards at the upper right, four at most. Which one is shown, and for how long: `notif-logic.js` |
| `NoteCard`, `NoteSeat`, `NoteTime` | | One card, the seat of its sender, and the light round the seat: the time it still stays |
| `Journal.qml` | `journal` | Everything that came, newest first, on a branch that blossoms for what is not read yet (`NoteBloom`, `NoteBlooms`) |

## Window switcher

`ArcanumSwitcher.qml` (`switcher`): every window is a card, the chosen one stands in the middle and is alive; the others show
the last picture taken of them (`ArcanumPreview`).

## Wallpaper, lock, screensaver

| File | Target | |
|---|---|---|
| `PaintedWallpapers.qml` | `wallpaper` in `WallpaperState` | Moon gate and open lake, drawn by `PaintedLake`. New colours arrive as light from the moon (`LightTurn`) |
| `Moonrise.qml` | | A new wallpaper comes in: as a rising moon, with northern light, as stardust, behind a comet |
| `LockScreen.qml` | `lock` | The lock. It opens only for the right password or finger (`FingerUnlock`); there is no command to open it |
| `LockContent.qml` | | What one sees on it. `lockpreview` shows it without locking (`LockPreview`) |
| `PaintedNight.qml` | | The tree over the lake, or your own picture. `LockNature`: season and weather. `LockLife`: fireflies and rare surprises. `LockSlips`: the forecast as paper slips |
| `LockLogin.qml` | | The wreath, its twig, a blossom for every letter. `LockLayout`: the keyboard layout on a paper tag |
| `LockDawn.qml`, `LockFarewell.qml` | | Closing before the lock is seen, parting after the right password. Clicks go through; it protects nothing |
| `NightClock.qml` | | The large clock, on lock and screensaver |
| `IdleScreensaver.qml` | `idle` in `Later.qml` | Per screen: the open windows as cards on their way round the moon (`IdleCards`, `IdleSky`), or the night of the lock screen (`IdleNight`), which the lock takes over as it is |

## The pointer

`PointerTrail.qml` keeps the path, one window per screen, and lets clicks through. Each file in `trails/` draws one kind: `Blossom` (petals),
`Fireflies`, `Mist`, `North` (northern light), `Twig`, and braid and comet in `Lines`. `Touch` is what a click leaves, `Shaken` what falls
off while it is shaken. If the pointer jumps, the pen is lifted: nothing is drawn between the two places.

## Pieces to use again

| For | Take |
|---|---|
| Buttons, switches, sliders | `SelButton`, `MoonToggle`, `StarSlider` |
| A field to type in, a long list, the small buttons in a row | `SelField`, `ScrollMark`, `RowTool` |
| Frames and gold | `PanelFrame`, `Engraved`, `EngravedTitle`, `Glint`, `DiscDecor` (pieces of a decor pack) |
| Words on a moving scene | `WordPlate`, `SoftShade`, `SoftEdges`, `HintLine` (the line of keys under a clock) |
| Light and movement | `HoverHalo`, `HoverLift`, `Cascade`, `IdleBob`, `Stardust`, `CardGlint`, `GlowBloom`, `EclipseFlash`, `DiscSurge` |
| One page or text gives way to another | `PageTurn`; `DipText` in the main folder |
| Is it the hand or a resting mouse? | `PointerSense`: a menu that opens under the pointer must not choose anything |
| Saving work | `Lighter` (draws a costly scene smaller), `StepOnly` (nothing between two steps), `Watched` (does anybody see it?) |
