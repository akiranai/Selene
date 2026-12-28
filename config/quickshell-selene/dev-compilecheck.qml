//@ pragma UseQApplication
import "."
import Quickshell
import QtQuick
// Compiles every file named in $SELENE_FILES without opening a window: "COMPILE OK" or the
// first error. Run through scripts/selene-check.sh (--compile for only this), which lists them all.
ShellRoot {
    Component.onCompleted: {
        var files = (Quickshell.env("SELENE_FILES") || "").split(/\s+/).filter(function(f) { return f !== "" })
        if (!files.length) { console.log("COMPILE FAIL nothing to check - use scripts/selene-check.sh --compile"); Qt.exit(1); return }
        for (var i = 0; i < files.length; i++) {
            var c = Qt.createComponent(Qt.resolvedUrl(files[i]))
            if (c.status !== Component.Ready) { console.log("COMPILE FAIL " + files[i] + ": " + c.errorString()); Qt.exit(1); return }
        }
        console.log("COMPILE OK " + files.length + " files"); Qt.exit(0)
    }
}
