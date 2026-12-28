.pragma library
// watch-logic.js - the pure half of ClaudeState and HiddenState. Tested by check-watch.sh.

var ORDER = { waiting: 0, busy: 1, done: 2, idle: 3 }
function line(t, max) { t = String(t || "").replace(/\s+/g, " ").trim(); return t.length > max ? t.slice(0, max - 1) + "…" : t }

// session files → [{id, pid, name, folder, state, why, since}], the ones that need you first.
// before: {id: state} of the last look. A session that worked and now rests is "done" until seen;
// looking: Claude's window is in front, so nothing has to be pointed out.
function sessions(raw, before, looking) {
    return raw.filter(function(r) { return r && typeof r === "object" && r.pid === Math.floor(r.pid) && r.pid > 0 }).map(function(r) {
        var id = String(r.sessionId || r.pid), was = before[id], folder = line(String(r.cwd || "").split("/").filter(Boolean).pop(), 40)
        var st = r.status === "busy" || r.status === "waiting" ? r.status
               : !looking && (was === "busy" || was === "waiting" || was === "done") ? "done" : "idle"
        return { id: id, pid: r.pid, name: line(r.name, 80) || folder, folder: folder, state: st, why: st === "waiting" ? line(r.waitingFor, 90) : "", since: Number(r.statusUpdatedAt || r.updatedAt || 0) }
    }).sort(function(a, b) { return ORDER[a.state] - ORDER[b.state] || b.since - a.since })
}
function index(list) { var m = {}; list.forEach(function(s) { m[s.id] = s.state }); return m }
function seen(list) { return list.map(function(s) { return s.state === "done" ? Object.assign({}, s, { state: "idle" }) : s }) }
function counts(list) { var c = { waiting: 0, busy: 0, done: 0, idle: 0 }; list.forEach(function(s) { c[s.state]++ }); return c }

// windows on Hyprland's special workspaces → [{address, title, app, place}]
function hidden(wins) {
    return wins.filter(function(w) { return /^special(:|$)/.test(w.ws || "") && /^(0x)?[0-9a-f]+$/i.test(w.address || "") }).map(function(w) {
        return { address: w.address.replace(/^0x/, ""), title: line(w.title, 120) || w.appId, app: w.appId, place: w.ws.replace(/^special:?/, "") }
    })
}
