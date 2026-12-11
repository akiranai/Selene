import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import QtQuick

// Notification toasts (§4.11). Right-edge stack of category-accented cards + a "Journal
// des quêtes" CTA pill. Every notification is mirrored into JournalState (history);
// toasts are suppressed by DND / fullscreen (critical bypasses), max 4 visible.
PanelWindow {
    id: root
    color: "transparent"
    // Follow the focused monitor — without this the layer surface lands on whichever
    // monitor happened to be focused when qs (re)started, and stays there.
    // (HyprlandMonitor has no .screen in this quickshell build; match by name.)
    screen: {
        var name = Hyprland.focusedMonitor?.name ?? ""
        var all = Quickshell.screens
        for (var i = 0; i < all.length; i++)
            if (all[i].name === name) return all[i]
        return null
    }
    anchors { top: true; right: true; bottom: true }
    implicitWidth: 374
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top   // below Overlay-layer modals
    WlrLayershell.namespace: "selene:notif"
    // Only the toast stack catches input; the rest of this full-height right strip
    // is click-through (an empty stack → empty region → nothing blocked).
    mask: Region { item: stack }

    IpcHandler { target: "notifications"; function dismiss(): void { root.clearAll() } }

    // ── category model ────────────────────────────────────────────────────
    readonly property var catMeta: ({
        info:      { accent: Theme.aurora,  cp: 0x224b, timeout: 6000 },
        celestial: { accent: Theme.gold,    cp: 0x263e, timeout: 8000 },
        critical:  { accent: Theme.rose,    cp: 0x26a0, timeout: 0 },
        message:   { accent: Theme.crystal, cp: 0x2709, timeout: 12000 },
        update:    { accent: Theme.magenta, cp: 0x21bb, timeout: 10000 }
    })
    function categorize(n) {
        if (n.urgency === NotificationUrgency.Critical) return "critical"
        var c = (n.hints && n.hints["category"]) ? String(n.hints["category"]) : ""
        var app = (n.appName || "").toLowerCase()
        if (c.indexOf("im") === 0 || c.indexOf("email") === 0 || /chat|messag|mail|thunder|discord|telegram|signal|whatsapp/.test(app)) return "message"
        if (/update|pacman|paru|upgrad|software/.test(app) || c.indexOf("transfer") === 0) return "update"
        if (/calendar|lunar|moon|selene/.test(app) || c.indexOf("x-selene") === 0) return "celestial"
        return "info"
    }
    function fullscreenActive() {
        var a = ToplevelManager.activeToplevel
        return a && a.fullscreen
    }

    // ── live toast list (holds the Notification objects for actions/dismiss) ──
    property var toasts: []   // [{ n, cat, accent, glyphCp, timeout, createdAt }]
    readonly property int maxVisible: 4

    // ── grouping: collapse concurrent toasts from the same app into one card ──
    // Returns one entry per group: a shallow copy of the group's newest toast (so every
    // field the delegate reads — n, accent, timeout, glyphCp, createdAt, cat — still works
    // unchanged) plus _members (all raw toasts in the group) and _count. Criticals get a
    // unique key so they never merge — they keep their sticky rose heartbeat + no-decay.
    function groupToasts(list) {
        if (!Config.notifGroup)
            return list.map(function(t){ return Object.assign({}, t, { _members: [t], _count: 1 }) })
        var byKey = {}, order = []
        for (var i = 0; i < list.length; i++) {
            var t = list[i]
            var k = (t.cat === "critical") ? ("crit:" + i)
                                           : ("app:" + ((t.n && t.n.appName) || "").toLowerCase())
            if (!(k in byKey)) { byKey[k] = { rep: t, members: [] }; order.push(k) }   // rep = newest (list is newest-first)
            byKey[k].members.push(t)
        }
        return order.map(function(k){
            var g = byKey[k]
            return Object.assign({}, g.rep, { _members: g.members, _count: g.members.length })
        })
    }
    readonly property var groups: groupToasts(root.toasts)
    // shared phase clock for the card-life shader — only ticks while a sticky
    // (critical) toast is burning
    readonly property bool anySticky: groups.some(function(g){ return g.timeout === 0 })
    property real lifeTime: 0
    NumberAnimation on lifeTime {
        from: 0; to: 628.3185; duration: 700000
        loops: Animation.Infinite
        running: root.anySticky && Motion.on
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        imageSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        onNotification: function(n) {
            var cat = root.categorize(n)
            var meta = root.catMeta[cat]
            // history: always (snapshot)
            JournalState.add({
                appName: n.appName || "", summary: n.summary || "", body: n.body || "",
                category: cat, accent: meta.accent, glyphCp: meta.cp, image: n.image || "",
                time: Date.now(), read: false
            })
            // toast suppression — critical bypasses DND + fullscreen
            var crit = cat === "critical"
            if (!crit && (LunarConsoleState.dndEffective || root.fullscreenActive())) return
            n.tracked = true
            // if the sender closes the notification (or it dies server-side), drop the
            // toast too - a dead entry otherwise lingers as a blank card whose input
            // region blocks clicks in the top-right corner forever
            if (n.closed && n.closed.connect)
                n.closed.connect(function() { root.toasts = root.toasts.filter(function(t){ return t.n !== n }) })
            var list = root.toasts.slice()
            // scale non-persistent timeouts by the user's notification-duration setting
            var tmo = meta.timeout > 0 ? Math.round(meta.timeout * (Config.notifScale > 0 ? Config.notifScale : 1)) : 0
            list.unshift({ n: n, cat: cat, accent: meta.accent, glyphCp: meta.cp, timeout: tmo, createdAt: Date.now() })
            if (list.length > root.maxVisible) {           // overflow stays in the Journal only
                var dropped = list.pop()
                if (dropped.n) dropped.n.dismiss()
            }
            root.toasts = list
            Sounds.play("toast")   // DND already returned above (critical bypasses)
        }
    }

    function removeToast(n) {
        root.toasts = root.toasts.filter(function(t){ return t.n !== n })
        if (n) n.dismiss()
    }
    // dismiss every toast in a group card at once (all four delegate dismissal paths route here)
    function dismissGroup(g) {
        var members = (g && g._members) ? g._members : [g]
        var ns = members.map(function(m){ return m.n })
        root.toasts = root.toasts.filter(function(t){ return ns.indexOf(t.n) < 0 })
        for (var i = 0; i < ns.length; i++) if (ns[i]) ns[i].dismiss()
    }
    // activate the window a notification came from — match its desktopEntry/appName against the
    // open toplevels (foreign-toplevel) and focus it. Lets a toast click focus the app even when
    // the notification provides no "default" action (most don't).
    function focusApp(n) {
        if (!n || !ToplevelManager || !ToplevelManager.toplevels) return false
        var key = ((n.desktopEntry || n.appName || "") + "").toLowerCase().replace(/\.desktop$/, "")
        if (key === "") return false
        var tls = ToplevelManager.toplevels.values
        for (var i = 0; i < tls.length; i++) {
            var aid = ((tls[i].appId || "") + "").toLowerCase()
            if (aid !== "" && (aid === key || aid.indexOf(key) >= 0 || key.indexOf(aid) >= 0)) {
                // real focus dispatch so the view follows across workspaces
                // (Wayland activate() doesn't switch with focus_on_activate off)
                var hts = Hyprland.toplevels ? Hyprland.toplevels.values : []
                for (var j = 0; j < hts.length; j++)
                    if (hts[j].wayland === tls[i] && hts[j].address) {
                        Quickshell.execDetached(["hyprctl", "dispatch",
                            "hl.dsp.focus({window=\"address:0x" + hts[j].address.replace(/^0x/, "") + "\"})"])
                        return true
                    }
                tls[i].activate(); return true
            }
        }
        return false
    }
    // clear-all: with motion on, each card plays its stardust burst in a staggered
    // cascade, then the model is wiped ONCE at the end — per-card removal would rebuild
    // the Repeater (array model) and cancel the pending stagger timers mid-sweep
    signal sweep()
    Timer { id: sweepFinish; onTriggered: root.wipeAll() }
    function clearAll() {
        if (Motion.on && root.groups.length > 0) {
            root.sweep()
            sweepFinish.interval = 60 * root.groups.length + 300
            sweepFinish.restart()
            return
        }
        wipeAll()
    }
    function wipeAll() {
        var list = root.toasts.slice()
        root.toasts = []
        for (var i = 0; i < list.length; i++) if (list[i].n) list[i].n.dismiss()
    }

    // age ticker
    property double now: Date.now()
    // age ticker only runs while toasts are on screen (triggeredOnStart refreshes
    // `now` the moment the first toast lands)
    Timer { interval: 15000; running: root.toasts.length > 0; repeat: true; triggeredOnStart: true
            onTriggered: {
                root.now = Date.now()
                // safety net: prune toasts whose Notification object was destroyed
                // (references to dead QObjects read as null)
                if (root.toasts.some(function(t){ return !t.n }))
                    root.toasts = root.toasts.filter(function(t){ return t.n })
            } }
    function ageText(ms) {
        var s = Math.max(0, Math.floor((root.now - ms) / 1000))
        if (s < 60) return Config.t("notif.ago_prefix") + s + Config.t("notif.ago_seconds")
        if (s < 3600) return Config.t("notif.ago_prefix") + Math.floor(s / 60) + Config.t("notif.ago_minutes")
        var d = new Date(ms)
        var hh = (d.getHours() < 10 ? "0" : "") + d.getHours()
        var mm = (d.getMinutes() < 10 ? "0" : "") + d.getMinutes()
        return (s < 86400 ? "" : Config.t("notif.ago_yesterday")) + hh + ":" + mm
    }

    // ── toast column + CTA pill ──────────────────────────────────────────────
    Column {
        id: stack
        anchors.top: parent.top; anchors.topMargin: 56
        anchors.right: parent.right; anchors.rightMargin: 24
        spacing: 12

        Repeater {
            model: root.groups
            delegate: Item {
                id: toast
                required property var modelData
                required property int index
                width: 350; height: 92
                property color accent: modelData.accent
                property bool sticky: modelData.timeout === 0
                property bool hovered: hover.hovered

                // shooting-star arrival: streaks in from the right along a shallow arc,
                // settling with a soft overshoot; x is also the swipe-to-dismiss axis
                x: Motion.on ? 120 : 30
                opacity: 0
                property real arcY: Motion.on ? -22 : 0
                property real tilt: Motion.on ? 2.5 : 0
                transform: [ Translate { y: toast.arcY }, Rotation { origin.x: toast.width; origin.y: toast.height / 2; angle: toast.tilt } ]
                Behavior on arcY { NumberAnimation { duration: 340; easing.type: Easing.OutBack } }
                Behavior on tilt { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
                Component.onCompleted: { x = 0; arcY = 0; tilt = 0; fadeIn.start(); if (!sticky) decay.start(); if (Motion.on) glintAnim.restart() }

                // one-shot corner glint as the card settles (after the arc lands)
                Text {
                    id: toastGlint
                    text: "✦"; color: "#ffffff"; opacity: 0; font.pixelSize: 12
                    x: toast.width - 22; y: 7; z: 6
                }
                ParallelAnimation {
                    id: glintAnim
                    SequentialAnimation {
                        PauseAnimation { duration: 300 }
                        NumberAnimation { target: toastGlint; property: "opacity"; to: 0.95; duration: 140; easing.type: Easing.OutCubic }
                        NumberAnimation { target: toastGlint; property: "opacity"; to: 0; duration: Motion.glintDur; easing.type: Easing.InCubic }
                    }
                    NumberAnimation { target: toastGlint; property: "scale"; from: 0.5; to: 1.5; duration: Motion.glintDur + 440 }
                }

                // critical fire — sticky toasts BURN rose (card-life: flickering rim
                // tongues, embers, a small plume) until acknowledged; replaces the
                // old breathing-rectangle heartbeat
                Image { id: toastRimSrc;  visible: false; anchors.fill: toastLife
                        source: Config.assetUrl("ui/toast-rim.png");  sourceSize: Qt.size(430, 172); asynchronous: true }
                Image { id: toastMaskSrc; visible: false; anchors.fill: toastLife
                        source: Config.assetUrl("ui/toast-mask.png"); sourceSize: Qt.size(430, 172); asynchronous: true }
                ShaderEffect {
                    id: toastLife
                    visible: toast.sticky && Motion.on && !toast.dying
                    anchors.fill: parent
                    anchors.margins: -40
                    z: 6
                    fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
                    blending: true
                    property real time: root.lifeTime
                    property real seed: toast.index
                    property real boost: 0.5
                    property real smokeAmp: 0
                    property real flash: 0
                    property real topExt: 0
                    property real surge: 1
                    property real fireAmp: 0.9
                    property real plumeAmp: 0.3
                    property color goldC: Theme.gold
                    property color starC: Theme.starlight
                    property color astralC: Theme.astral
                    property color crystalC: Theme.rose
                    property var rimTex: toastRimSrc
                    property var maskTex: toastMaskSrc
                }
                NumberAnimation on opacity { id: fadeIn; to: 1; duration: 180; easing.type: Easing.OutCubic }
                Behavior on x { enabled: !swipe.drag.active; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // stardust dismissal — the card dissolves into a small spark burst
                property bool dying: false
                property real burstP: 0
                function die() {
                    if (dying) return
                    if (!Motion.on) { root.dismissGroup(modelData); return }
                    dying = true; burstAnim.restart(); dieTimer.start()
                }
                NumberAnimation { id: burstAnim; target: toast; property: "burstP"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
                Timer { id: dieTimer; interval: 250; onTriggered: root.dismissGroup(toast.modelData) }
                // clear-all cascade: top card bursts first, the rest ripple after. Only the
                // visual burst — no dismissGroup here; root.wipeAll() removes everything at
                // the end so the Repeater isn't rebuilt mid-cascade
                Timer { id: sweepDelay; interval: 60 * toast.index
                        onTriggered: { if (!toast.dying) { toast.dying = true; burstAnim.restart() } } }
                Connections { target: root; function onSweep() { sweepDelay.restart() } }

                // comet tail — sparks fade behind the card as it streaks in
                Row {
                    visible: Motion.on
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.right; anchors.leftMargin: 8
                    spacing: 7
                    Repeater {
                        model: 5
                        Rectangle {
                            width: Math.max(2, 7 - index); height: width; radius: width / 2
                            color: toast.sticky ? Theme.rose : Theme.starlight
                            anchors.verticalCenter: parent.verticalCenter
                            opacity: 0
                            SequentialAnimation on opacity {
                                running: Motion.on
                                PauseAnimation { duration: index * 40 }
                                NumberAnimation { to: 0.85 - index * 0.13; duration: 90 }
                                NumberAnimation { to: 0; duration: 420 + index * 60; easing.type: Easing.InQuad }
                            }
                        }
                    }
                }

                // stardust sparks — fly outward from the card centre while it dissolves
                Item {
                    anchors.centerIn: parent
                    z: 5
                    visible: toast.dying
                    Repeater {
                        model: 8
                        Rectangle {
                            property real ang: index * 45 * Math.PI / 180
                            width: 4; height: 4; radius: 2
                            color: toast.accent
                            x: 70 * toast.burstP * Math.cos(ang) - 2
                            y: 44 * toast.burstP * Math.sin(ang) - 2
                            opacity: 0.9 * (1 - toast.burstP)
                        }
                    }
                }

                HoverHandler { id: hover }
                // swipe right to dismiss (drag past 110px → out; else snap back)
                MouseArea {
                    id: swipe
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    drag.target: toast; drag.axis: Drag.XAxis; drag.minimumX: 0; drag.maximumX: 400
                    property real grabX: 0
                    // right-click dismisses on PRESS — routing it through onClicked let the
                    // swipe-drag steal it (any ≥6px wiggle swallowed the click)
                    onPressed: function(e) {
                        grabX = toast.x
                        if (e.button === Qt.RightButton) { toast.die(); e.accepted = true }
                    }
                    onReleased: {
                        if (toast.x > 110) { toast.x = 420; offTimer.start() }
                        else toast.x = 0
                    }
                    onClicked: function(e) {
                        if (Math.abs(toast.x - grabX) > 6) return   // was a drag, not a click
                        if (toast.dying) return
                        var n = toast.modelData.n
                        if (e.button === Qt.RightButton) { toast.die(); return }   // right-click → stardust dismiss
                        var acts = n.actions, invoked = false
                        if (acts && acts.length) { for (var i=0;i<acts.length;i++) if (acts[i].identifier === "default") { acts[i].invoke(); invoked = true; break } }
                        if (!invoked) root.focusApp(n)   // no default action → focus the originating window
                        toast.die()
                    }
                }
                Timer { id: offTimer; interval: 180; onTriggered: root.dismissGroup(toast.modelData) }
                // auto-dismiss (paused while hovered); sticky never starts
                Timer {
                    id: decay; interval: modelData.timeout; running: false
                    onTriggered: if (!toast.hovered) toast.die()
                }
                onHoveredChanged: {
                    if (sticky) return
                    if (hovered) decay.stop()
                    else { decay.start(); decayAnim.restart() }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.tint(Theme.midnight, 0.92)
                    border.color: Qt.rgba(toast.accent.r, toast.accent.g, toast.accent.b, 0.47); border.width: Ornaments.engraved ? 0 : 1
                    // dissolve while the stardust flies
                    scale: 1 - 0.18 * toast.burstP
                    opacity: 1 - toast.burstP

                    // slim baked gold frame (nine-patch) over the accent border
                    // engraved set: slim engraved frame, an hour scale down the left edge and a
                    // star at the corner (the category accent stays on its own bar)
                    Engraved {
                        visible: Ornaments.engraved
                        anchors.fill: parent
                        piece: "small-frame-10"; mode: "nine"; border: 30; margin: 5
                        opacity: 0.95
                    }
                    Engraved {
                        visible: Ornaments.engraved
                        x: 4; y: 16; width: 8; height: 60
                        piece: "toast-scale"; mode: "nine"; border: 0; tile: "repeat"   // 5 whole 12 px tiles
                        opacity: 0.8
                    }
                    Glint { visible: Ornaments.engraved; x: -width / 2 + 3; y: -height / 2 + 3; size: 8; seed: index * 7 + 3 }
                    BorderImage {
                        anchors.fill: parent
                        visible: !Ornaments.engraved
                        source: Config.assetUrl("ui/toast-frame.png")
                        border { left: 32; top: 32; right: 32; bottom: 32 }
                        horizontalTileMode: BorderImage.Stretch
                        verticalTileMode: BorderImage.Stretch
                        smooth: true
                        opacity: 0.85
                    }

                    // the card's horizon: a faint glow in tonight's colours (the wall clock's hour,
                    // like the bar), breathing slowly — still when motion is off or behind games
                    Rectangle {
                        id: horizonGlow
                        anchors.fill: parent; radius: parent.radius
                        readonly property color hem: SkyHours.clock.hem
                        readonly property color tip: SkyHours.clock.tip
                        gradient: Gradient {
                            GradientStop { position: 0.35; color: "transparent" }
                            GradientStop { position: 0.85; color: Qt.rgba(horizonGlow.tip.r, horizonGlow.tip.g, horizonGlow.tip.b, 0.07) }
                            GradientStop { position: 1.0;  color: Qt.rgba(horizonGlow.hem.r, horizonGlow.hem.g, horizonGlow.hem.b, 0.20) }
                        }
                        opacity: 0.85
                        SequentialAnimation on opacity {
                            running: Motion.on && !Effects.gamesActive && toast.visible
                            loops: Animation.Infinite
                            NumberAnimation { to: 1.0;  duration: 2600; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0.6;  duration: 2600; easing.type: Easing.InOutSine }
                        }
                    }

                    // accent left bar
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 6 }
                        anchors.leftMargin: Ornaments.engraved ? 11 : 6       // engraved: right of the hour scale
                        width: Ornaments.engraved ? 2 : 4; radius: width / 2; color: toast.accent
                    }
                    Engraved {      // engraved set: the icon sits in a ticked dial
                        visible: Ornaments.engraved
                        anchors.centerIn: medallion
                        width: 44; height: 44
                        piece: "dial-44"
                    }

                    // icon medallion (image → .desktop icon → category glyph)
                    Rectangle {
                        id: medallion
                        x: 18; anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 32; radius: 16
                        color: Theme.indigo
                        border.color: toast.accent; border.width: 1
                        clip: true
                        property string iconSrc: {
                            if (modelData.n.image) return modelData.n.image
                            var de = modelData.n.desktopEntry || modelData.n.appName || ""
                            var e = DesktopEntries.heuristicLookup(de)
                            if (e && e.icon) return Config.iconUrl(e.icon)
                            if (modelData.n.appIcon) return Config.iconUrl(modelData.n.appIcon)
                            return ""
                        }
                        Image {
                            anchors.fill: parent; anchors.margins: 3
                            source: medallion.iconSrc; fillMode: Image.PreserveAspectFit; smooth: true
                            visible: medallion.iconSrc !== "" && status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: medallion.iconSrc === "" || parent.children[0].status !== Image.Ready
                            text: String.fromCharCode(modelData.glyphCp)
                            color: toast.accent; font.pixelSize: 15; font.family: Theme.fontSans; font.weight: Font.Bold
                        }
                    }

                    // text column
                    Item {
                        anchors { left: medallion.right; leftMargin: 10; right: parent.right; rightMargin: 12; top: parent.top; topMargin: 10; bottom: parent.bottom; bottomMargin: 10 }

                        Text {
                            id: slug
                            anchors.left: parent.left; anchors.top: parent.top
                            text: (modelData.n.appName || "").toUpperCase()
                            color: toast.accent; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 0.5
                            width: parent.width - 70; elide: Text.ElideRight
                        }
                        Text {
                            anchors.right: parent.right; anchors.top: parent.top
                            visible: !toast.hovered
                            text: root.ageText(modelData.createdAt)
                            color: Theme.tint(Theme.cyan, 0.63); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                        }
                        Text {
                            id: title
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: slug.bottom; anchors.topMargin: 2
                            text: modelData.n.summary || ""
                            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                        Text {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: title.bottom; anchors.topMargin: 1
                            anchors.rightMargin: toast.modelData._count > 1 ? 64 : 0   // clear the "+N" chip
                            visible: !actionRow.visible
                            text: modelData.n.body || ""
                            color: Theme.tint(Theme.cyan, 0.82); font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                            elide: Text.ElideRight; maximumLineCount: 1
                        }
                        // action chips (up to 2)
                        Row {
                            id: actionRow
                            anchors.left: parent.left; anchors.bottom: parent.bottom
                            spacing: 6
                            visible: modelData.n.actions && modelData.n.actions.length > 0
                            Repeater {
                                model: modelData.n.actions ? modelData.n.actions.slice(0, 2) : []
                                Rectangle {
                                    height: 20; width: chipText.implicitWidth + 16; radius: 10
                                    color: Qt.rgba(toast.accent.r, toast.accent.g, toast.accent.b, 0.18)
                                    border.color: toast.accent; border.width: 1
                                    Text {
                                        id: chipText; anchors.centerIn: parent
                                        text: modelData.text || modelData.identifier || Config.t("notif.action_fallback")
                                        color: toast.accent; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { modelData.invoke(); toast.die() }
                                    }
                                }
                            }
                        }
                        // "+N more" chip — stacked toasts from this app; opens the Journal
                        Rectangle {
                            visible: toast.modelData._count > 1
                            anchors { right: parent.right; bottom: parent.bottom }
                            height: 18; width: moreText.implicitWidth + 14; radius: 9
                            color: Qt.rgba(toast.accent.r, toast.accent.g, toast.accent.b, 0.18)
                            border.color: toast.accent; border.width: 1
                            Text {
                                id: moreText; anchors.centerIn: parent
                                text: "+" + (toast.modelData._count - 1) + Config.t("notif.group_more")
                                color: toast.accent; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: JournalState.toggle() }
                        }
                    }

                    // shrinking decay line (bottom)
                    Rectangle {
                        id: decayLine
                        anchors.bottom: parent.bottom; anchors.bottomMargin: 1
                        anchors.left: parent.left; anchors.leftMargin: 12
                        height: 2; radius: 1
                        width: parent.width - 24
                        opacity: toast.hovered ? 1 : 0.8
                        color: toast.accent
                        Behavior on opacity { NumberAnimation { duration: 100 } }
                        NumberAnimation {
                            id: decayAnim
                            target: decayLine; property: "width"; to: 0
                            duration: toast.sticky ? 0 : modelData.timeout
                            running: !toast.sticky && !toast.hovered
                        }
                    }

                    // close × (on hover)
                    Rectangle {
                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 6
                        width: 18; height: 18; radius: 9
                        color: Qt.rgba(0,0,0,0.3)
                        visible: toast.hovered
                        Text { anchors.centerIn: parent; text: "×"; color: Theme.moonstone; font.pixelSize: 14 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: toast.die() }
                    }

                }
            }
        }

        // ── Journal des quêtes CTA pill — only while toasts are on screen.
        // (It used to show whenever ANY history existed, so it sat on the screen
        // permanently — the "notification that never leaves".)
        Rectangle {
            id: ctaPill
            width: 350; height: 38; radius: 19
            // fades/slides with the toasts instead of popping while they arc in
            property bool on: root.toasts.length > 0 && JournalState.model.count > 0
            visible: opacity > 0.01
            opacity: on ? 1 : 0
            transform: Translate {
                y: ctaPill.on ? 0 : 8
                Behavior on y { enabled: Motion.on; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 220 } }
            color: Theme.tint(Theme.midnight, 0.78)
            border.color: Theme.tint(Theme.gold, 0.47); border.width: 1
            Row {
                anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text { text: String.fromCharCode(0x2726); color: Theme.gold; font.pixelSize: Theme.textMD; anchors.verticalCenter: parent.verticalCenter }
                Text { text: Config.t("notif.journal_cta"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                text: JournalState.unread + Config.t("notif.unread_suffix") + "  →"
                color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: JournalState.toggle() }
        }
    }
}
