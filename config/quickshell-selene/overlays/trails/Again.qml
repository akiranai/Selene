import QtQuick

// A picture that is worked out from itself, step by step: its shader reads what it drew before ("last"). Fine enough for figures (16 bits), never shown itself
ShaderEffectSource {
    id: root
    property size cells
    textureSize: cells
    width: cells.width; height: cells.height
    format: ShaderEffectSource.RGBA16F
    recursive: true; live: false; smooth: true; mipmap: false; visible: false
    wrapMode: ShaderEffectSource.ClampToEdge
    property bool waiting: false            // the screen has still to draw it: its figures must not be changed now
    function draw() { waiting = true; scheduleUpdate() }
    onScheduledUpdateCompleted: waiting = false
}
