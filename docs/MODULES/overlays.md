# overlays/ — surfaces & components

## Carousel surfaces (exclusive modals, swappable with Ctrl+◂/▸)

| File | IPC target | Purpose / key state |
|---|---|---|
| `ConstellationLauncher.qml` | `launcher` | App/web/calc/files search disc; favorites + history; DesktopEntry `execute()` |
| `LunarCalendar.qml` | `calendar` | Month disc; evolution events; month fly-out ghost moons (snapshot-replace) |
| `LunarConsole.qml` | `console` | Control centre: music player + orrery + tabs; cava spectrum (48 bands); writes `ModalState.pulse`. Volume, brightness and microphone are blossoming twigs (`TwigLine`); without the lake scene they are plain lines |
| `WorkspaceOverview.qml` | `overview` | Workspace star-map with window thumbnails (ScreencopyView); drag-to-move |
| `PowerMenu.qml` | `power` | Radial power ring; dangerous actions arm-then-confirm (3s); sleep timer sub-mode |
| `Astrolabe.qml` | `astrolabe` | System monitor as orbits; drives `SystemTelemetry.start()/stop()`; comet sparklines |
| `SkyChart.qml` | `skychart` | Live sky dome: stars/constellations/planets/satellites (SkyData); Canvas-rendered |
| `Meteore.qml` | `meteore` | Weather time-disc (WeatherData); Kp aurora indicator; 10-min refetch while open |
| `SeleneControl.qml` | `settings` | Settings GUI (13 chapters); keybind editor (capture → `rebind.py` rewrites hyprland.lua); writes Config |
| `Welcome.qml` | `welcome` | First evening: language, screen size (`screen-scale.sh`), colours, wallpaper. Opens once, on a fresh install only |
| `Capture.qml` + `CaptureState`, `CaptureCard`, `CaptureEditor` | `capture` | One tool for the screen: area, window, screen, film, text, QR, colour. Work is done by `scripts/capture.sh` |
| `AlmanacPanels.qml` + `AlmanacState` | `almanac` | Leaves beside the calendar: events, timers, focus, coming eclipses and meteors. Events in `calendar-local.json` |
| `ExtensionDisc.qml` | `extension` | The plate an extension's disc is served on |
| `Moonrise.qml` | — | A new still wallpaper rises as a moon; the window exists only during the change |

All follow the open/close trio contract (see ARCHITECTURE.md) and the disc-family
choreography: `prog` summon settle on open, eclipse collapse + `eclipseGlow` gold
flash on close.

## Other surfaces

