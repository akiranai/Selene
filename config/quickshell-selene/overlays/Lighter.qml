import ".."
import QtQuick

// Holds a painted scene that is costly to draw. With "Lighter scenes" it is drawn smaller into a picture of its own, and again only when something in it
// moves; whatever else moves in the window then only copies it. Without the option it is an ordinary Item. Never on the lock screen: extra pictures froze it.
Item {
    layer.enabled: Config.lightScenes
    layer.smooth: true
    layer.textureSize: Motion.fine(width, height, Screen.devicePixelRatio)
}
