pragma Singleton
import QtQuick

// Shared notification history ("Journal des quêtes"). The toast layer appends every
// notification here (snapshot, not the live object); the Journal panel reads it. Capped
// at 500 with FIFO eviction. Tracks unread count and the panel's open state.
QtObject {
    id: js
    property ListModel model: ListModel {}
    property int  unread: 0
    property bool open: false
    readonly property int cap: 500

    // entry = { appName, summary, body, category, accent(color), glyphCp(int), time(ms), read(bool) }
    function add(entry) {
        model.insert(0, entry)            // newest first
        unread += 1
        while (model.count > cap) model.remove(model.count - 1)
    }
    function markAllRead() {
        for (var i = 0; i < model.count; i++) model.setProperty(i, "read", true)
        unread = 0
    }
    function clearAll() { model.clear(); unread = 0 }

    // Acknowledge on CLOSE, not open — so while the panel is open, unread entries stay visibly
    // marked (brighter card + the unread dot). markAllRead on open would clear them instantly,
    // making both the unread styling and the dot dead on arrival. The bell badge clears on close.
    function show()   { open = true }
    function hide()   { open = false; markAllRead() }
    function toggle() { open ? hide() : show() }
}
