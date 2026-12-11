import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Workspace selector — Espaces de travail (workspace-selector-redesign, supersedes §4.7 +
// the cluster overview). Orrery-style disc: workspace shards orbit the rim, the centre
// alidade shows the selected workspace's window list. Active (gold) vs selected (starlight)
// are distinct. Shows the FOCUSED monitor's workspaces (pinned per-monitor here).
// Phase 3. Deferred: drag-window-to-shard, shard reorder, screencopy previews.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:overview"

    IpcHandler { target: "overview"; function toggle(): void { root.toggle() } }
    GlobalShortcut { name: "overviewToggle"; onPressed: root.toggle() }
    Connections {
        target: ModalState
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "overview" && root.visible) root.close() }
    }

    property string mon: "DP-2"            // focused monitor (set on open)
    property int activeWs: -1
    property int selectedWs: -1
    property var clientsByWs: ({})          // wsId -> [{cls,title,addr,fhid}]
    property int clientsRev: 0

    readonly property var wsList: {
        var l = Workspaces.byMon[mon] || []
        var ids = []; for (var i=0;i<l.length;i++) ids.push(l[i].id)
        ids.sort(function(a,b){ return a-b }); return ids
    }
    function wsObj(id) { var l = Workspaces.byMon[mon] || []; for (var i=0;i<l.length;i++) if (l[i].id===id) return l[i]; return null }
    function winsFor(id) { return clientsByWs[id] || [] }
    // hyprctl client address → Wayland Toplevel (for ScreencopyView thumbnails)
    function toplevelFor(addr) {
        if (!addr) return null
        var a = ("" + addr).replace("0x", "")
        var hts = Hyprland.toplevels ? Hyprland.toplevels.values : []
        for (var i = 0; i < hts.length; i++)
            if (("" + hts[i].address).replace("0x", "") === a) return hts[i].wayland
        return null
    }
    function roman(n) { var m=[[10,"X"],[9,"IX"],[5,"V"],[4,"IV"],[1,"I"]],r=""; for(var i=0;i<m.length;i++) while(n>=m[i][0]){r+=m[i][1];n-=m[i][0]} return r||"·" }
    function sigil(cls) { var h=0x811c9dc5; cls=cls||""; for(var i=0;i<cls.length;i++){h^=cls.charCodeAt(i);h=(h*0x01000193)>>>0} return "sigil-0"+((h%6)+1)+".svg" }

    function open() {
        // Workspaces is reactive (self-updates from Hyprland's event socket) — no refresh needed.
        closeAnim.stop(); eclipseGlow = 0
        meta.running = true
        ModalState.requestOpen("overview"); visible = true; anim.restart(); keySink.forceActiveFocus()
    }
    function close() { if (closeAnim.running) return; anim.stop(); ModalState.released("overview"); closeAnim.start() }
    function toggle(){ (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed
    function selectIndex(i) { if (wsList.length) selectedWs = wsList[(i % wsList.length + wsList.length) % wsList.length] }
    function step(d) { var i = wsList.indexOf(selectedWs); selectIndex((i<0?0:i)+d) }
    // Lua Hyprland: `dispatch workspace N` is parsed as Lua and errors; the working form is
    // hl.dsp.focus({workspace="N"}) (also creates N on demand, pinned to its monitor by rule).
    function gotoWs(id) { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({workspace=\"" + id + "\"})"]) }
    function commit() { if (selectedWs>0) gotoWs(selectedWs); close() }
    // next free workspace id in this monitor's pinned 10-block (DP-2 → 1-10, DP-1 → 11-20)
    function nextFreeWs() {
        var base = Math.floor((Math.max(activeWs, 1) - 1) / 10) * 10 + 1
        for (var i = base; i < base + 10; i++) if (wsList.indexOf(i) < 0) return i
        return -1
    }
    function createWs() { var n = nextFreeWs(); if (n > 0) gotoWs(n); close() }

    // ── drag-window-to-shard ──
    property var dragWin: null            // {cls,title,addr} being dragged
    property real dragX: 0                // cursor in disc coords
    property real dragY: 0
    property int dropWs: -1               // shard under cursor; -1 none · -2 = add-shard
    function moveWinToWs(addr, wsId) {
        // Lua-Hyprland: classic `movetoworkspacesilent` is parsed as Lua and errors; the working
        // form is the friendly dispatch API with a window selector. `follow=false` keeps the view
        // put (don't yank the user to the target workspace) — verified live (silent=true is ignored).
        Quickshell.execDetached(["hyprctl", "dispatch",
            "hl.dsp.window.move({workspace=\"" + wsId + "\", window=\"address:" + addr + "\", follow=false})"])
        meta.running = true               // refresh the client lists
    }
    signal winDropped(int ws, real dx, real dy)   // a window actually landed on a shard
    function dropWindow() {
        if (dragWin) {
            if (dropWs > 0 && dropWs !== selectedWs) { moveWinToWs(dragWin.addr, dropWs); winDropped(dropWs, dragX, dragY) }
            else if (dropWs === -2) { var n = nextFreeWs(); if (n > 0) { moveWinToWs(dragWin.addr, n); winDropped(-2, dragX, dragY) } }
        }
        dragWin = null; dropWs = -1; dragVX = 0
    }
    property real dragVX: 0               // horizontal drag velocity → ghost tilt
    // nearest shard centre (r=210) to a point in disc coords → wsId, -2 for add-shard, or -1
    function shardAt(dx, dy) {
        var n = wsList.length, best = -1, bestD = 42*42
        for (var i=0; i<=n; i++) {
            var ang = (i / (n + 1)) * 360
            var sxp = 260 + 210 * Math.sin(ang*Math.PI/180)
            var syp = 260 - 210 * Math.cos(ang*Math.PI/180)
            var ddx = dx - sxp, ddy = dy - syp, d2 = ddx*ddx + ddy*ddy
            if (d2 < bestD) { bestD = d2; best = (i === n) ? -2 : wsList[i] }
        }
        return best
    }

    Process {
        id: meta
        command: ["sh","-c","echo \"{\\\"m\\\":$(hyprctl -j monitors),\\\"c\\\":$(hyprctl -j clients)}\""]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ meta.buf += t } }
        onExited: function() {
            try {
                var d = JSON.parse(meta.buf)
                for (var i=0;i<d.m.length;i++) if (d.m[i].focused) { root.mon = d.m[i].name; root.activeWs = d.m[i].activeWorkspace.id }
                var by = {}
                for (var j=0;j<d.c.length;j++){ var c=d.c[j]; var w=c.workspace?c.workspace.id:-1; if(w<=0) continue; if(!by[w]) by[w]=[]; by[w].push({cls:c.class||c.initialClass||"?", title:c.title||"", addr:c.address, fhid:c.focusHistoryID}) }
                for (var k in by) by[k].sort(function(a,b){ return a.fhid - b.fhid })
                root.clientsByWs = by; root.clientsRev++
                if (root.selectedWs <= 0 || root.wsList.indexOf(root.selectedWs) < 0) root.selectedWs = root.activeWs
            } catch(e) {}
            meta.buf = ""
        }
    }

    property real prog: 0
    // disc-family duration (was a short 300ms) — gives the shard cascade room to breathe
    NumberAnimation { id: anim; target: root; property: "prog"; from: 0; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Easing.OutCubic }
    // window-list cascade clock — re-runs when the disc opens AND when the selected shard changes
    property real winReveal: 1
    onSelectedWsChanged: bumpWinReveal()
    onProgChanged: if (prog === 0) winReveal = 0
    onVisibleChanged: if (visible) bumpWinReveal()
    function bumpWinReveal() { if (!Motion.on) { winReveal = 1; return } winReveal = 0; winRevealAnim.restart() }
    NumberAnimation { id: winRevealAnim; target: root; property: "winReveal"; from: 0; to: 1; duration: Motion.summonDur; easing.type: Easing.Linear }
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
    // shared phase clock for the card-life shader (0 -> 200 pi wraps seamlessly)
    property real lifeTime: 0
    NumberAnimation on lifeTime {
        from: 0; to: 628.3185; duration: 700000
        loops: Animation.Infinite
        running: root.visible && Motion.on
    }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: 0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: 1; duration: Math.round(Motion.eclipseDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.eclipseDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        ScriptAction { script: root.visible = false }
    }

    MouseArea { anchors.fill: parent; onClicked: root.close() }
    HoverHandler { id: parHover; enabled: root.visible && Motion.on }
    Binding { target: ModalState; property: "parX"; value: parHover.hovered ? (parHover.point.position.x / root.width - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: parHover.hovered ? (parHover.point.position.y / root.height - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Item {
        id: keySink; focus: true
        Keys.onPressed: function(e) {
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Right) { CarouselManager.next(); e.accepted = true; return }
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Left)  { CarouselManager.prev(); e.accepted = true; return }
            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
            else if (e.key === Qt.Key_Left)  { root.step(-1); e.accepted = true }
            else if (e.key === Qt.Key_Right) { root.step(1);  e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.commit(); e.accepted = true }
            else if (e.key === Qt.Key_Home) { if (root.wsList.length) root.selectedWs = root.wsList[0]; e.accepted = true }
            else if (e.key === Qt.Key_End)  { if (root.wsList.length) root.selectedWs = root.wsList[root.wsList.length-1]; e.accepted = true }
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) { var n=e.key-Qt.Key_0; if (root.wsList.length>=n) root.selectedWs = root.wsList[n-1]; e.accepted = true }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("workspaces")

    // ── title + status ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 345; spacing: 2; opacity: root.prog
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("workspaces.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 22; font.weight: Theme.serifTitleWeight }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            property int occ: { var n=0; for(var i=0;i<root.wsList.length;i++) if (root.winsFor(root.wsList[i]).length>0) n++; return n }
            property int tot: { root.clientsRev; var n=0; for(var k in root.clientsByWs) n+=root.clientsByWs[k].length; return n }
            text: (occ + "/" + root.wsList.length + Config.t("workspaces.status_spaces") + tot + Config.t("workspaces.status_windows_active") + root.roman(root.activeWs))
            color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2
        }
    }

    // ════════════════════ disc ════════════════════
    Item {
        id: disc
        // opening surge — a gold flare laps the rim as the disc summons (card-life)
        DiscSurge { anchors.fill: parent; trigger: root.visible; z: 60 }
        anchors.centerIn: parent
        width: 520; height: 520
        // open: gentle settle · close: collapse toward the centre (eclipse)
        scale: (0.94 + root.prog*0.06) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
        opacity: root.prog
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
                angle: CarouselManager.tiltFor("overview")
            }
        ]
        function px(r, deg) { return 260 + r * Math.sin(deg*Math.PI/180) }
        function py(r, deg) { return 260 - r * Math.cos(deg*Math.PI/180) }

        Repeater {
            model: [105, 165, 210]
            Rectangle { anchors.centerIn: parent; width: modelData*2; height: width; radius: width/2; color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
        }
        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor }
        DiscCrown { discSize: 520; prog: root.prog; hourIndex: CarouselManager.indexOf("overview"); z: -1 }
        Rectangle { visible: decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        Item {
            anchors.centerIn: parent; width: 516; height: 516
            RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
            Repeater { model: 72; Rectangle { width: 1; height: index%6===0?6:3; color: Theme.tint(Theme.gold, index%6===0?0.5:0.25); x: 258-width/2; y: 0; transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } } }
        }

        // ── workspace shards (orbit r=210) ──
        Repeater {
            model: root.wsList.length + 1   // +1 = the "Nouvel espace" pseudo-shard
            Item {
                id: shard
                property bool isAdd: index === root.wsList.length
                property int wsId: isAdd ? -1 : root.wsList[index]
                property bool isActive: !isAdd && wsId === root.activeWs
                property bool isSelected: !isAdd && wsId === root.selectedWs
                property bool dropTarget: root.dragWin !== null && (isAdd ? root.dropWs === -2 : root.dropWs === wsId)
                property int winCount: { root.clientsRev; return isAdd ? 0 : root.winsFor(wsId).length }
                property real ang: (index / (root.wsList.length + 1)) * 360
                property real lift: 0
                SequentialAnimation on lift {
                    running: root.visible; loops: Animation.Infinite
                    NumberAnimation { to: 3; duration: 2200 + (index*131)%1600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -3; duration: 2200 + (index*131)%1600; easing.type: Easing.InOutSine }
                }
                // landing pop when a window is dropped onto this shard
                property real dropPop: 1
                Connections {
                    target: root
                    function onWinDropped(ws, dx, dy) {
                        if (Motion.on && ((shard.isAdd && ws === -2) || ws === shard.wsId)) dropPopAnim.restart()
                    }
                }
                SequentialAnimation { id: dropPopAnim
                    NumberAnimation { target: shard; property: "dropPop"; to: 1.28; duration: 110; easing.type: Easing.OutCubic }
                    NumberAnimation { target: shard; property: "dropPop"; to: 1.0; duration: 260; easing.type: Easing.OutBack }
                }
                // constellation-forming entrance — each shard sweeps into orbit on its beat
                Cascade { id: shCas; index: index; progress: root.prog; lead: 0.15; beat: 0.06; span: 0.5 }
                opacity: shCas.p
                property real sc: (isActive ? 1.2 : ((dropTarget || hov.hovered) ? 1.12 : 1.0)) * (0.7 + 0.3 * shCas.p)
                Behavior on sc { NumberAnimation { duration: 140 } }
                x: disc.px(((isActive ? 205 : 210) + lift) * (0.88 + 0.12 * shCas.p), ang); y: disc.py(((isActive ? 205 : 210) + lift) * (0.88 + 0.12 * shCas.p), ang)

                Rectangle {
                    visible: shard.isActive
                    anchors.centerIn: hex; width: 80; height: 80; radius: 40
                    color: Theme.tint(Theme.gold, 0.16); z: -1
                    scale: breath
                    property real breath: 1
                    SequentialAnimation on breath { running: shard.isActive && root.visible; loops: Animation.Infinite
                        NumberAnimation { to: 1.06; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0;  duration: 1800; easing.type: Easing.InOutSine } }
                }

                Item {
                    id: hex
                    width: 46; height: 64; x: -23; y: -32
                    scale: shard.sc * shard.dropPop
                    HoverHalo { hovered: hov.hovered; tint: shard.isActive ? Theme.gold : Theme.crystal; pad: 7; strength: 0.30 }

                    // living rim (card-life): the ACTIVE workspace's crystal burns
                    // gently; a flare laps the hex when a window is dropped on it
                    // or the selection steps onto it
                    property real surgeP: 1
                    NumberAnimation { id: shardSurge; target: hex; property: "surgeP"; from: 0; to: 1
                                      duration: 600; easing.type: Easing.OutQuad }
                    Connections {
                        target: shard
                        function onIsSelectedChanged() { if (shard.isSelected && root.visible && Motion.on) shardSurge.restart() }
                    }
                    Connections {
                        target: root
                        function onWinDropped(ws, dx, dy) {
                            if (Motion.on && ws === shard.wsId) shardSurge.restart()
                        }
                    }
                    property real fireOn: shard.isActive ? 0.55 : 0
                    Behavior on fireOn { NumberAnimation { duration: 300 } }
                    Image { id: shardRimSrc;  visible: false; anchors.fill: shardLife
                            source: Config.assetUrl("ui/shard-rim.png");  sourceSize: Qt.size(94, 112); asynchronous: true }
                    Image { id: shardMaskSrc; visible: false; anchors.fill: shardLife
                            source: Config.assetUrl("ui/shard-mask.png"); sourceSize: Qt.size(94, 112); asynchronous: true }
                    ShaderEffect {
                        id: shardLife
                        anchors.centerIn: parent
                        width: 94; height: 112
                        visible: hex.fireOn > 0.01 || shardSurge.running
                        z: 2
                        fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
                        blending: true
                        property real time: root.lifeTime
                        property real seed: index
                        property real boost: 0.3
                        property real smokeAmp: 0
                        property real flash: 0
                        property real topExt: 0
                        property real surge: hex.surgeP
                        property real fireAmp: hex.fireOn
                        property real plumeAmp: 0.3 * hex.fireOn
                        property color goldC: Theme.gold
                        property color starC: Theme.starlight
                        property color astralC: Theme.astral
                        property color crystalC: Theme.crystal
                        property var rimTex: shardRimSrc
                        property var maskTex: shardMaskSrc
                    }
                    Shape {
                        anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: shard.isAdd ? Theme.tint(Theme.indigo, 0.4)
                                     : shard.isActive ? Qt.rgba(0.11,0.16,0.36,0.92)
                                     : shard.winCount===0 ? Qt.rgba(0.06,0.09,0.22,0.65) : Theme.tint(Theme.indigo, 0.86)
                            strokeColor: shard.dropTarget ? Theme.gold
                                       : shard.isAdd ? Theme.tint(Theme.gold, 0.55)
                                       : shard.isActive ? Theme.gold : shard.isSelected ? Theme.starlight
                                       : shard.winCount===0 ? Theme.tint(Theme.cyan, 0.32) : Theme.tint(Theme.cyan, 0.65)
                            strokeWidth: (shard.isActive || shard.isSelected || shard.dropTarget) ? 2 : 1
                            startX: 23; startY: 0
                            PathLine { x: 46; y: 16 }
                            PathLine { x: 46; y: 48 }
                            PathLine { x: 23; y: 64 }
                            PathLine { x: 0;  y: 48 }
                            PathLine { x: 0;  y: 16 }
                            PathLine { x: 23; y: 0 }
                        }
                    }
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: shard.isAdd ? "+" : root.roman(shard.wsId)
                            color: shard.isAdd ? Theme.tint(Theme.gold, 0.8)
                                 : shard.isActive ? Theme.gold : (shard.winCount===0 ? Theme.tint(Theme.moonstone, 0.6) : Theme.moonstone)
                            font.family: Theme.fontSerif; font.pixelSize: shard.isAdd ? 20 : 15; font.weight: Theme.serifTitleWeight
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter; spacing: 2
                            Repeater {
                                model: Math.min(4, shard.winCount)
                                Rectangle { width: 3; height: 3; radius: 1.5; color: shard.isActive ? Theme.gold : Theme.crystal }
                            }
                            Text {
                                visible: shard.winCount > 4
                                text: "+" + (shard.winCount-4); color: shard.isActive ? Theme.gold : Theme.crystal
                                font.family: Theme.fontMono; font.pixelSize: Theme.textXS; anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }
                HoverHandler { id: hov }
                Text {
                    property string nm: { if (shard.isAdd) return Config.t("workspaces.new_space"); var o=root.wsObj(shard.wsId); return (o && o.name && isNaN(parseInt(o.name))) ? o.name.toUpperCase() : "" }
                    visible: nm !== ""
                    text: nm
                    color: shard.isActive ? Theme.gold : (shard.isSelected ? Theme.starlight : Theme.textSecondary)
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1
                    x: disc.px(248, shard.ang) - width/2 - shard.x; y: disc.py(248, shard.ang) - height/2 - shard.y
                }
                MouseArea {
                    anchors.centerIn: hex; width: 54; height: 70
                    acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                    onClicked: function(e) {
                        if (shard.isAdd) { root.createWs(); return }
                        if (e.button === Qt.RightButton) root.selectedWs = shard.wsId
                        else { root.selectedWs = shard.wsId; root.commit() }
                    }
                }
            }
        }

        // ── centre alidade ──
        Column {
            anchors.centerIn: parent; width: 250; spacing: 5
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("workspaces.space_label") + root.roman(root.selectedWs); color: Theme.tint(Theme.gold, 0.85); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 2; font.weight: Font.Bold }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                property var o: root.wsObj(root.selectedWs)
                text: (o && o.name && isNaN(parseInt(o.name))) ? o.name : (Config.t("workspaces.space_prefix") + root.selectedWs)
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 24; font.weight: Theme.serifTitleWeight
            }
            Rectangle { width: 160; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.35) }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter; width: 230; spacing: 5
                Text {
                    visible: { root.clientsRev; return root.winsFor(root.selectedWs).length === 0 }
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Config.t("workspaces.empty_space"); color: Theme.tint(Theme.cyan, 0.78); font.family: Theme.fontSerif; font.pixelSize: Theme.textMD
                }
                Repeater {
                    model: { root.clientsRev; return Math.min(7, root.winsFor(root.selectedWs).length) }
                    Item {
                        id: winRow
                        width: 230; height: 40
                        property var win: root.winsFor(root.selectedWs)[index] || ({})
                        property bool focused: win.fhid === 0
                        property bool dragging: root.dragWin !== null && root.dragWin.addr === win.addr
                        Cascade { id: winCas; index: index; progress: root.winReveal; beat: 0.06 }
                        opacity: (dragging ? 0.35 : 1) * winCas.p
                        transform: Translate { x: (1 - winCas.p) * -8 }
                        Row {
                            anchors.fill: parent; spacing: 8
                            // window thumbnail (frozen; live while hovered) — sigil fallback
                            Item {
                                width: 60; height: 34; anchors.verticalCenter: parent.verticalCenter
                                Rectangle {
                                    anchors.fill: parent; radius: 6; color: Theme.tint(Theme.midnight, 0.6)
                                    border.color: winRow.focused ? Theme.tint(Theme.gold, 0.7) : Theme.tint(Theme.crystal, 0.35)
                                    border.width: 1
                                }
                                Loader {
                                    id: thumbLoader
                                    anchors.fill: parent; anchors.margins: 1
                                    active: root.visible
                                    source: Qt.resolvedUrl("ArcanumPreview.qml")
                                }
                                Binding { target: thumbLoader.item; property: "win"; value: root.toplevelFor(winRow.win.addr); when: thumbLoader.status === Loader.Ready }
                                Binding { target: thumbLoader.item; property: "sel"; value: rowMouse.containsMouse; when: thumbLoader.status === Loader.Ready }
                                Binding { target: thumbLoader.item; property: "revealed"; value: true; when: thumbLoader.status === Loader.Ready }
                                Binding { target: thumbLoader.item; property: "rectRadius"; value: 5; when: thumbLoader.status === Loader.Ready }
                                Image {
                                    anchors.centerIn: parent
                                    width: 18; height: 18
                                    visible: !(thumbLoader.item && thumbLoader.item.showing)
                                    source: Qt.resolvedUrl("../assets/" + root.sigil(winRow.win.cls)); smooth: true
                                    opacity: winRow.focused ? 1 : 0.7
                                }
                            }
                            Column {
                                width: 160; spacing: 0; anchors.verticalCenter: parent.verticalCenter
                                Text { text: winRow.win.cls || "?"; color: winRow.focused ? Theme.moonstone : Theme.tint(Theme.cyan, 0.85); font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.Bold; width: parent.width; elide: Text.ElideRight }
                                Text { text: winRow.win.title || ""; color: winRow.focused ? Theme.gold : Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; width: parent.width; elide: Text.ElideRight }
                            }
                        }
                        // drag the window onto a shard to move it there
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            property bool armed: false
                            onPressed: function(e) { armed = true; e.accepted = true }
                            onPositionChanged: function(e) {
                                if (!armed || !winRow.win.addr) return
                                if (!root.dragWin) root.dragWin = winRow.win
                                var p = mapToItem(disc, e.x, e.y)
                                root.dragVX = p.x - root.dragX
                                root.dragX = p.x; root.dragY = p.y
                                root.dropWs = root.shardAt(p.x, p.y)
                            }
                            onReleased: function(e) { armed = false; if (root.dragWin) root.dropWindow() }
                            onCanceled: function(e) { armed = false; root.dragWin = null; root.dropWs = -1 }
                        }
                    }
                }
                Text {
                    visible: { root.clientsRev; return root.winsFor(root.selectedWs).length > 7 }
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "+ " + (root.winsFor(root.selectedWs).length - 7) + Config.t("workspaces.more_windows")
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                }
            }
            Rectangle { width: 160; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.35); visible: { root.clientsRev; return root.winsFor(root.selectedWs).length > 0 } }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: { root.clientsRev; var n = root.winsFor(root.selectedWs).length; return n>0 ? (n + Config.t("workspaces.windows_join_hint")) : Config.t("workspaces.activate_hint") }
                color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1
            }
        }

        // ── drag ghost — chip following the cursor while dragging a window ──
        Item {
            visible: root.dragWin !== null
            x: root.dragX; y: root.dragY; z: 100
            // lean into the motion, settle upright when the pointer rests
            rotation: Math.max(-9, Math.min(9, root.dragVX * 1.4))
            Behavior on rotation { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Rectangle {
                x: 8; y: -12; width: ghostRow.width + 16; height: 24; radius: 12
                color: Theme.tint(Theme.indigo, 0.95); border.color: Theme.gold; border.width: 1
                Row {
                    id: ghostRow; anchors.centerIn: parent; spacing: 6
                    Image {
                        width: 19; height: 19; anchors.verticalCenter: parent.verticalCenter; smooth: true
                        source: root.dragWin ? Qt.resolvedUrl("../assets/" + root.sigil(root.dragWin.cls)) : ""
                    }
                    Text { text: root.dragWin ? (root.dragWin.cls || "?") : ""; color: Theme.moonstone
                        font.family: Theme.fontSans; font.pixelSize: Theme.textXS; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }

        // ── drop flourish — sparks where the window landed ──
        Stardust { id: dropDust; count: 10; travel: 42; life: 320; sparkSize: 11; z: 99 }
        Connections {
            target: root
            function onWinDropped(ws, dx, dy) {
                dropDust.x = dx; dropDust.y = dy
                if (Motion.on) dropDust.burst()
            }
        }
    }

    // eclipse flash — gold ring riding the collapsing rim (close only)
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        glow: root.eclipseGlow
        discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 320; opacity: root.prog
        text: Config.t("workspaces.footer_hint")
        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
    }
    }  // scaleWrap
}
