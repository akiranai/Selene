#!/usr/bin/env bash
# check-orbit.sh - orbit-logic.js: remembered workspaces, chips from scripts, extension results.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh orbit-logic.js <<'J'
function win(ws, cls, more) { return Object.assign({ mapped: true, workspace: { id: ws }, class: cls, initialClass: cls }, more || {}) }
function idFor(c) { return { kitty: "kitty", "zen": "zen", odd: "a b; rm" }[c] || "" }
is("each app once per workspace, in order", snapshot([win(3, "zen"), win(1, "kitty"), win(3, "zen"), win(3, "kitty")], idFor), [{ ws: 1, id: "kitty" }, { ws: 3, id: "kitty" }, { ws: 3, id: "zen" }])
is("no games, hidden, special or unknown windows", snapshot([win(1, "steam_app_440"), win(-98, "kitty"), win(undefined, "kitty", { workspace: { type: "special", name: "special:minimized" } }), win(2, "kitty", { mapped: false }), win(2, "mystery"), win(2, "game.exe"), { mapped: true, class: "kitty" }], idFor), [])
is("an id that is not a plain name is never used", [snapshot([win(1, "odd")], idFor), safeId("x' })"), safeId("-x"), safeId("org.kde.dolphin")], [[], false, false, true])
is("only what is not open yet", missing([{ ws: 1, id: "kitty" }, { ws: 2, id: "zen" }, { ws: 0, id: "zen" }, { ws: "2 x", id: "zen" }, null], [{ ws: 5, id: "kitty" }]), [{ ws: 2, id: "zen" }])
var L = [{ ws: 2, id: "zen" }, { ws: 1, id: "kitty" }]
is("added by hand, in order, once", added(added(L, 1, "discord"), 1, "discord"), [{ ws: 1, id: "discord" }, { ws: 1, id: "kitty" }, { ws: 2, id: "zen" }])
is("not added: a bad id or place", [added(L, 0, "zen").length, added(L, 1.5, "zen").length, added(L, 1, "a; b").length], [2, 2, 2])
is("taken off one workspace only", without([{ ws: 1, id: "zen" }, { ws: 2, id: "zen" }], 1, "zen"), [{ ws: 2, id: "zen" }])
is("by workspace", byPlace(L.concat([{ ws: 1, id: "zen" }, { id: "kitty" }, null])), [{ ws: 1, ids: ["kitty", "zen"] }, { ws: 2, ids: ["zen"] }])
is("nothing remembered", missing(undefined, []), [])
is("a chip", chip("backup", "e627", " 3 files\nleft ", "gold"), { id: "backup", icon: "\ue627", text: "3 files left", color: "gold" })
is("a named icon and a colour of its own", chip("x", "cloud_sync", "", "#aabbcc"), { id: "x", icon: "cloud_sync", text: "", color: "#aabbcc" })
is("bad chips", [chip("", "e627", "x", ""), chip("a b", "e627", "x", ""), chip("x", "<b>", "", "")], [null, null, null])
is("an unknown colour is plain, long text is cut", [chip("x", "", "a", "url(x)").color, chip("x", "", "abcdefghijklmnopqrstuvwxyz0123456789", "").text.length], ["ivory", 28])
is("a chip is replaced in place, the oldest leaves", [put([{ id: 1 }, { id: 2 }], { id: 1, t: 1 }, 6), put([{ id: 1 }, { id: 2 }], { id: 3 }, 2)], [[{ id: 1, t: 1 }, { id: 2 }], [{ id: 2 }, { id: 3 }]])
is("extension results are cleaned", [rows(null, "e", 3), rows([{ title: "a", icon: "abc" }, { nope: 1 }, { title: "b" }], "e", 3).map(function(r) { return [r.primary, r.glyph, r.ext] })], [[], [["a", "ab", "e"], ["b", "✧", "e"]]])
J
