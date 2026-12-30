import Quickshell
import Quickshell.Io
import QtQuick

// Everything of the shell but the bar, the wallpaper and the notifications. shell.qml builds this right after those.
Scope {
    // §4.14 idle screensaver — hypridle calls these after the idle timeout / on resume.
    IpcHandler {
        target: "idle"
        function enter(): void { IdleState.enter() }
        function exit(): void { IdleState.exit() }
        // preview: like enter, but mouse motion doesn't wake — click/wheel does
        // (the Settings test pill uses the same mode)
        function preview(): void { IdleState.enterPreview() }
    }

    QtObject { readonly property string filter: ScreenFilter.now }      // wakes it: the filter in use comes back at login

    // (Screen-recording + keep-awake IPC live inside the LunarConsoleState singleton — that's
    //  where their state/functions are, and it isn't in this file's root scope.)

    // SeleneSync (RGB controller) — scriptable mirror of the bar pill's actions.
    // e.g. qs ipc -c selene call selenesync togglePlay
    IpcHandler {
        target: "selenesync"
        function togglePlay(): void { SeleneSyncState.togglePlay() }
        function setEffect(key: string): void { SeleneSyncState.setEffect(key) }
        function setBrightness(v: int): void { SeleneSyncState.setBrightness(v) }
        function loadProfile(i: int): void { SeleneSyncState.loadProfile(i) }
        function state(): string {
            return JSON.stringify({ available: SeleneSyncState.available, effect: SeleneSyncState.effect,
                                    effectName: SeleneSyncState.effectName, playing: SeleneSyncState.playing,
                                    rgbConnected: SeleneSyncState.rgbConnected, brightness: SeleneSyncState.brightness })
        }
    }

    // Power-saver: suspend the Wallpaper Engine renderers (SIGSTOP) whenever the live
    // wallpaper is hidden anyway — the idle screensaver is up or the session is locked —
    // and resume (SIGCONT) on wake. Idle fires at 180s (also covers the later DPMS-off);
    // SUPER+L is covered by the lock flag. No-ops when there are no renderers / the feature
    // is off; CONT on a running process is harmless. Handler only fires on a state change,
    // so renderers start normally at login.
    QtObject {
        readonly property bool suspend: IdleState.active || lockScreen.engaged
        onSuspendChanged: {
            Motion.covered = suspend   // the bar's ambient loops rest too
        }
        // on battery the live wallpaper holds its frame and the bar's slow motion takes longer steps
        readonly property bool light: Laptop.onBattery && Config.batteryLight
        onLightChanged: { Motion.ambientMs = light ? 50 : 27; Motion.light = light }
        readonly property bool freezeWallpaper: (suspend && !IdleState.coming) || light      // coming: the screensaver does not hide it yet
        onFreezeWallpaperChanged: hold()
        Component.onCompleted: if (!freezeWallpaper && Config.liveWallpaperEnabled) hold()      // a shell that crashed behind the screensaver left them stopped
        function hold() { Quickshell.execDetached(["pkill", freezeWallpaper ? "-STOP" : "-CONT", "-f", "^[^ ]*linux-wallpaperengine "]) }
    }

    // A game pad is no input for the system: while a game is in front, hypridle's times wait, and count anew after it. The same
    // lock on idling as "keep awake". On a low battery they run again, so a game left behind cannot keep the PC on until it is empty
    Process {
        running: Config.idleGameHold && OrbitState.sureGame && !lockScreen.engaged && !IdleState.active && !Laptop.low
        command: ["setpriv", "--pdeathsig", "TERM", "systemd-inhibit", "--what=idle", "--who=Selene", "--why=a game is in front", "--mode=block", "sleep", "infinity"]
    }

    // Periodic JS garbage collection — the shell's recurring timers (clock, status
    // polls) accrue ~5MB/min of uncollected heap at idle; the engine only collects
    // under allocation pressure, so RSS climbs for hours. A 4-min sweep keeps the
    // heap flat (measured: docs/audit/ram-hunt.log). Pause is sub-ms at this size.
    Timer { interval: 240000; running: true; repeat: true; onTriggered: gc() }

    Variants {
        model: Quickshell.screens
        delegate: Component { Item { required property var modelData; IdleScreensaver { screen: modelData } } }
    }

    Moonrise {}              // wallpaper change, behind the windows
    CosmicBackdropWindow {}  // shared continuous nebula behind all carousel surfaces (Top layer)
    ArcanumSwitcher {}
    ConstellationLauncher {}
    LunarConsole {}
    ExtensionDisc {}    // a disc brought by an extension
    Connections { target: lockScreen; function onEngagedChanged() { OrbitState.emit(lockScreen.engaged ? "locked" : "unlocked", "") } }
    Connections { target: LunarConsoleState; function onRecordingChanged() { OrbitState.emit(LunarConsoleState.recording ? "recording-start" : "recording-end", "") } }
    Welcome {}          // first evening: language, screens, colours, wallpaper
    PowerMenu {}        // §4.12 radial power menu — reachable via `power toggle` IPC (bar power icon, console Éteindre)
    StatusPopovers {}   // Wi-Fi/Bluetooth/Audio dropdowns — single focusable surface, anchored under the bar pip
    BarFlyout {}        // hover slider flyouts (volume/mic/brightness) below the bar icons
    Journal {}          // §4.11 notification history (slide-from-right), toggled by the bar bell
    LunarCalendar {}
    WorkspaceOverview {} // §4.7 zoom-out workspace star-map (SUPER+W)
    TrayMenu {}         // system-tray apps' DBus context menus
    SeleneControl {}    // §4.15 settings GUI — `settings toggle` IPC (SUPER+,)
    ShortcutsVisualizer {} // shortcuts cheat sheet — `shortcuts toggle` IPC (SUPER+H)
    Vision {} // quick palette picker — `vision toggle` IPC (SUPER+G)
    Clipboard {} // clipboard history — `clipboard toggle` IPC (SUPER+SHIFT+V)
    Notebook {} // to-dos and notes — `notebook toggle` IPC (SUPER+B)
    Sigils {} // glyph/emoji picker — `sigils toggle` IPC (SUPER+.)
    Prisme {} // colour eyedropper — `prisme pick` IPC (SUPER+SHIFT+C)
    Capture {}       // one selector for pictures, films, text, QR codes and colours — `capture open <mode>` IPC (Print)
    CaptureCard {}   // …its result, bottom right
    CaptureEditor {} // …arrows, blur, text on a picture (SUPER+SHIFT+A)
    Lunaison {} // moon-phase auto-accent controller — `lunaison toggle` IPC
    Astrolabe {}        // system monitor as celestial orbits — `astrolabe toggle` IPC (SUPER+M)
    SkyChart {}         // live astronomical sky dome — `skychart toggle` IPC
    Meteore {}          // weather as a time-disc — `meteore toggle` IPC
    CarouselNav {}        // clickable ◂ ▸ side arrows when a carousel surface is open
    // the cursor's trail, one window per screen; hyprland.lua keeps it above the menus (layer rule "selene-trail")
    Variants {
        model: Quickshell.screens
        Item {
            required property var modelData
            PointerTrail { screen: modelData }
        }
    }
    CarouselTransition {} // smoke-dissolve curtain for Ctrl+◂/▸ surface navigation (last = on top)
    OSD {}
    PolkitDialog {} // polkit authentication agent (Quickshell 0.3) — privilege prompts as a Selene panel
    LockScreen { id: lockScreen } // §lock — Direction-E ext-session-lock surface (nebula/chibi/clock/login).
                  // Engaged via `lock lock` IPC (hypridle lock_cmd → SUPER+L / idle / before-sleep);
                  // releases ONLY on PAM success — no unlock IPC (the old bypass is gone).
    LockPreview {} // safe non-locking preview of the lock visuals — `lockpreview toggle` IPC.
    LockDawn {}    // after unlocking: the painted night parts above the desktop
}
