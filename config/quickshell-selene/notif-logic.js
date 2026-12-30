.pragma library
// Notification rules and history, without any UI (tests: scripts/check-notif.sh).
// A rule, per app (key = lower-case app name): { mode: "quiet" | "always", secs: 0, keep: true }
//   quiet  = never a toast (critical ones included); always = shown even in Do Not Disturb
//   secs   = how long its toasts stay, 0 = the usual time;  keep:false = never in the history

function key(app) { return String(app || "").trim().toLowerCase() }

function ruleFor(rules, app) {
    var r = (rules || {})[key(app)] || {}
    return { mode: r.mode === "quiet" || r.mode === "always" ? r.mode : "", secs: r.secs > 0 ? r.secs : 0, keep: r.keep !== false }
}

// a new rules object with one field changed; a rule back at its defaults is dropped
function withRule(rules, app, field, value) {
    var out = {}, k = key(app)
    for (var a in rules || {}) out[a] = rules[a]
    var r = ruleFor(rules, app); r[field] = value
    if (r.mode === "" && !r.secs && r.keep) delete out[k]; else out[k] = r
    return out
}

function showToast(rule, critical, dnd, fullscreen) {
    if (rule.mode === "quiet") return false
    if (critical) return true
    if (fullscreen) return false
    return !dnd || rule.mode === "always"
}

// milliseconds a toast stays; 0 = until dismissed
function duration(rule, base, scale) {
    if (base <= 0) return 0
    return rule.secs ? rule.secs * 1000 : Math.round(base * (scale > 0 ? scale : 1))
}

// what goes to disk: newest first, no older than `days`, no pictures (their files are temporary)
function toDisk(entries, days, now, cap) {
    var out = [], oldest = now - days * 86400000
    if (days <= 0) return "[]"
    for (var i = 0; i < entries.length && out.length < cap; i++) {
        var e = entries[i]
        if (e.time < oldest) continue
        // the name of an icon may stay, a path may not
        out.push({ appName: e.appName, desk: e.desk || undefined, icon: e.icon && e.icon.indexOf("/") < 0 ? e.icon : undefined, summary: e.summary, body: e.body, category: e.category, time: e.time, read: !!e.read })
    }
    return JSON.stringify(out)
}

function fromDisk(text, days, now, cap) {
    var raw
    try { raw = JSON.parse(text) } catch (e) { return [] }
    if (!raw || !raw.filter || days <= 0) return []
    return raw.filter(function(e) { return e && typeof e.time === "number" && e.time >= now - days * 86400000 && e.time <= now + 60000 })
              .slice(0, cap)
}

// A body may carry simple markup (we announce it); any other tag in it, pictures above all, goes. A "<" that begins no tag is text: "I <3 you", "Bob <bob@x.y>"
function safeBody(text) {
    return ("" + (text || "")).replace(/<(?!\/?(?:b|i|u)>|br\s*\/?>)(?:\/?[a-z][a-z\d]*(?=[\s\/>]|$)|!--|!doctype|\?xml)[^>]*(?:>|$)/gi, "")
}
// the same for a card with room for more than one line: the sender's line breaks count. Many programs send plain words: a "<" or "&" that means itself is written so that it can be drawn
function inLines(text) {
    return safeBody(("" + (text || "")).trim()).replace(/&(?!(?:#\d+|#x[\da-f]+|[a-z][a-z\d]*);)/gi, "&amp;").replace(/<(?!\/?(?:b|i|u)>|br\s*\/?>)/gi, "&lt;").replace(/<br\s*\/?>/gi, "<br/>").replace(/\s*\n\s*/g, "<br/>")
}
