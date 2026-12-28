import ".."
import QtQuick

// SelField — the one line to type in of the small windows: search, a new to-do. `hint` says what belongs in it;
// every key comes to the window first (`keys`), which takes it with e.accepted = true.
Rectangle {
    id: field
    property alias text: input.text
    readonly property alias input: input
    property string hint: ""
    readonly property bool atEnd: input.cursorPosition === input.text.length && input.selectedText === "" && input.preeditText === ""      // here → and Del do nothing to the text
    signal keys(var e)
    function take() { input.forceActiveFocus() }
    height: Theme.cfs(31); radius: Theme.radiusSm
    color: Theme.tint(Theme.void_, 0.6); border.width: 1; border.color: Theme.tint(Theme.accent, input.activeFocus ? 0.85 : 0.35)
    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
        color: Theme.moonstone; selectionColor: Theme.tint(Theme.gold, 0.5); font.family: Theme.fontSans; font.pixelSize: Theme.textMD
        Keys.onPressed: function(e) { field.keys(e) }
        Connections { target: ModalState; enabled: input.activeFocus; function onTyped(s) { input.insert(input.cursorPosition, s) } }
    }
    Text { textFormat: Text.PlainText
        anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12; verticalCenter: parent.verticalCenter }
        visible: input.displayText === ""          // gone too while an input method (Japanese) is still composing
        text: field.hint; elide: Text.ElideRight; color: Theme.tint(Theme.moonstone, 0.45); font.family: Theme.fontSans; font.pixelSize: Theme.textMD
    }
}
