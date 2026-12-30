.pragma library
// orbit-logic.js - the pure half of OrbitState: what a session is, what a chip may be. Tested by check-orbit.sh.

// open windows → [{ws, id}] once per app and workspace, in workspace order. idFor(class) gives the
// app's desktop id ("" when unknown). Games and special workspaces are left out.
function snapshot(clients, idFor) {
    var seen = {}, out = []
    clients.forEach(function(c) {
        var ws = c.workspace ? c.workspace.id : 0, cls = c.initialClass || c.class || ""
        if (!c.mapped || !(ws > 0) || !cls || /^(steam_app_|gamescope|hl_|cs2|xdg-desktop-portal)|\.exe$/.test(cls)) return
        var id = idFor(cls), k = ws + " " + id
        if (!safeId(id) || seen[k]) return
        seen[k] = true; out.push({ ws: ws, id: id })
    })
    return out.sort(function(a, b) { return a.ws - b.ws || (a.id < b.id ? -1 : 1) })
}
// remembered apps that are not open already (started by the system, say)
function missing(saved, now) {
    var open = {}; now.forEach(function(w) { open[w.id] = true })
    return (saved || []).filter(function(w) { return w && safeId(w.id) && w.ws === Math.floor(w.ws) && w.ws > 0 && !open[w.id] })
}
// the list changed by hand
function without(list, ws, id) { return (list || []).filter(function(w) { return !(w && w.ws === ws && w.id === id) }) }
function added(list, ws, id) {
    if (!safeId(id) || ws !== Math.floor(ws) || ws < 1) return list || []
    return without(list, ws, id).concat([{ ws: ws, id: id }]).sort(function(a, b) { return a.ws - b.ws || (a.id < b.id ? -1 : 1) })
}
// → [{ws, ids}] for the page
function byPlace(list) {
    var out = []
    ;(list || []).forEach(function(w) { if (!w || !(w.ws > 0) || !safeId(w.id)) return; var g = out.find(function(x) { return x.ws === w.ws }); if (g) g.ids.push(w.id); else out.push({ ws: w.ws, ids: [w.id] }) })
    return out.sort(function(a, b) { return a.ws - b.ws })
}
function safeId(id) { return typeof id === "string" && /^[A-Za-z0-9][A-Za-z0-9._@+-]*$/.test(id) }

// a chip from a script → {id, icon, name, text, color}, or null when the id is unusable.
// icon: a Material Symbols name ("cloud_sync") or codepoint ("e627"); color: a theme colour or #rrggbb
function chip(id, icon, text, color) {
    if (!/^[\w.-]{1,40}$/.test(id || "")) return null
    var cp = /^[0-9a-fA-F]{4,5}$/.test(icon || "") ? String.fromCodePoint(parseInt(icon, 16)) : /^[a-z0-9_]{2,40}$/.test(icon || "") ? icon : ""
    var t = String(text || "").replace(/\s+/g, " ").trim()
    if (!cp && !t) return null
    return { id: id, icon: cp, text: t.length > 28 ? t.slice(0, 27) + "…" : t, color: /^#[0-9a-fA-F]{6}$/.test(color || "") || /^(gold|crystal|rose|teal|aurora|magenta|cyan|starlight|ivory)$/.test(color || "") ? color : "ivory" }
}
// adds or replaces a chip, in place; the oldest goes when there are too many
function put(list, c, max) {
    var i = list.findIndex(function(x) { return x.id === c.id }), out = list.slice()
    if (i >= 0) out[i] = c; else out.push(c)
    return out.slice(-max)
}
// what an extension's search may return, cleaned
function rows(list, who, max) {
    if (!list || typeof list.length !== "number") return []
    return Array.prototype.slice.call(list, 0, max).filter(function(r) { return r && r.title }).map(function(r) {
        return { act: "extension", ext: who, item: r, glyph: String(r.icon || "✧").slice(0, 2), primary: String(r.title).slice(0, 120), secondary: String(r.subtitle || "").slice(0, 160) }
    })
}
