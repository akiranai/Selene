import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import QtQuick

// FingerUnlock — listens to the fingerprint reader while `watching` (the lock is up). The
// password prompt works the whole time: this only adds a second way in, and only when this
// user has a finger enrolled. pam/fingerprint asks fprintd and nothing else.
// The reader serves one program at a time, so "already claimed" is normal: wait and ask again.
Scope {
    id: root
    property bool watching: false
    property bool enrolled: false
    property string pamDir: Quickshell.shellPath("pam")
    property string pamFile: "fingerprint"
    property var enrolledCheck: ["sh", "-c", "[ -e /usr/lib/security/pam_fprintd.so ] && fprintd-list \"$USER\" 2>/dev/null | grep -q -- '-finger'"]
    property int misses: 0                    // quick failures in a row
    // held by another program (an enrolment tool can leave it stuck until fprintd restarts, which
    // needs an administrator): the lock says so, keeps asking, and the password works as always
    readonly property bool busy: watching && enrolled && misses >= 2
    signal matched()
    signal refused()      // a finger was read and did not match

    onWatchingChanged: {
        if (watching) check.running = true
        else { again.stop(); enrolled = false; misses = 0; if (pam.active) pam.abort() }
    }
    Process {
        id: check
        command: root.enrolledCheck
        onExited: function(code) { root.enrolled = code === 0; if (root.watching && root.enrolled) root._listen(300) }
    }
    function _listen(ms) { again.interval = ms; again.restart() }
    Timer { id: again; onTriggered: if (root.watching && root.enrolled && !pam.active) { pam.heard = false; pam.began = Date.now(); pam.start() } }
    PamContext {
        id: pam
        property bool heard: false
        property double began: 0
        configDirectory: root.pamDir
        config: root.pamFile
        user: Quickshell.env("USER")
        onPamMessage: if (messageIsError) heard = true
        onCompleted: function(result) {
            if (!root.watching) return
            if (result === PamResult.Success) { root.matched(); return }
            if (heard) root.refused()
            // an answer within a second means the reader was busy or asleep: do not hammer it
            var quick = !heard && Date.now() - began < 1000
            root.misses = quick ? root.misses + 1 : 0
            root._listen(quick ? 3000 : 400)
        }
        onError: if (root.watching) { root.misses++; root._listen(3000) }
    }
}
