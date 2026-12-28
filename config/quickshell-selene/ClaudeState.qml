pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "watch-logic.js" as Watch

// ClaudeState — the Claude sessions running on this PC: which work, which wait for you, which are done
// and not yet looked at. scripts/claude-sessions.sh reads Claude's own small status files; nothing
// leaves the PC. A session is "seen" once its window comes forward or the card in the bar is opened.
Singleton {
    id: cl
    property var sessions: []
    readonly property var counts: Watch.counts(sessions)
    readonly property var marks: sessions.filter(function(s) { return s.state !== "idle" })
    readonly property bool looking: { var a = ToplevelManager.activeToplevel; return !!a && /^com\.anthropic\.claude/i.test(a.appId || "") }
    onLookingChanged: if (looking) see()
    function see() { if (counts.done) sessions = Watch.seen(sessions) }
    function tint(state) { return state === "waiting" ? Theme.rose : state === "busy" ? Theme.gold : state === "done" ? Theme.aurora : Theme.mist }
    function focus(s) { Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/focus-pid.sh"), "" + s.pid]); see() }

    Process {
        id: feed
        running: Config.barClaude
        command: ["bash", Quickshell.shellPath("scripts/claude-sessions.sh")]
        stdout: SplitParser { onRead: function(l) {
            var raw; try { raw = JSON.parse(l) } catch (e) { return }     // a file caught half-written: the next look has it
            cl.sessions = Watch.sessions(raw, Watch.index(cl.sessions), cl.looking)
        } }
    }
    Connections { target: Config; function onBarClaudeChanged() { if (!Config.barClaude) cl.sessions = [] } }
}