| File | IPC target | Purpose |
|---|---|---|
| `ArcanumSwitcher.qml` | `switcher` | Alt-Tab crystal cards on a golden arc; one live ScreencopyView (focused card), frozen snaps elsewhere; comet-launch entry, card-life shader (rim fire/plume/embers/surge), confirm eruption |
| `CosmicBackdropWindow.qml` | — | Shared persistent nebula behind carousel + switcher (see ARCHITECTURE invariants) |
| `SpaceBackdrop.qml` / `CosmicBackdrop.qml` | — | Reusable nebula component (ShaderEffect + fallback gradient); also used by lock/screensaver/shortcuts |
| `CarouselTransition.qml` | `carousel` | Swap accent (center gold anchor) + next/prev IPC |
| `CarouselNav.qml` | — | ◂ ▸ arrows while a carousel surface is open |
| `NotificationLayer.qml` | `notifications` | Toasts (15s pump, per-toast death anims); feeds JournalState |
| `Journal.qml` | `journal` | Notification history panel (slide-from-right; holds visible through close) |
| `StatusPopovers.qml` | — | Wi-Fi/BT/Audio dropdowns anchored to bar pips (PopoverManager) |
| `BarFlyout.qml` | — | Hover sliders (volume/mic/brightness) below the bar (FlyoutManager) |
| `OSD.qml` | `osd` | Volume/brightness/mute/media popup; a level is a blossoming twig (`TwigLine`) that grows out from behind the frame; suppressed (and fully stopped) while a modal is open |
| `Vision.qml` | `vision` | Palette picker/editor |
| `Clipboard.qml` | `clipboard` | cliphist history; image previews decoded to `$XDG_RUNTIME_DIR` |
| `Sigils.qml` | `sigils` | Glyph/emoji picker |
| `Prisme.qml` | `prisme` | Color eyedropper (slurp/grim) |
| `ShortcutsVisualizer.qml` | `shortcuts` | Keybind cheat-sheet (BindingModel) |
| `TrayMenu.qml` | — | Tray context menus (250ms arm against mis-clicks) |
| `LockScreen.qml` / `LockContent.qml` / `LockPreview.qml` | `lock` / `lockpreview` | ext-session-lock surface (Loader on engage); chibi GIF frames, clock, PAM prompt, lock equalizer |
| `PaintedNight.qml` / `LockLogin.qml` | — | Painted lock background (tree or own picture) and its login: wreath, twig, blossoms (`Config.lockScene`) |
| `LockSlips.qml` | — | The next four days as paper slips on the tree (`tree` background only; else they are words under the date) |
| `LockNature.qml` / `LockLife.qml` | — | Weather and season of the painted night, shared by all screens; fireflies and rare surprises, one per screen |
| `LockDawn.qml` / `LockFarewell.qml` | — | After a right password: the scene parts over the real desktop; click-through, protects nothing |
| `IdleScreensaver.qml` | (`idle` in shell.qml) | Per-monitor screensaver. `saverScene` "night": the painted night of the lock screen (`IdleNight.qml`), which the lock takes over as it is. "windows" (usual): the moon deals the open windows out as burning crystal cards on drawn golden orbit rings (frozen window snaps, card-life shader, drifting worlds, ring pulses) |
| `PointerTrail.qml` + `trails/` | — | Per-monitor trail behind the pointer (`Effects.cursorMoved`; click-through) and the star dust while it is shaken large. The window keeps the path; each file in `trails/` draws one kind (`Config.cursorTrailStyle`, or by the season): `Blossom`, `Fireflies`, `Mist`, `Aurora`, `Twig`, and the six older ones in `Classic`. A jump of the pointer lifts the pen: nothing is drawn between the two places |

## Reusable components

`HoverHalo` (hover glow), `EclipseFlash` (close flash), `GlowBloom`,
`DiscDecor` / `DecorDivider`
(decor-pack PNG slots; decode at display size), `Sheet` (window: plate, `PanelFrame`, opening and closing), `ArcanumPreview`
(ScreencopyView wrapper with freeze/snap + context-race retry), `MoonWidget`
(bar+lock moon), `TwigLine` (a level as a blossoming twig on a clock's circle, or straight on a very large one: give it `value`, `row`, `startA`, `held`, `rim`; `brisk` where it is seen for a moment only), `Cascade` / `IdleBob` / `HoverLift` / `Stardust` (motion kit),
`CardGlint` (mask-clipped shine sweep, layer active only mid-sweep), `DiscSurge`
(card-life surge lapping a disc rim once on open — the opening mirror of EclipseFlash),
`WeatherFX` (live-conditions scene ambience: rain/snow/lightning/fog/clouds/
daylight from `WeatherData.code`; background + `foreground: true` depth slices;
zero cost when `active` is false — used by the idle screensaver).

`PipCard` is the list card under a bar mark (Claude sessions, hidden windows, USB drives): give it `rows`,
listen to `picked(i)` and `acted(i)`. `Notebook` (`notebook toggle` IPC, Super+B) holds to-dos and notes.
`ScreensPanel` is Settings, Screens: nothing changes before "Try it", and a try goes back by itself after 15 s.
It also picks the main screen (workspaces 1-10). `settings/InputPage` and `settings/WindowsPage` do the same try-then-keep for Hyprland's own settings.
In the `Astrolabe`, a click on a program in the activity list offers to end it.
