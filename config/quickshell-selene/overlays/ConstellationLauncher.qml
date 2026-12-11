import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// Astrolabe launcher (supersedes the old §4.6 fullscreen constellation).
// Compact 400px centered disc over a light scrim; desktop stays visible.
// Public surface is unchanged: SUPER+SPACE / `ipc call launcher toggle`, Esc to close.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay   // fullscreen modal layer (consistent w/ switcher/console)
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:launcher"
    exclusiveZone: 0   // honor the bar's zone → scrim begins just below the bar

    GlobalShortcut { name: "launcherToggle"; onPressed: root.toggle() }
    IpcHandler { target: "launcher"; function toggle(): void { root.toggle() } }

    // Close if another modal opens (mutual exclusion).
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "launcher" && root.visible) root.close()
        }
    }

    // ── geometry constants — 520px centered-disc family (gold rim r=258, icons r=195) ──
    readonly property int  discSize: 520
    readonly property real cx: 260
    readonly property real cy: 260
    readonly property real appRadius: 195

    // ── state ──────────────────────────────────────────────────────────────
    property string query: ""
    property int    selIdx: 0
    // up to 12 plain snapshots {id,name,icon,genericName,comment,categories} — NEVER the live
    // DesktopEntry objects: Quickshell replaces them whenever an application folder changes
    // (package install/update), and a delegate binding still holding a freed one segfaults qs.
    property var    houses: []

    function snap(e) {
        return { id: e.id, name: e.name || "", icon: e.icon || "", genericName: e.genericName || "",
                 comment: e.comment || "", categories: e.categories ? Array.prototype.slice.call(e.categories) : [] }
    }
    // the catalogue changed under us: re-snapshot (rows keep their place when the launcher is open)
    Connections {
        target: DesktopEntries.applications
        ignoreUnknownSignals: true
        function onValuesChanged() { var k = root.selIdx; root.rebuild(); root.selIdx = Math.min(k, Math.max(root.houses.length - 1, 0)) }
    }

    function rebuild() {
        var all = DesktopEntries.applications.values.filter(function (e) { return e && !e.noDisplay })
        var q = query.toLowerCase().trim()
        // Universal search (like wofi/rofi): typing filters the FULL catalogue, ranked alphabetically.
        if (q) {
            all = all.filter(function (e) { return matches(e, q) })
            all.sort(function (a, b) { return (a.name || "").localeCompare(b.name || "") })
            houses = all.slice(0, 12).map(snap); selIdx = 0; return
        }
        // Empty query → favorites (pin order) → recents (most recently launched) → alphabetical fill.
        var favs = Config.appFavorites || [], usage = Config.appUsage || ({})
        var byId = ({}); for (var i = 0; i < all.length; i++) byId[all[i].id] = all[i]
        var picked = ({}), ordered = []
        for (var f = 0; f < favs.length; f++) { var fe = byId[favs[f]]; if (fe && !picked[fe.id]) { ordered.push(fe); picked[fe.id] = true } }
        var recents = all.filter(function (e) { return usage[e.id] && !picked[e.id] })
        recents.sort(function (a, b) { return (usage[b.id].t || 0) - (usage[a.id].t || 0) })
        for (var r = 0; r < recents.length; r++) { ordered.push(recents[r]); picked[recents[r].id] = true }
        var rest = all.filter(function (e) { return !picked[e.id] })
        rest.sort(function (a, b) { return (a.name || "").localeCompare(b.name || "") })
        for (var s = 0; s < rest.length; s++) ordered.push(rest[s])
        houses = ordered.slice(0, 12).map(snap); selIdx = 0
    }

    function matches(e, q) {
        if (!q) return true
        if (!e) return false
        q = q.toLowerCase()
        if ((e.name || "").toLowerCase().indexOf(q) !== -1) return true
        if ((e.genericName || "").toLowerCase().indexOf(q) !== -1) return true
        var kw = e.keywords || []
        for (var i = 0; i < kw.length; i++) if ((kw[i] || "").toLowerCase().indexOf(q) !== -1) return true
        return false
    }

    function subtitleFor(e) {
        if (!e) return ""
        return e.genericName || e.comment || ((e.categories && e.categories.length) ? e.categories[0] : "")
    }

    // ════════════ Command Palette — prefix-routed modes (command-palette spec) ════════════
    // Apps (no prefix) keeps the orbital disc; a prefix opens a mode-coloured results drawer.
    readonly property var modes: [
        { px:"",  label:Config.t("launcher.mode-apps"),     color: Theme.gold,      glyph:"✦", badge:Config.t("launcher.badge-app")  },
        { px:">", label:Config.t("launcher.mode-shell"),    color: Theme.aurora,    glyph:"$", badge:Config.t("launcher.badge-term") },
        { px:"?", label:Config.t("launcher.mode-web"),      color: Theme.crystal,   glyph:"?", badge:Config.t("launcher.badge-web")  },
        { px:"=", label:Config.t("launcher.mode-calcul"),   color: Theme.starlight, glyph:"=", badge:Config.t("launcher.badge-math") },
        { px:"/", label:Config.t("launcher.mode-fichiers"), color: Theme.magenta,   glyph:"/", badge:Config.t("launcher.badge-file") },
        { px:":", label:Config.t("launcher.mode-reglages"), color: Theme.rose,      glyph:":", badge:Config.t("launcher.badge-set")  }
    ]
    property int  mode: 0
    readonly property var  modeDef: modes[mode]
    readonly property bool cmdMode: mode !== 0
    property var results: []        // drawer rows: {glyph,primary,secondary,badge,url,path,copy,act}
    property int rsel: 0

    function cycleMode(dir) { mode = (mode + dir + modes.length) % modes.length; rsel = 0; route() }

    // detect & consume a leading prefix while in Apps mode
    function detectPrefix() {
        if (mode !== 0) return false
        for (var i = 1; i < modes.length; i++) {
            if (input.text.indexOf(modes[i].px) === 0) {
                mode = i; rsel = 0
                input.text = input.text.slice(modes[i].px.length)   // consume → re-fires onTextChanged
                return true
            }
        }
        return false
    }

    function handleQuery() {
        if (detectPrefix()) return
        if (input.text === "" && mode !== 0) mode = 0
        route()
    }

    function route() {
        if (mode === 0) { rebuild(); return }
        var q = input.text.trim()
        if      (mode === 1) results = shellProvider(q)
        else if (mode === 2) results = webProvider(q)
        else if (mode === 3) calcDebounce.restart()
        else if (mode === 4) fileDebounce.restart()
        else if (mode === 5) results = settingsProvider(q)
        rsel = 0
    }

    // ── providers ──
    function shellProvider(q) {
        if (!q) return []
        return [{ glyph:"$", primary: "$ " + q, secondary: Config.t("launcher.shell-hint"), badge:Config.t("launcher.badge-term"), act:"shell", copy:q }]
    }
    readonly property var webEngines: [
        { k:"w",   name:Config.t("launcher.engine-wikipedia"),   url:"https://fr.wikipedia.org/w/index.php?search=" },
        { k:"gh",  name:Config.t("launcher.engine-github"),           url:"https://github.com/search?q=" },
        { k:"yt",  name:Config.t("launcher.engine-youtube"),          url:"https://www.youtube.com/results?search_query=" },
        { k:"so",  name:Config.t("launcher.engine-stackoverflow"),   url:"https://stackoverflow.com/search?q=" },
        { k:"nix", name:Config.t("launcher.engine-nixos"),   url:"https://search.nixos.org/packages?query=" },
        { k:"aw",  name:Config.t("launcher.engine-archwiki"),        url:"https://wiki.archlinux.org/index.php?search=" }
    ]
    // default engine (no sub-shortcut) — configurable in Selene Control ▸ Intégrations
    readonly property var webDefaults: ({
        "duckduckgo": { name:Config.t("launcher.engine-duckduckgo"), url:"https://duckduckgo.com/?q=" },
        "google":     { name:Config.t("launcher.engine-google"),     url:"https://www.google.com/search?q=" },
        "brave":      { name:Config.t("launcher.engine-brave"),       url:"https://search.brave.com/search?q=" },
        "startpage":  { name:Config.t("launcher.engine-startpage"),   url:"https://www.startpage.com/sp/search?query=" }
    })
    function defaultEngine() { return webDefaults[Config.paletteWebDefault] || webDefaults["duckduckgo"] }
    function webProvider(q) {
        for (var i = 0; i < webEngines.length; i++) {
            var e = webEngines[i]
            if (q.indexOf(e.k + " ") === 0) {
                var rest = q.slice(e.k.length + 1)
                return [{ glyph:"?", primary: Config.t("launcher.web-search-prefix") + rest + Config.t("launcher.web-search-suffix"), secondary: e.name, badge:Config.t("launcher.badge-web"), url: e.url + encodeURIComponent(rest) }]
            }
        }
        var de = defaultEngine()
        return [{ glyph:"?", primary: q ? Config.t("launcher.web-search-prefix") + q + Config.t("launcher.web-search-suffix") : Config.t("launcher.web-type-query"),
                  secondary: de.name + Config.t("launcher.web-engines-hint"),
                  badge:Config.t("launcher.badge-web"), url: de.url + encodeURIComponent(q) }]
    }
    readonly property var settingsIndex: [
        { primary:Config.t("launcher.set-moon-phase"),       secondary:Config.t("launcher.set-moon-phase-loc"), badge:"CAL", kw:"lune moon calendrier phase" },
        { primary:Config.t("launcher.set-accent"),    secondary:Config.t("launcher.set-accent-loc"),    badge:"PAL", kw:"accent couleur color or gold palette aurea" },
        { primary:Config.t("launcher.set-meteor"),      secondary:Config.t("launcher.set-meteor-loc"),          badge:"MET", kw:"meteo weather lieu ville lat lon temps" },
        { primary:Config.t("launcher.set-shortcuts"),          secondary:Config.t("launcher.set-shortcuts-loc"),      badge:"KEY", kw:"raccourci shortcut clavier bind touche" },
        { primary:Config.t("launcher.set-animations"),          secondary:Config.t("launcher.set-animations-loc"),   badge:"FX",  kw:"animation vitesse mouvement motion" },
        { primary:Config.t("launcher.set-screensaver"), secondary:Config.t("launcher.set-screensaver-loc"),        badge:"SYS", kw:"veille idle screensaver ecran lock" }
    ]
    function settingsProvider(q) {
        var ql = q.toLowerCase()
        var out = settingsIndex.filter(function(s){ return !ql || (s.primary+" "+s.secondary+" "+s.kw).toLowerCase().indexOf(ql) !== -1 })
        return out.map(function(s){ return { glyph:":", primary:s.primary, secondary:s.secondary, badge:s.badge, act:"settings" } })
    }

    // async calc (qalc) + files (fd) — debounced, parsed into results
    Timer { id: calcDebounce; interval: 220; onTriggered: { calcProc.command = ["qalc","-t","-set","prec 12", input.text]; calcProc.running = true } }
    Process {
        id: calcProc
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ calcProc.buf += t } }
        onExited: function() {
            var r = calcProc.buf.trim(); calcProc.buf = ""
            root.results = r ? [{ glyph:"=", primary: r, secondary:"= " + input.text + Config.t("launcher.calc-copy-hint"), badge:Config.t("launcher.badge-math"), act:"copy", copy:r }] : []
            root.rsel = 0
        }
    }
    readonly property string homeDir: Config.paletteFileRoot || Quickshell.env("HOME")
    Timer { id: fileDebounce; interval: 250; onTriggered: {
        var q = input.text.trim()
        if (!q) { root.results = []; return }
        fileProc.command = ["fd","--max-results","8","-i","-t","f","--","" + q, root.homeDir]
        fileProc.buf = ""; fileProc.running = true
    } }
    Process {
        id: fileProc
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ fileProc.buf += t } }
        onExited: function() {
            var lines = fileProc.buf.split("\n").filter(function(l){ return l.length })
            root.results = lines.map(function(p){
                var base = p.split("/").pop()
                var ext = base.indexOf(".") > 0 ? base.split(".").pop().toUpperCase() : Config.t("launcher.badge-file")
                return { glyph:"/", primary: base, secondary: p.replace(root.homeDir, "~"), badge: ext.slice(0,4), path:p, act:"file" }
            })
            root.rsel = 0; fileProc.buf = ""
        }
    }

    // execute the focused result (alt = secondary action: copy/private/reveal)
    function execResult(alt) {
        if (mode === 0) { launch(houses[selIdx]); return }
        var r = results[rsel]; if (!r) return
        if (mode === 1) {                                  // shell
            if (alt) Quickshell.execDetached(["wl-copy", r.copy])
            else     Quickshell.execDetached(["kitty","--hold","sh","-c", r.copy])
        } else if (mode === 2) {                           // web
            Quickshell.execDetached(["xdg-open", r.url])
        } else if (mode === 3) {                            // calc
            Quickshell.execDetached(["wl-copy", r.copy])
        } else if (mode === 4) {                            // files
            if (alt) Quickshell.execDetached(["xdg-open", r.path.slice(0, r.path.lastIndexOf("/"))])
            else     Quickshell.execDetached(["xdg-open", r.path])
        } else if (mode === 5) {                            // settings
            Quickshell.execDetached(["timeout","3","qs","ipc","-c","selene","call","settings","toggle"])
        }
        root.close()
    }

    onQueryChanged: handleQuery()

    function open()  { closeAnim.stop(); eclipseGlow = 0; swapArrival = CarouselManager.transitioning; surgeArmed = false; if (swapArrival || !Motion.on) dialProg = 1; ModalState.requestOpen("launcher"); mode = 0; results = []; rsel = 0; rebuild(); query = ""; visible = true; input.text = ""; focusDelay.restart(); openAnim.restart() }

    // The layer surface becomes keyboard-active asynchronously after visible=true,
    // so forceActiveFocus() in open() is too early and no-ops. Retry on a short delay.
    Timer { id: focusDelay; interval: 80; onTriggered: input.forceActiveFocus() }
    function close() { if (closeAnim.running) return; openAnim.stop(); ModalState.released("launcher"); closeAnim.restart() }
    // mid-eclipse the window is still visible — treat as closed so re-summon reopens
    function toggle(){ (visible && !closeAnim.running) ? close() : open() }
    // DesktopEntry's method is execute(), NOT launch() (which doesn't exist → would throw).
    // Route through close() so ModalState is released — otherwise `active` stays "launcher"
    // and CarouselNav's prev/next arrows linger on screen after the app opens.
    // The selected house bursts into stardust as the disc eclipses — the app flies off.
    function launch(e) { var live = e ? DesktopEntries.byId(e.id) : null; if (live) { Config.recordAppUse(e.id); live.execute(); if (mode === 0) launchDust.burst() } root.close() }

    // ── open/close animation driver (0 = closed, 1 = open) ─────────────────
    property real anim: 0
    property real prog: 0           // linear reveal clock — staggers the house sweep-in
    property real eclipseGlow: 0    // gold rim flash while the disc collapses
    // the clock-dial story (DialRings + houses + ModalState.nightfall): 0 closed → 1 settled.
    // Arriving by a carousel swap shows it settled (no replay); typing is never gated on it.
    property real dialProg: 0
    property bool swapArrival: false
    property bool surgeArmed: false  // rising edge = the rings' alignment "click" → rim surge
    readonly property int dialDur: Math.round(1200 * Motion._feel / Motion._spd)
    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: root; property: "anim"; to: 1; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "prog"; to: 1; duration: Motion.summonDur + Motion.beat * 8; easing.type: Easing.Linear }
        NumberAnimation { target: root; property: "dialProg"; to: 1; duration: (root.swapArrival || !Motion.on) ? 0 : root.dialDur; easing.type: Easing.Linear }
    }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "anim"; to: 0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
            NumberAnimation { target: root; property: "prog"; to: 0; duration: Motion.eclipseDur; easing.type: Easing.InCubic }
            // reduced motion: the dial stays whole and fades with the disc (no dusk replay, no pop)
            NumberAnimation { target: root; property: "dialProg"; to: Motion.on ? 0 : 1; duration: Motion.on ? Motion.eclipseDur : 0; easing.type: Easing.InCubic }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: 1; duration: Math.round(Motion.eclipseDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.eclipseDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        ScriptAction { script: { root.visible = false; root.query = ""; root.dialProg = 0; dial.drift = 0 } }
    }

    // ── shared ambience: pointer parallax (CosmicBackdropWindow reads ModalState) ──
    readonly property real parNX: parHover.hovered ? (parHover.point.position.x / width - 0.5) * 2 : 0
    readonly property real parNY: parHover.hovered ? (parHover.point.position.y / height - 0.5) * 2 : 0
    Binding { target: ModalState; property: "parX"; value: root.parNX; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: root.parNY; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "nightfall"; value: root.dialProg; when: root.visible }

    // 8-pointed compass star, used by the static canvas
    function drawStar(ctx, x, y, points, rOuter, rInner, fill) {
        ctx.beginPath()
        for (var i = 0; i < points * 2; i++) {
            var r = (i % 2 === 0) ? rOuter : rInner
            var a = (i * Math.PI / points) - Math.PI / 2
            var px = x + r * Math.cos(a), py = y + r * Math.sin(a)
            if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
        }
        ctx.closePath(); ctx.fillStyle = fill; ctx.fill()
    }

    Item {
        id: scope
        anchors.fill: parent
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }

        // backdrop is the shared CosmicBackdropWindow (continuous across carousel swaps)
        MouseArea { anchors.fill: parent; onClicked: root.close() }

        // everything below scales together as one unit (per-menu scale)
        Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("launcher")

        // ── hovered app name + subtitle, above the disc ──────────────────
        Column {
            anchors.horizontalCenter: disc.horizontalCenter
            anchors.bottom: disc.top
            anchors.bottomMargin: 104     // clears the great moon crowning the dial (orbit r=308)
            spacing: 2
            opacity: root.anim * (root.swapArrival ? 1 : Math.max(0, Math.min(1, (root.dialProg - 0.75) / 0.25)))
            // Title + subtitle: plain serif, matching the Almanach / Power family (no stroke/glow).
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (root.houses[root.selIdx] || { name: "" }).name || ""
                color: Theme.moonstone
                font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(Theme.textTitle); font.weight: Theme.serifTitleWeight
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.subtitleFor(root.houses[root.selIdx])
                color: Theme.tint(Theme.cyan, 0.7)
                font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 1
            }
        }

        // ── the astrolabe disc ───────────────────────────────────────────
        Item {
            id: disc
            // opening surge — a gold flare laps the rim as the disc summons (card-life)
            DiscSurge { anchors.fill: parent; trigger: root.surgeArmed; z: 60 }
            width: root.discSize; height: root.discSize
            anchors.centerIn: parent
            opacity: root.anim
            // open: gentle settle · close: collapse toward the centre (eclipse)
            scale: (0.92 + 0.08 * root.anim) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
            transformOrigin: Item.Center
            // pointer-depth parallax — the disc drifts a touch opposite the cursor
            transform: [
                Translate {
                    x: -ModalState.parX * 3
                    y: -ModalState.parY * 3
                    Behavior on x { enabled: Motion.on; NumberAnimation { duration: 120 } }
                    Behavior on y { enabled: Motion.on; NumberAnimation { duration: 120 } }
                },
                // orrery-page tilt during a carousel swap (outgoing tilts away, incoming settles)
                Rotation {
                    origin.x: 260; origin.y: 260
                    axis { x: 0; y: 1; z: 0 }
                    angle: CarouselManager.tiltFor("launcher")
                }
            ]

            // soft elliptical drop shadow under the disc
            Canvas {
                anchors.fill: parent
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var g = ctx.createRadialGradient(260, 278, 117, 260, 278, 260)
                    g.addColorStop(0, "rgba(0,0,0,0.55)")
                    g.addColorStop(1, "rgba(0,0,0,0)")
                    ctx.fillStyle = g; ctx.fillRect(0, 0, 520, 520)
                }
            }

            // decor pack ornaments (rune ring under the houses)
            DiscDecor { id: decor; discSize: root.discSize; showRing: false; showFrame: false }

            // the clock dial: engraved rings click into alignment, sun sets, moon crowns
            DialRings {
                id: dial
                discSize: root.discSize
                prog: root.dialProg
                idle: root.visible && root.dialProg >= 1
                onSettleChanged: if (settle >= 0.98 && root.visible && !closeAnim.running && !root.surgeArmed) root.surgeArmed = true
            }

            // launch flourish — stardust burst at the selected house as the disc closes
            Stardust {
                id: launchDust
                z: 60
                x: root.cx + root.appRadius * Math.cos(root.selIdx * 30 * Math.PI / 180 - Math.PI / 2)
                y: root.cy + root.appRadius * Math.sin(root.selIdx * 30 * Math.PI / 180 - Math.PI / 2)
                tint: Theme.gold; travel: 42; count: 10; life: 460
            }

            // static linework: rings, hairlines, gold rim, dotted search circle, star.
            // Interior is TRANSPARENT (no fill) — the shared SpaceBackdrop shows through, matching
            // the Almanach. Frosting comes from the selene:launcher blur layer rule.
            Canvas {
                id: staticCanvas
                anchors.fill: parent
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var cx = 260, cy = 260
                    // cardinal hairlines (under everything)
                    ctx.lineWidth = 0.5; ctx.strokeStyle = Theme.tint(Theme.gold, 0.18)
                    ctx.beginPath(); ctx.moveTo(cx, 8); ctx.lineTo(cx, 512); ctx.moveTo(8, cy); ctx.lineTo(512, cy); ctx.stroke()
                    // middle ring (icon radius)
                    ctx.lineWidth = 0.5; ctx.strokeStyle = Theme.tint(Theme.gold, 0.22)
                    ctx.beginPath(); ctx.arc(cx, cy, 195, 0, 2 * Math.PI); ctx.stroke()
                    // (the r=248/258 rims now come from DialRings' engraved outer ring)
                    // dotted search circle around the centre (r=44)
                    ctx.setLineDash([2, 5]); ctx.lineWidth = 1
                    ctx.strokeStyle = Theme.tint(Theme.gold, 0.45)
                    ctx.beginPath(); ctx.arc(cx, cy, 44, 0, 2 * Math.PI); ctx.stroke()
                    ctx.setLineDash([])
                    // compass star
                    root.drawStar(ctx, cx, cy, 8, 11, 4, Theme.tint(Theme.starlight, 0.70))
                }
            }

            // ── 12 app houses ─────────────────────────────────────────────
            Repeater {
                model: root.houses
                Item {
                    id: house
                    width: 46; height: 46
                    // staggered constellation-forming reveal: each house sweeps into its
                    // slot along the ring (angle from -12°, radius from 85%) on its beat
                    property real hp: { var t = Math.max(0, Math.min(1, (root.dialProg - 0.55 - index * 0.015) / 0.15)); return 1 - Math.pow(1 - t, 3) }
                    property real angle: (index * 30 - 12 * (1 - hp)) * Math.PI / 180 - Math.PI / 2
                    property bool sel: index === root.selIdx
                    opacity: hp
                    x: root.cx + root.appRadius * (0.85 + 0.15 * hp) * Math.cos(angle) - 23
                    y: root.cy + root.appRadius * (0.85 + 0.15 * hp) * Math.sin(angle) - 23
                    scale: (sel ? 1.18 : 1.0) * (0.7 + 0.3 * hp)
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                    // gentle idle float, phase-offset per house (stops with the disc hidden)
                    transform: IdleBob { phase: index; amp: 3; active: root.visible }

                    // Genshin bloom — white-hot core like the Archives' glowing book
                    GlowBloom { active: house.sel; pad: 16 }
                    // soft gold halo (selected) — slow breathing pulse
                    Item {
                        id: halo
                        anchors.centerIn: parent
                        visible: house.sel
                        transformOrigin: Item.Center
                        Rectangle {
                            anchors.centerIn: parent; width: 72; height: 72; radius: 36
                            color: Theme.tint(Theme.gold, 0.12)
                        }
                        Rectangle {
                            anchors.centerIn: parent; width: 56; height: 56; radius: 28
                            color: Theme.tint(Theme.gold, 0.22)
                        }
                        SequentialAnimation on opacity {
                            running: house.sel; loops: Animation.Infinite
                            NumberAnimation { from: 1.0; to: 0.4; duration: 1800; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.4; to: 1.0; duration: 1800; easing.type: Easing.InOutSine }
                        }
                        SequentialAnimation on scale {
                            running: house.sel; loops: Animation.Infinite
                            NumberAnimation { from: 1.0; to: 1.12; duration: 1800; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 1.12; to: 1.0; duration: 1800; easing.type: Easing.InOutSine }
                        }
                    }

                    // crystal seat — baked neutral tile art (idle/selected crossfade);
                    // the gold border below stays procedural so palettes keep tracking
                    Image {
                        anchors.centerIn: parent
                        width: 76; height: 76
                        source: Config.assetUrl("ui/house-seat.png")
                        sourceSize: Qt.size(width, height)
                        smooth: true; asynchronous: true
                        opacity: house.sel ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 76; height: 76
                        source: Config.assetUrl("ui/house-seat-selected.png")
                        sourceSize: Qt.size(width, height)
                        smooth: true; asynchronous: true
                        opacity: house.sel ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }

                    // tile — gold/crystal border + faint selection wash over the seat
                    Rectangle {
                        anchors.fill: parent; radius: 9
                        color: house.sel ? Qt.rgba(36 / 255, 52 / 255, 108 / 255, 0.35) : "transparent"
                        border.color: house.sel ? Theme.tint(Theme.gold, 0.85) : Theme.tint(Theme.crystal, 0.32)
                        border.width: house.sel ? 1.8 : 1
                        Behavior on border.color { ColorAnimation { duration: 200 } }

                        Image {
                            id: ico
                            anchors.centerIn: parent; width: 26; height: 26
                            // check-mode (2nd arg true) → "" when the icon can't be resolved in the
                            // active theme, so we fall back to the letter instead of the magenta placeholder
                            source: (modelData && modelData.icon) ? Config.iconUrl(modelData.icon) : ""
                            fillMode: Image.PreserveAspectFit; smooth: true
                            visible: status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: ico.status !== Image.Ready
                            text: (modelData && modelData.name) ? modelData.name.charAt(0).toUpperCase() : "?"
                            color: house.sel ? Theme.gold : Theme.crystalGlow
                            font.family: Theme.fontSerif; font.pixelSize: 18
                        }
                        // favorite star badge (right-click an app to pin/unpin)
                        Text {
                            visible: modelData && Config.isFavorite(modelData.id)
                            anchors { top: parent.top; right: parent.right; topMargin: 2; rightMargin: 3 }
                            text: "★"; color: Theme.gold; font.pixelSize: Theme.textXS
                        }
                    }

                    // name caption under the hovered/selected house — ends the icon guessing
                    Text {
                        visible: house.sel
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom; anchors.topMargin: 5
                        text: (modelData && modelData.name) || ""
                        color: Theme.moonstone
                        font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS)
                        width: 92; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                        opacity: house.hp
                    }

                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selIdx = index
                        onClicked: function(e) {
                            // right-click pins/unpins (badge updates live; reorder applies next open)
                            if (e.button === Qt.RightButton) { if (modelData) Config.toggleFavorite(modelData.id); return }
                            root.launch(modelData)
                        }
                    }
                }
            }

            // ── center alidade (search) ───────────────────────────────────
            Column {
                anchors.centerIn: parent
                spacing: 3

                // Real TextInput as the focus sink — a bare FocusScope doesn't reliably
                // receive key events without a focused child, which broke typing + Enter.
                TextInput {
                    id: input
                    focus: true
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 104
                    horizontalAlignment: TextInput.AlignHCenter
                    color: Theme.moonstone
                    font.family: Theme.fontMono; font.pixelSize: 16
                    selectionColor: Theme.tint(Theme.gold, 0.35)
                    cursorVisible: blinkOn && activeFocus
                    property bool blinkOn: true
                    Timer { interval: 1000; running: root.visible; repeat: true; onTriggered: input.blinkOn = !input.blinkOn }
                    onTextChanged: root.query = text
                    // Nav/launch keys intercepted here; Backspace + printable chars fall
                    // through to TextInput's native editing (which drives onTextChanged).
                    Keys.onPressed: function (e) {
                        var shift = (e.modifiers & Qt.ShiftModifier) !== 0
                        var ctrl  = (e.modifiers & Qt.ControlModifier) !== 0
                        if (ctrl && (e.key === Qt.Key_Right || e.key === Qt.Key_Left)) { CarouselManager.navigate(e.key === Qt.Key_Right ? 1 : -1); e.accepted = true; return }
                        if (e.key === Qt.Key_Escape) {
                            if (input.text !== "") { input.text = "" } else root.close()   // clear → Apps, else close
                            e.accepted = true
                        }
                        else if (e.key === Qt.Key_Tab)     { root.cycleMode(1);  e.accepted = true }
                        else if (e.key === Qt.Key_Backtab) { root.cycleMode(-1); e.accepted = true }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.execResult(shift); e.accepted = true }
                        else if (ctrl && e.key === Qt.Key_C) {
                            var r = root.cmdMode ? root.results[root.rsel] : null
                            Quickshell.execDetached(["wl-copy", r ? (r.copy || r.path || r.primary) : ((root.houses[root.selIdx]||{}).name || "")])
                            e.accepted = true
                        }
                        else if (e.key === Qt.Key_Down || (!root.cmdMode && e.key === Qt.Key_Right)) {
                            if (root.cmdMode) { var m = Math.max(root.results.length, 1); root.rsel = (root.rsel + 1) % m }
                            else { var n = Math.max(root.houses.length, 1); root.selIdx = (root.selIdx + 1) % n }
                            e.accepted = true
                        }
                        else if (e.key === Qt.Key_Up || (!root.cmdMode && e.key === Qt.Key_Left)) {
                            if (root.cmdMode) { var m2 = Math.max(root.results.length, 1); root.rsel = (root.rsel - 1 + m2) % m2 }
                            else { var n2 = Math.max(root.houses.length, 1); root.selIdx = (root.selIdx - 1 + n2) % n2 }
                            e.accepted = true
                        }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.cmdMode ? root.modeDef.label : Config.t("launcher.search-label")
                    color: root.cmdMode ? root.modeDef.color : Theme.textSecondary
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; font.weight: root.cmdMode ? Font.Bold : Font.Normal
                    Behavior on color { ColorAnimation { duration: 200 } }
                    // fade out once the user starts typing (always show the mode tag in command mode)
                    opacity: (root.cmdMode || root.query === "") ? 1.0 : 0.25
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
            }
        }

        // ── command-palette results drawer (below the disc, command modes only) ──
        Rectangle {
            id: drawer
            visible: opacity > 0.01
            opacity: root.cmdMode ? root.anim : 0
            scale: root.cmdMode ? 1 : 0.97
            transformOrigin: Item.Top
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 160 } }
            Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            anchors.top: disc.bottom
            // the decor disc-frame overflows the disc bounds (1.12× + south knob +
            // glow ≈ 45 px) — clear it so the box never covers the ornament ring
            anchors.topMargin: decor.frameUrl !== "" ? 54 : 10
            anchors.horizontalCenter: disc.horizontalCenter
            width: 480
            height: header.height + rows.height + 18
            radius: 14
            color: Theme.tint(Theme.midnight, 0.82)
            border.color: Qt.rgba(root.modeDef.color.r, root.modeDef.color.g, root.modeDef.color.b, 0.55)
            border.width: 1
            Behavior on border.color { ColorAnimation { duration: 220 } }

            // header: mode badge + echoed query
            Row {
                id: header
                x: 14; y: 10; spacing: 9; width: parent.width - 28; height: 26
                Rectangle {
                    width: 24; height: 24; radius: 12; anchors.verticalCenter: parent.verticalCenter
                    color: "transparent"; border.color: root.modeDef.color; border.width: 1.4
                    Text { anchors.centerIn: parent; text: root.modeDef.glyph; color: root.modeDef.color; font.family: Theme.fontMono; font.pixelSize: Theme.textMD; font.weight: Font.Bold }
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter; radius: 4; height: 16; width: badgeT.implicitWidth + 12
                    color: Qt.rgba(root.modeDef.color.r, root.modeDef.color.g, root.modeDef.color.b, 0.18)
                    Text { id: badgeT; anchors.centerIn: parent; text: root.modeDef.label; color: root.modeDef.color; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1 }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 150; elide: Text.ElideRight
                    text: input.text; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textMD
                }
            }
            Rectangle { anchors.top: header.bottom; anchors.topMargin: 6; x: 14; width: parent.width - 28; height: 1; color: Qt.rgba(1,1,1,0.07) }

            // result rows
            Column {
                id: rows
                anchors.top: header.bottom; anchors.topMargin: 13
                x: 8; width: parent.width - 16; spacing: 2
                Repeater {
                    model: root.results.slice(0, 6)
                    Rectangle {
                        id: resRow
                        width: parent.width; height: 42; radius: 9
                        property bool sel: index === root.rsel
                        color: sel ? Qt.rgba(root.modeDef.color.r, root.modeDef.color.g, root.modeDef.color.b, 0.16) : "transparent"
                        // rows are recreated on every results change → brief staggered rise
                        // (kept short so fast typing never feels laggy)
                        opacity: 0
                        transform: Translate { id: resRowTr; y: 8 }
                        Component.onCompleted: if (Motion.on) resRise.restart(); else { opacity = 1; resRowTr.y = 0 }
                        SequentialAnimation {
                            id: resRise
                            PauseAnimation { duration: index * 24 }
                            ParallelAnimation {
                                NumberAnimation { target: resRow; property: "opacity"; to: 1; duration: 150; easing.type: Easing.OutCubic }
                                NumberAnimation { target: resRowTr; property: "y"; to: 0; duration: 150; easing.type: Easing.OutCubic }
                            }
                        }
                        Rectangle {
                            id: gcirc; anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 26; height: 26; radius: 13; color: Qt.rgba(root.modeDef.color.r, root.modeDef.color.g, root.modeDef.color.b, 0.14)
                            border.color: Qt.rgba(root.modeDef.color.r, root.modeDef.color.g, root.modeDef.color.b, 0.5); border.width: 1
                            Text { anchors.centerIn: parent; text: modelData.glyph || (modelData.primary||"?").charAt(0); color: root.modeDef.color; font.family: Theme.fontMono; font.pixelSize: 12 }
                        }
                        Column {
                            anchors.left: gcirc.right; anchors.leftMargin: 10; anchors.right: badgeR.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Text { width: parent.width; elide: Text.ElideRight; text: modelData.primary || ""; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: Font.Bold }
                            Text { width: parent.width; elide: Text.ElideRight; text: modelData.secondary || ""; color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                        }
                        Rectangle {
                            id: badgeR; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            radius: 3; height: 15; width: bt.implicitWidth + 10; color: "transparent"
                            border.color: Qt.rgba(root.modeDef.color.r, root.modeDef.color.g, root.modeDef.color.b, 0.55); border.width: 1
                            Text { id: bt; anchors.centerIn: parent; text: modelData.badge || ""; color: root.modeDef.color; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
                        }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onEntered: root.rsel = index; onClicked: root.execResult(false) }
                    }
                }
                // empty-state hint
                Text {
                    visible: root.results.length === 0
                    text: root.mode === 3 ? Config.t("launcher.empty-calc") : root.mode === 4 ? Config.t("launcher.empty-file") : input.text === "" ? Config.t("launcher.empty-query") : Config.t("launcher.empty-none")
                    color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    leftPadding: 8; bottomPadding: 6
                }
            }
        }

        // eclipse flash — gold ring riding the collapsing rim (close only)
        EclipseFlash {
            anchors.centerIn: disc
            width: root.discSize; height: root.discSize
            glow: root.eclipseGlow
            discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.anim
            minD: 80
        }

        // ── inline footer hint (family style: '·' separators, no keycap boxes) ──
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 55
            opacity: root.anim
            text: Config.t("launcher.footer-hint")
            color: Qt.rgba(0.75, 0.82, 1, 0.62); font.family: Theme.fontSans; font.pixelSize: Theme.textSM
        }
        }  // scaleWrap
    }
}
