#!/usr/bin/env bash
# check-history.sh - history-logic.js: the battery graph.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh history-logic.js <<'J'
var a = parse('{"type":"a(udu)","data":[[[2000,50.0,2],[1000,60.0,2],[1500,0.0,0],[3000,55.0,1]]]}')
is("oldest first, gaps out",   a.map(function(p) { return p.t }), [1000, 2000, 3000])
is("charging is marked",       a.map(function(p) { return p.up }), [false, false, true])
is("nothing recorded",         parse('{"type":"a(udu)","data":[[]]}'), [])
is("no answer",                [parse(""), parse("Call failed"), parse("{}")], [[], [], []])
is("drawn left to right",      lines(a, 3000, 2000, 100, 50, 5000), [[{ x: 0, y: 20 }, { x: 50, y: 25 }, { x: 100, y: 22.5 }]])
is("older than the span out",  lines(a, 3000, 1500, 100, 50, 5000)[0].length, 2)
is("switched off: two lines",  lines([{t:10,v:50},{t:20,v:50},{t:900,v:40},{t:910,v:40}], 1000, 1000, 100, 100, 100).length, 2)
is("a lone point is no line",  lines([{t:10,v:50}], 1000, 1000, 100, 100, 100), [])
J
