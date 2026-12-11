# overlays/ — surfaces & components

## Carousel surfaces (exclusive modals, swappable with Ctrl+◂/▸)

| File | IPC target | Purpose / key state |
|---|---|---|
| `ConstellationLauncher.qml` | `launcher` | App/web/calc/files search disc; favorites + history; DesktopEntry `execute()` |
| `LunarCalendar.qml` | `calendar` | Month disc; evolution events; month fly-out ghost moons (snapshot-replace) |
| `LunarConsole.qml` | `console` | Control centre: music player + orrery + tabs; cava spectrum (48 bands); writes `ModalState.pulse` |
| `WorkspaceOverview.qml` | `overview` | Workspace star-map with window thumbnails (ScreencopyView); drag-to-move |
| `PowerMenu.qml` | `power` | Radial power ring; dangerous actions arm-then-confirm (3s); sleep timer sub-mode |
| `Astrolabe.qml` | `astrolabe` | System monitor as orbits; drives `SystemTelemetry.start()/stop()`; comet sparklines |
| `SkyChart.qml` | `skychart` | Live sky dome: stars/constellations/planets/satellites (SkyData); Canvas-rendered |
| `Meteore.qml` | `meteore` | Weather time-disc (WeatherData); Kp aurora indicator; 10-min refetch while open |
| `SeleneControl.qml` | `settings` | Settings GUI (8 chapters); keybind editor (capture → `rebind.py` rewrites hyprland.lua); writes Config |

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
| `OSD.qml` | `osd` | Volume/brightness/mute/media popup; suppressed (and fully stopped) while a modal is open |
| `Vision.qml` | `vision` | Palette picker/editor |
| `Clipboard.qml` | `clipboard` | cliphist history; image previews decoded to `$XDG_RUNTIME_DIR` |
| `Sigils.qml` | `sigils` | Glyph/emoji picker |
| `Prisme.qml` | `prisme` | Color eyedropper (slurp/grim) |
| `ShortcutsVisualizer.qml` | `shortcuts` | Keybind cheat-sheet (BindingModel) |
| `TrayMenu.qml` | — | Tray context menus (250ms arm against mis-clicks) |
| `LockScreen.qml` / `LockContent.qml` / `LockPreview.qml` | `lock` / `lockpreview` | ext-session-lock surface (Loader on engage); chibi GIF frames, clock, PAM prompt, lock equalizer |
| `IdleScreensaver.qml` | (`idle` in shell.qml) | Per-monitor screensaver: the moon deals the open windows out as burning crystal cards on drawn golden orbit rings (frozen window snaps, card-life shader, drifting worlds, ring pulses) |
| `CursorTrailOverlay.qml` | — | Per-monitor cursor trail (Effects.cx/cy; click-through) |

## Reusable components

`HoverHalo` (hover glow), `EclipseFlash` (close flash), `GlowBloom`,
`DiscDecor` / `PanelDecor` / `DecorDivider`
/ `PanelFrame` (decor-pack PNG slots; decode at display size), `ArcanumPreview`
(ScreencopyView wrapper with freeze/snap + context-race retry), `MoonWidget`
(bar+lock moon), `Cascade` / `IdleBob` / `HoverLift` / `Stardust` (motion kit),
`CardGlint` (mask-clipped shine sweep, layer active only mid-sweep), `DiscSurge`
(card-life surge lapping a disc rim once on open — the opening mirror of EclipseFlash),
`WeatherFX` (live-conditions scene ambience: rain/snow/lightning/fog/clouds/
daylight from `WeatherData.code`; background + `foreground: true` depth slices;
zero cost when `active` is false — used by the idle screensaver).
