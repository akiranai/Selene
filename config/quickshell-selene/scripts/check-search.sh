#!/usr/bin/env bash
# check-search.sh - search-logic.js: ranking, accents, initials, typos.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh search-logic.js <<'J'
var apps = ["Visual Studio Code", "Steam", "Discord", "Files", "Firefox", "Zen Browser", "LibreOffice Calc", "Réglages", "GNU Image Manipulation Program"]
function find(q) { return rank(q, apps, function(a) { return [a, a === "Files" ? ["folder", "gestionnaire de fichiers"] : a === "Zen Browser" ? ["web", "internet"] : [], 0] }) }
is("start of the name",            find("ste"), ["Steam"])
is("start of any word",            find("code"), ["Visual Studio Code"])
is("best match first",             find("fi")[0], "Files")
is("accents do not matter",        find("reglages"), ["Réglages"])
is("nor in the query",             find("réglages"), ["Réglages"])
is("initials",                     find("vsc"), ["Visual Studio Code"])
is("one wrong letter",             find("steem"), ["Steam"])
is("two letters swapped",          find("dicsord"), ["Discord"])
is("a missing letter, half typed", find("firfo"), ["Firefox"])
is("keywords",                     find("internet"), ["Zen Browser"])
is("a hyphen makes no difference",   rank("24 hour", ["Curve of the last 24 hours", "24-hour clock"], function(a) { return [a] })[0], "24-hour clock")
is("only signs find nothing",        find("-"), [])
is("words in any order",           find("calc libre"), ["LibreOffice Calc"])
is("short words get no typos",     find("zon"), [])
is("nonsense finds nothing",       find("qqqqqq"), [])
is("a real match hides typos",     rank("steam", ["Stream", "Steam"], function(a) { return [a] }), ["Steam"])
is("used more often comes first",  rank("no", ["Notes", "Nomad"], function(a) { return [a, [], a === "Notes" ? 5 : 0] }), ["Notes", "Nomad"])
is("equal matches keep their order", rank("moon", [1,2,3,4,5,6,7,8,9,10,11,12,13], function(x) { return ["", ["moon"]] }).join(), "1,2,3,4,5,6,7,8,9,10,11,12,13")
is("empty query keeps all",        find("").length, apps.length)
is("odd input is harmless",        [score("(", "a(b", null), score(null, null, null), score("月", "月の光")], [0, 1, 90])
is("restart: the first press only asks",    confirmStep("", "reboot", true), { go: false, armed: "reboot" })
is("restart: the second press goes",        confirmStep("reboot", "reboot", true), { go: true, armed: "" })
is("asking for one does not confirm another", confirmStep("reboot", "poweroff", true), { go: false, armed: "poweroff" })
is("unmarked counts as dangerous",          confirmStep("", "x", undefined), { go: false, armed: "x" })
is("lock goes at once",                     confirmStep("", "lock", false), { go: true, armed: "" })
var em = [{ g: "A", k: " grinning face happy smile", t: "x\ud83c\udffby" }, { g: "B", k: " smile cat" }, { g: "C", k: " red heart love coeur" }]
is("emoji: name before keyword",   quick("smile", em).map(function(x) { return x.g }), ["B", "A"])
is("emoji: accents, French",       quick("cœur", em).map(function(x) { return x.g }), ["C"])
is("emoji: all words",             quick("red love", em).length, 1)
is("emoji: nothing",               quick("zzz", em), [])
is("emoji: empty keeps all",       quick("", em, 2).length, 2)
is("skin tone 3",                  toned(em[0], 3), "x\ud83c\udffdy")
is("no tone",                      toned(em[0], 0), "A")
is("remember: once, newest first", remember(["a", "b", "c"], "c", 3), ["c", "a", "b"])
is("remember: at most",            remember(["a", "b", "c"], "d", 3), ["d", "a", "b"])
is("remember: by key",             remember([{ q: "1+1", r: "2" }], { q: "1+1", r: "2" }, 5, function(x) { return x.q }).length, 1)
is("remember: from nothing",       remember(null, "a", 3), ["a"])
J
