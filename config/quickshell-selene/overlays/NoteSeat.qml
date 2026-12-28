import "."
import ".."
import Quickshell
import Quickshell.Widgets
import QtQuick

// The seat of a notification, on its card and in the journal: the round glass of the menus, with the sender's picture in it, else the
// icon of the program, else a sign for its kind.
Item {
    id: seat
    property real radius: 18                 // of the glass
    property string kind: "info"             // JournalState.hues
    property string picture: ""
    property string app: ""
    property string desk: ""
    property string icon: ""
    property real sel: 0                     // HouseMoon
    property string broken: ""
    function sign() { if (moon.none && url !== "") broken = url }
    readonly property color hue: Theme.hue(JournalState.hues[kind] || "aurora")
    // a photograph fills the glass, an icon stands in it
    readonly property bool face: picture !== "" && !/^image:\/\/icon\/|\/(icons|pixmaps)\/|\.svg$/i.test(picture) && photo.status !== Image.Error
    readonly property string name: {
        var m = /^image:\/\/icon\/([^?]+)/.exec(picture); if (m && !face) return decodeURIComponent(m[1])
        if (picture !== "" && !m) return picture
        var who = desk || app, e = who === "" ? null : DesktopEntries.heuristicLookup(who); return e && e.icon ? "" + e.icon : icon      // (it finds something for "" too)
    }
    readonly property string url: name === "" ? "" : /^(file:|image:)/.test(name) ? name : name[0] === "/" ? "file://" + name : Config.iconUrl(name)
    readonly property bool finding: name !== "" && url === "" && !(name in Config.iconCache)      // the finder is still looking: no sign that is replaced a moment later
    width: 84 * radius / 26; height: width
    readonly property alias ink: moon.defaultInk
    HouseMoon {
        id: moon
        anchors.fill: parent
        radius: seat.radius; sel: seat.sel; accent: Theme.tint(seat.hue, 0.75)
        ink: Qt.tint(defaultInk, Theme.tint(seat.hue, 0.45))
        source: seat.face ? "" : seat.url
        onNoneChanged: if (none && !seat.face && seat.url !== "") Qt.callLater(seat.sign)       // there is no such picture
        glyph: !seat.face && !seat.finding && (seat.url === "" || seat.url === seat.broken) ? String.fromCodePoint(JournalState.signs[seat.kind] || JournalState.signs.info) : ""
    }
    ClippingRectangle {
        anchors.centerIn: parent; width: 2 * seat.radius - 3; height: width; radius: width / 2
        color: "transparent"; visible: seat.face
        Image { id: photo; anchors.fill: parent; source: /^image:\/\/icon\//.test(seat.picture) ? "" : seat.picture[0] === "/" ? "file://" + seat.picture : seat.picture
                sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; mipmap: true }
    }
}
