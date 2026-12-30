import ".."
import "../.."
import QtQuick

// Settings · Weather and sky: the place, the units, the sky chart. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 6
    Head { text: Config.t("control.weatherTitle") }
    SetRow { holds: true; label: Config.t("control.weatherPlace"); hint: Config.t("control.weatherPlaceHint"); implicitHeight: here.y + here.height + 6
        Row { id: here; y: parent.wordsEnd + 6; spacing: 8
            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, page.width * 0.35); elide: Text.ElideRight; text: Config.weatherPlace; color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: Config.weatherLat.toFixed(2) + ", " + Config.weatherLon.toFixed(2); rightPadding: 12; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
            Field { id: search; width: Math.min(Theme.cfs(210), page.width - x - go.width - 8); add: true; place: Config.t("control.weatherPlacePlaceholder"); onGiven: function(t) { ctl.searchPlace(t) } }
            SelButton { id: go; anchors.verticalCenter: parent.verticalCenter; live: search.input.text.trim() !== ""; label: Config.t("control.weatherSearch"); onAct: { ctl.searchPlace(search.input.text); search.input.text = "" } } } }
    Info { visible: ctl.geoNote !== ""; text: ctl.geoNote }
    Repeater { model: ctl.geoResults
        Rectangle { id: hit; required property var modelData; property bool stop: true
            function press() { ctl.pickPlace(modelData) }
            width: page.width; height: Theme.cfs(26); radius: Theme.radiusSm; color: area.containsMouse ? Theme.tint(Theme.gold, 0.14) : Theme.indigo; border.width: 1; border.color: area.containsMouse ? Theme.gold : Theme.panelBorder
            Text { textFormat: Text.PlainText; x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - at.width - 30; elide: Text.ElideRight; text: [hit.modelData.name, hit.modelData.admin1, hit.modelData.country].filter(function(x) { return x }).join(" · "); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
            Text { id: at; textFormat: Text.PlainText; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: hit.modelData.lat.toFixed(2) + ", " + hit.modelData.lon.toFixed(2); color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hit.press() } } }
    PickRow { key: "weatherUnit"; label: Config.t("control.weatherUnits"); options: [{ key: "celsius", label: "°C" }, { key: "fahrenheit", label: "°F" }] }
    ToggleRow { key: "meteoreAurora"; label: Config.t("control.meteoreAuroraLabel"); hint: Config.t("control.meteoreAuroraHint") }

    Head { text: Config.t("control.skychartTitle") }
    SliderRow { key: "skychartBortle"; label: Config.t("control.skychartBortleLabel"); hint: Config.t("control.skychartBortleHint"); from: 1; to: 9; step: 1 }
    ToggleRow { key: "skychartFaintStars"; label: Config.t("control.skychartFaintStarsLabel"); hint: Config.t("control.skychartFaintStarsHint") }
    ToggleRow { key: "skychartStereographic"; label: Config.t("control.skychartStereographicLabel"); hint: Config.t("control.skychartStereographicHint") }
    ToggleRow { key: "skychartPrecession"; label: Config.t("control.skychartPrecessionLabel"); hint: Config.t("control.skychartPrecessionHint") }
}
