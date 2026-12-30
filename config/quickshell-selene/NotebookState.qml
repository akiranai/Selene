pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io
import "almanac-logic.js" as Logic

// NotebookState — to-dos and notes, in ~/.config/selene/notebook.json. They stay on this PC and are
// never part of a settings profile. A file that cannot be read is put aside, not written over.
// A to-do or a note stays one and the same object as long as it lives, so that a list only moves what has changed;
// whoever shows words of it reads `turn` as well: that moves with every change.
Singleton {
    id: nb
    readonly property string path: Quickshell.env("HOME") + "/.config/selene/notebook.json"
    property var todos: []               // [{id, text, done}], the open ones first
    property var notes: []               // [{id, text}]
    property string draft: ""            // a to-do that is still being typed
    property int turn: 0
    property var gone: []                // deleted since the start: [{ list: "todos" | "notes", items: [[place, object]] }]
    property bool failed: false          // the file could not be written
    readonly property int open: { turn; return todos.filter(function(t) { return !t.done }).length }
    signal sorted()
    signal renewed()                     // the file was changed from outside
    function id() { return Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36) }
    function find(list, i) { return nb[list].find(function(x) { return x.id === i }) }

    FileView {
        id: file; path: nb.path; blockLoading: true; printErrors: false; atomicWrites: true; watchChanges: true
        onFileChanged: look.restart()
        onLoaded: nb._read(text())
        onLoadFailed: error => { if (error !== FileViewError.FileNotFound) nb._aside("mv") }
        // on a full disk it says "saved" as well: then the old words are still there, or none
        onSaved: { there.reload(); var on = there.text(); nb.failed = on !== text() && (on === nb.disk || !nb._parse(on)); if (on === text()) nb.disk = on }
        onSaveFailed: nb.failed = true
    }
    FileView { id: there; path: nb.path; preload: false; blockAllReads: true; printErrors: false }
    property string disk: ""             // what lies in the file as far as we know: what differs from it here is not saved yet
    Timer { interval: 10000; repeat: true; running: nb.failed; onTriggered: nb.save() }      // until there is room again
    // changed from outside: read when the other one has done with it. At once one finds it empty or half written, and no word comes of the rest
    Timer { id: look; interval: 150; onTriggered: file.reload() }
    Component.onCompleted: _read(file.text())
    function leave() { if (soon.running || failed) { file.blockWrites = true; save() } }      // the shell is stopped in the middle of a word: Notebook.qml says so, a singleton is not told any more
    function _parse(t) { try { var d = JSON.parse(t) } catch (e) {} return d && typeof d === "object" && !Array.isArray(d) ? d : null }
    property string odd: ""              // the last one of which no word came
    function _aside(how) { Quickshell.execDetached(["sh", "-c", 'cmp -s -- "$1" "$1.unreadable" || ' + how + ' --backup=numbered -- "$1" "$1.unreadable"', "-", path]) }
    // what the file says, and what is not in it yet
    function _read(t) {
        if (!t.trim() || t === disk || t === odd) return
        var d = _parse(t), was = _parse(disk) || {}, own = false, words = function(x) { return x && typeof x.text === "string" }
        // a part of it that is no to-do and no note was somebody's too. The copy comes first: what is written after it waits
        if (!d || [d.todos, d.notes].some(function(l) { return l && !(Array.isArray(l) && l.every(words)) })) { last = Date.now(); _aside("cp") }
        if (!d) { odd = t; return }
        disk = t
        var list = function(l) { return Logic.named((Array.isArray(l) ? l : []).filter(words), "text") }, join = function(k) {
            if (!Array.isArray(d[k])) return nb[k]
            var said = JSON.stringify(d[k].filter(words)), l = Logic.merge(list(was[k]), nb[k], list(d[k])); own = own || JSON.stringify(l) !== said
            return l.map(function(x) { var o = find(k, x.id); return o ? Object.assign(o, x) : x })
        }
        todos = join("todos"); notes = join("notes"); if (typeof d.draft === "string" && draft === (was.draft || "")) draft = d.draft
        turn++; sort(); if (own) touch(); renewed()
    }
    function save() {
        file.waitForJob(); there.reload(); _read(there.text()); soon.stop(); last = Date.now()       // changed from outside, and not read yet
        var t = JSON.stringify({ todos: todos, notes: notes.filter(function(n) { return n.text.trim() }), draft: draft }, null, 1)
        if (t === file.text() && t !== disk) t += "\n"            // the same words again: it would not even try
        file.setText(t)
    }
    // while typing: at once, then at most every 150 ms
    property real last: 0
    function touch() { turn++; if (!soon.running) { soon.interval = Math.max(1, 150 - (Date.now() - last)); soon.start() } }
    Timer { id: soon; onTriggered: nb.save() }
    onDraftChanged: touch()

    function add(text) { text = text.trim(); if (!text) return; todos = [{ id: id(), text: text, done: false }].concat(todos); turn++; save() }
    // ticked: it stays where it is for a moment, then it goes to the top of the done ones (or back to the end of the open ones)
    property var ticked: []
    function toggle(i) { var t = find("todos", i), k = ticked.indexOf(t); if (!t) return; t.done = !t.done; if (k < 0) ticked.push(t); else ticked.splice(k, 1); parting = false; turn++; save(); settle.restart() }
    property bool parting: false         // the ticked ones fade where they are, then they stand in their new place
    Timer { id: settle; interval: nb.parting ? 100 : 500; onTriggered: if (Motion.on && !nb.parting) { nb.parting = true; restart() } else nb.sort() }
    function sort() {
        settle.stop(); parting = false
        var rest = todos.filter(function(t) { return ticked.indexOf(t) < 0 }), a = rest.filter(function(t) { return !t.done }), b = rest.filter(function(t) { return t.done })
        ticked.forEach(function(t) { if (t.done) b.unshift(t); else a.push(t) }); ticked = []
        var l = a.concat(b); if (l.every(function(t, i) { return t === todos[i] })) return
        todos = l; sorted(); touch()
    }
    function write(list, i, text) { var x = find(list, i); if (!x || x.text === text) return; x.text = text; touch() }
    function newNote() { var n = { id: id(), text: "" }; notes = [n].concat(notes); return n.id }

    // deleting, and the way back
    function _drop(list, which) {
        var items = []; nb[list].forEach(function(x, at) { if (which(x)) items.push([at, x]) })
        if (!items.length) return
        nb[list] = nb[list].filter(function(x) { return !which(x) }); gone = gone.concat([{ list: list, items: items }]).slice(-20); turn++; save()
    }
    function drop(i) { ticked = ticked.filter(function(t) { return t.id !== i }); _drop("todos", function(t) { return t.id === i }) }
    function dropNote(i) { _drop("notes", function(n) { return n.id === i }) }
    function clearDone() { ticked = ticked.filter(function(t) { return !t.done }); _drop("todos", function(t) { return t.done }) }
    function back() {
        var g = gone[gone.length - 1]; if (!g) return null
        var l = nb[g.list].slice(); g.items.forEach(function(x) { if (!find(g.list, x[1].id)) l.splice(Math.min(x[0], l.length), 0, x[1]) })      // it may be there again from outside
        gone = gone.slice(0, -1); nb[g.list] = l; turn++; save(); return g
    }
    function tidy() { sort(); if (notes.some(function(n) { return !n.text.trim() })) { notes = notes.filter(function(n) { return n.text.trim() }); turn++ } }      // empty notes are none
    IpcHandler { target: "todo"; function add(text: string): void { nb.add(text) } function count(): int { return nb.open } }
}
