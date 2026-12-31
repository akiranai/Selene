# Extending Selene

## Without touching Selene

**An extension** is a folder with one file, `~/.config/selene/extensions/<name>/Extension.qml`, turned on in
Settings, Automation. Start from [extension-example/dice](extension-example/dice/Extension.qml), which uses everything:

| In your `QtObject` | What it does |
|---|---|
| `required property var selene` | given to you: `gold crystal rose text muted panel font serif motion language`, `exec([…])`, `notify(title, text)`, `openDisc(name)`, `closeDisc()` |
| `property Component chip` | shown in the bar, at most 220 × 20 |
| `function search(q)` and `function run(item)` | launcher results `[{title, subtitle, icon}]`; called at each key, so be quick |
| `property Component disc`, `property string title` | a disc, 380 × 340 inside; `qs ipc -c selene call extension open <name>` |

A mistake is shown under its switch in Settings. An extension that takes Selene down while starting stays off next time.
It runs with all your rights: read it before turning it on. After editing one, restart with `scripts/selene-reload.sh`.

**A sign on the bar from a script:** `qs ipc -c selene call chip set backup cloud_sync "3 files" gold`, then `chip clear backup`.
The icon is a Material Symbols name or codepoint; the colour a theme colour or `#rrggbb`.

**A command on an event:** Settings, Automation. It is given `SELENE_EVENT` and `SELENE_VALUE`.

## A window

Read [ARCHITECTURE](ARCHITECTURE.md) first. This is a whole one, `overlays/Hello.qml`:

```qml
import ".."
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: root
    property bool shown: false
    visible: panel.there                  // it stays until it has closed
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1                     // over the bar too
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:hello"

    IpcHandler { target: "hello"; function toggle(): void { root.shown ? root.close() : root.open() } }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "hello") root.shown = false } }
    function open()  { ModalState.requestOpen("hello"); shown = true; keys.forceActiveFocus() }
    function close() { ModalState.released("hello") }

    Dusk { sheet: panel; onAway: root.close() }
    Sheet {
        id: panel
        shown: root.shown
        anchors.centerIn: parent
        width: 420; height: 180
        Item { id: keys; Keys.onEscapePressed: root.close() }
        Text { anchors.centerIn: parent; text: "Good evening"; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel }
    }
}
```

1. In the main `qmldir`: `Hello 1.0 overlays/Hello.qml`
2. In `Later.qml`, beside the others: `Hello {}`
3. In `hyprland.lua`: `hl.bind(mainMod .. " + F9", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call hello toggle"))`
4. `scripts/selene-reload.sh`

Buttons, fields, lists and light to put into it: [Pieces to use again](MODULES/overlays.md#pieces-to-use-again).

**A tenth menu** does not fit: the clock has nine hours, 40° each (`CarouselManager`, `DiscVeil`, `DialFace`). To change or replace one, start
with `Meteore.qml`, the easiest to read.

## A sign on the bar

In one of the groups at the right of `bar/Bar.qml`:

```qml
Sign {
    text: "\ue87c"                        // a Material Symbol
    visible: Config.barHello
    Touch { tip: "Good evening"; onAct: bar.call("hello") }
}
```

`Touch` brings the light under the hand, the tip and the clicks (`onAct`, `onOther`, `onMiddle`). For the switch in Settings:

1. `Config.qml`: `property bool barHello: true` with the others in `data`, and `property alias barHello: data.barHello`
2. `overlays/settings/BarPage.qml`: `ToggleRow { key: "barHello"; label: Config.t("control.barHello") }`
3. the word in both languages, then `scripts/settings-index.py`

## A shader

Write `shaders/x.frag`, bake it and load the `.qsb` in a `ShaderEffect`: [shaders](MODULES/shaders.md). Two traps:

- An item in a closed window still says `visible: true`. Ask the window: `root.visible`, or `Window.window.visible` in a shared piece.
- `visible` alone inside an animation is not the item the animation sits in. Use an id.

## A word, a sound, ornaments

- **Word:** the key in `strings/fr.json` and in `config/selene/lexicon.en.json`, then `Config.t("my.key")`.
- **Sound:** `assets/sounds/name.wav`, then `Sounds.play("name")`.
- **Ornaments:** a folder with `disc-frame.png`, `rune-ring.png`, `moon-cradle.png`, `sky.png`, as in [CUSTOMIZING](CUSTOMIZING.md#ornaments).

## Before you are done

- `scripts/selene-check.sh` runs all tests, also what Selene costs at rest.
- A picture gets a `sourceSize` near the size it is shown at, and no `cache: true` if it fills the screen.
- After a change to a `qmldir` or a shader restart the shell; a reload by itself does not notice them.
