import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Sigils — glyph & emoji picker. A searchable grid of cosmic symbols + common emoji;
// type to filter, ←↑↓→ navigate, ↵ copies (wl-copy), click copies, Esc closes.
// Toggled via the `sigils` IPC. Reuses the Vision/Clipboard surface pattern.
PanelWindow {
    id: root
    // hold the window through the fade-out (visible: shown alone hard-popped the
    // card off before its 150ms Behaviors could play)
    property bool shown: false
    property bool closing: false
    visible: shown || closing
    onShownChanged: {
        if (shown) { closeHold.stop(); closing = false; bumpReveal() }
        else { closing = true; closeHold.restart() }
    }
    Timer { id: closeHold; interval: 220; onTriggered: root.closing = false }
    // glyph-grid cascade clock (delegates persist across opens, so a clock is needed)
    property real reveal: 1
    function bumpReveal() { if (!Motion.on) { reveal = 1; return } reveal = 0; revealAnim.restart() }
    NumberAnimation { id: revealAnim; target: root; property: "reveal"; from: 0; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Easing.Linear }
    // filter changes replay a quick, shallow version of the cell cascade
    onQueryChanged: if (Motion.on && shown) { revealAnim.stop(); reveal = 0.5; revealAnim.restart() }
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:sigils"

    readonly property int cols: 8
    property string query: ""
    property int sel: 0

    // curated glyph set — {g: glyph, n: name/keywords}
    readonly property var glyphs: [
        {g:"★",n:"star fill cosmic favorite"}, {g:"☆",n:"star outline"}, {g:"✦",n:"sparkle star four"},
        {g:"✧",n:"sparkle star outline"}, {g:"☾",n:"moon crescent left selene luna"}, {g:"☽",n:"moon crescent right"},
        {g:"🌙",n:"crescent moon selene"}, {g:"🌑",n:"new moon dark"}, {g:"🌕",n:"full moon"}, {g:"🌛",n:"first quarter moon face"},
        {g:"🌜",n:"last quarter moon face"}, {g:"⭐",n:"star emoji"}, {g:"🌟",n:"glowing star"}, {g:"💫",n:"dizzy stars"},
        {g:"✨",n:"sparkles magic"}, {g:"☄️",n:"comet"}, {g:"🪐",n:"planet saturn ringed"}, {g:"🌌",n:"milky way galaxy nebula"},
        {g:"🔮",n:"crystal ball fortune"}, {g:"☀️",n:"sun"}, {g:"☁️",n:"cloud"}, {g:"❄️",n:"snowflake cold"}, {g:"⚡",n:"lightning bolt zap"},
        {g:"🌈",n:"rainbow"}, {g:"🔥",n:"fire flame hot"}, {g:"💧",n:"droplet water"}, {g:"🌊",n:"wave ocean"},
        {g:"♥",n:"heart"}, {g:"♡",n:"heart outline"}, {g:"❤️",n:"red heart love"}, {g:"🧡",n:"orange heart"}, {g:"💛",n:"yellow heart"},
        {g:"💚",n:"green heart"}, {g:"💙",n:"blue heart"}, {g:"💜",n:"purple heart"}, {g:"🤍",n:"white heart"}, {g:"🖤",n:"black heart"},
        {g:"💔",n:"broken heart"}, {g:"💕",n:"two hearts"}, {g:"😀",n:"grin happy smile"}, {g:"😄",n:"smile happy"}, {g:"😊",n:"blush smile"},
        {g:"🙂",n:"slight smile"}, {g:"😉",n:"wink"}, {g:"😍",n:"heart eyes love"}, {g:"🥰",n:"smiling hearts love"}, {g:"😎",n:"cool sunglasses"},
        {g:"🤔",n:"thinking hmm"}, {g:"😢",n:"cry sad tear"}, {g:"😭",n:"sob cry loud"}, {g:"😤",n:"huff angry steam"}, {g:"😡",n:"angry rage mad"},
        {g:"🥺",n:"pleading puppy eyes"}, {g:"😴",n:"sleep zzz"}, {g:"🤯",n:"mind blown exploding"}, {g:"🥳",n:"party celebrate"}, {g:"😈",n:"devil smirk"},
        {g:"💀",n:"skull death dead"}, {g:"👻",n:"ghost boo"}, {g:"👍",n:"thumbs up good yes"}, {g:"👎",n:"thumbs down bad no"}, {g:"👌",n:"ok perfect"},
        {g:"✌️",n:"peace victory"}, {g:"🙏",n:"pray thanks please"}, {g:"👏",n:"clap applause"}, {g:"🙌",n:"raise hands praise"}, {g:"💪",n:"muscle strong flex"},
        {g:"🫶",n:"heart hands love"}, {g:"🤝",n:"handshake deal"}, {g:"👋",n:"wave hello bye"}, {g:"🐱",n:"cat face"}, {g:"🦊",n:"fox"}, {g:"🐺",n:"wolf"},
        {g:"🐉",n:"dragon"}, {g:"🦋",n:"butterfly"}, {g:"🕊️",n:"dove bird peace"}, {g:"☕",n:"coffee tea hot"}, {g:"🍵",n:"green tea matcha"},
        {g:"🍰",n:"cake dessert"}, {g:"🍜",n:"ramen noodles"}, {g:"💻",n:"laptop computer"}, {g:"⌨️",n:"keyboard"}, {g:"🎮",n:"game controller"},
        {g:"🎧",n:"headphones music"}, {g:"💎",n:"gem diamond crystal vision"}, {g:"🗝️",n:"key old"}, {g:"📜",n:"scroll parchment"}, {g:"⚙️",n:"gear settings cog"},
        {g:"✅",n:"check done yes tick"}, {g:"❌",n:"cross no wrong x"}, {g:"⚠️",n:"warning caution"}, {g:"💡",n:"idea lightbulb"},
        {g:"→",n:"arrow right"}, {g:"←",n:"arrow left"}, {g:"↑",n:"arrow up"}, {g:"↓",n:"arrow down"}, {g:"↔",n:"arrow leftright"},
        {g:"↺",n:"arrow refresh ccw loop"}, {g:"↻",n:"arrow refresh cw reload"}, {g:"➜",n:"arrow heavy right"}, {g:"▶",n:"play triangle right"}, {g:"◀",n:"triangle left"},
        {g:"∞",n:"infinity"}, {g:"±",n:"plus minus"}, {g:"×",n:"multiply times"}, {g:"÷",n:"divide"}, {g:"≈",n:"approx almost equal"},
        {g:"≠",n:"not equal"}, {g:"≤",n:"less equal"}, {g:"≥",n:"greater equal"}, {g:"°",n:"degree temperature"}, {g:"π",n:"pi math"},
        {g:"Σ",n:"sigma sum"}, {g:"√",n:"square root"}, {g:"∆",n:"delta change triangle"}, {g:"©",n:"copyright"}, {g:"®",n:"registered"},
        {g:"™",n:"trademark"}, {g:"§",n:"section"}, {g:"•",n:"bullet dot"}, {g:"…",n:"ellipsis dots"}, {g:"€",n:"euro currency"},
        {g:"$",n:"dollar currency"}, {g:"¥",n:"yen yuan currency"}, {g:"№",n:"numero number"}
    ]

    readonly property var filtered: {
        if (query === "") return glyphs
        var q = query.toLowerCase(), out = []
        for (var i = 0; i < glyphs.length; i++)
            if (glyphs[i].n.indexOf(q) >= 0) out.push(glyphs[i])
        return out
    }

    IpcHandler {
        target: "sigils"
        function toggle(): void { root.shown ? root.close() : root.openSigils() }
        function open(): void { root.openSigils() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "sigils" && root.shown) root.close()
        }
    }
    function openSigils() { ModalState.requestOpen("sigils"); query = ""; sel = 0; shown = true; searchField.forceActiveFocus() }
    function close() { ModalState.released("sigils"); shown = false }
    function copySel() {
        var e = filtered[sel]
        if (!e) return
        Quickshell.execDetached(["wl-copy", e.g])
        close()
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.024, 0.031, 0.094, 0.5)
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        anchors.centerIn: parent
        width: 540; height: 560; radius: 18
        color: Theme.tint(Theme.midnight, 0.92)
        border.color: Theme.panelBorder; border.width: 1
        scale: root.shown ? 1 : 0.96
        opacity: root.shown ? 1 : 0
        Behavior on scale   { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150 } }
        PanelDecor { anchors.fill: parent }   // decor pack corner filigrees (was a bare rectangle)

        Column {
            anchors.fill: parent; anchors.margins: 18; spacing: 12

            Text { text: Config.t("sigils.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(20); font.weight: Theme.serifTitleWeight }

            Rectangle {
                width: parent.width; height: 38; radius: 10
                color: Qt.rgba(0.024, 0.031, 0.094, 0.6); border.color: Theme.accent; border.width: 1
                TextInput {
                    id: searchField
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter; clip: true
                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13)
                    onTextChanged: { root.query = text.toLowerCase(); root.sel = 0 }
                    Keys.onPressed: function(e) {
                        var n = root.filtered.length
                        if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
                        else if (e.key === Qt.Key_Right) { root.sel = Math.min(root.sel + 1, n - 1); e.accepted = true }
                        else if (e.key === Qt.Key_Left)  { root.sel = Math.max(root.sel - 1, 0); e.accepted = true }
                        else if (e.key === Qt.Key_Down)  { root.sel = Math.min(root.sel + root.cols, n - 1); e.accepted = true }
                        else if (e.key === Qt.Key_Up)    { root.sel = Math.max(root.sel - root.cols, 0); e.accepted = true }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.copySel(); e.accepted = true }
                    }
                }
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    text: Config.t("sigils.placeholder"); color: Theme.tint(Theme.moonstone, 0.4); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13)
                    visible: searchField.text === ""
                }
            }

            GridView {
                id: grid
                width: parent.width; height: parent.height - 38 - 20 - 12 - 12 - 28
                cellWidth: width / root.cols; cellHeight: cellWidth
                clip: true
                model: root.filtered
                currentIndex: root.sel
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
                delegate: Rectangle {
                    width: grid.cellWidth - 6; height: grid.cellHeight - 6
                    radius: 10
                    readonly property bool active: index === root.sel
                    // fine-beat cascade (capped: cells past the third row appear with it)
                    Cascade { id: cellCas; index: Math.min(index, 24); progress: root.reveal; lead: 0.05; beat: 0.028; span: 0.35 }
                    opacity: cellCas.p
                    scale: (active ? 1.10 : 1.0) * (0.75 + 0.25 * cellCas.p)
                    Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : "transparent"
                    border.color: active ? Theme.accent : "transparent"; border.width: 1
                    // soft hand-off as the selection travels the grid (arrow keys)
                    Behavior on color        { enabled: Motion.on; ColorAnimation { duration: 120 } }
                    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 120 } }
                    HoverHalo { hovered: active; tint: Theme.accent; pad: -4; strength: 0.22 }
                    Text {
                        anchors.centerIn: parent; text: modelData.g
                        font.family: Theme.fontSans; font.pixelSize: Theme.cfs(22)
                    }
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: root.sel = index
                        onClicked: { root.sel = index; root.copySel() }
                    }
                }
            }

            Text {
                text: root.filtered.length + Config.t("sigils.footer")
                color: Theme.tint(Theme.moonstone, 0.45); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10)
            }
        }
    }
}
