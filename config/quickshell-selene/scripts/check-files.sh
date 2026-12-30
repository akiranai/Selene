#!/usr/bin/env bash
# check-files.sh - the launcher's file search: what fd is asked, on real files, and the order of the answers.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
command -v fd >/dev/null || { echo "  --    file search not tested: fd is not installed"; echo "all good"; exit 0; }
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
mkdir -p "$t/home/code/c++ notes" "$t/home/.config/app" "$t/home/deep/er/est"
touch "$t/home/code/c++ notes/plan.txt" "$t/home/.config/app/plan.conf" "$t/home/deep/er/est/plan.txt" "$t/home/My Plan 2026.pdf" "$t/home/explanation.md" "$t/home/a*b.txt" "$t/home/axb.txt" "$t/home/Été (1).txt" "$t/home/ete-liste.txt" "$t/home/が.md" "$t/home/か.md"
{ printf 'var home = "%s/home"\n' "$t"; cat <<'J'
var fdline = function(q, hidden) { return JSON.stringify(ask(q, home, home, hidden)) }
console.log("ASK " + JSON.stringify([ask("c++", home, home), ask("plan", home, home), ask("plan", home, home, true), ask("plan 2026", home, home), ask("~/code/pl", home, home), ask(".config", home, home), ask("a*b", home, home), ask("~/", home, home), ask("--help", home, home), ask("ete", home, home), ask("ÉTÉ (1)", home, home), ask("が", home, home)]))
var l = ["explanation.md", "deep/er/est/plan.txt", "My Plan 2026.pdf", "planets/", "plan.txt"].map(function(x) { return home + "/" + x })
is("best name first",            sort(l, "plan", home).map(function(x) { return x.name }), ["plan.txt", "plan.txt", "planets", "My Plan 2026.pdf", "explanation.md"])
is("nearest first among equals", sort(l, "plan", home)[0].dir, "~")
is("a folder is marked",         sort(l, "planets", home)[0].folder, true)
is("limit",                      sort(l, "plan", home, 2).length, 2)
is("top of the disk",            sort(["/etc/"], "etc", home)[0], { path: "/etc", name: "etc", dir: "/", folder: true, s: 5, d: 2, exact: true })
is("only the own home is ~",     sort(["/mnt/backup" + home + "/x", home + "2/x", home + "/a/x"], "x", home).map(function(x) { return x.dir }).sort(), ["/mnt/backup" + home, home + "2", "~/a"].sort())
var e = [home + "/été.txt", home + "/a/b/c/my-ete-list.txt", home + "/Été"]
is("as typed comes first",       sort(e, "ete", home).map(function(x) { return x.name }), ["my-ete-list.txt", "Été", "été.txt"])
is("accents as typed, too",      sort(e, "été", home).map(function(x) { return x.name }), ["Été", "été.txt", "my-ete-list.txt"])
is("empty line ignored",         sort(["", ""], "x", home), [])
J
} > "$t/test.js"
# the import of the other library is written into the same file for the runner
{ sed '/^\.import/d; s/Search\.//g' files-logic.js; grep -v '^\.pragma' search-logic.js; } > "$t/logic.js"
out="$(bash scripts/js-check.sh "$t/logic.js" < "$t/test.js")"; rc=$?
printf '%s\n' "$out" | grep -v '^ASK'
i=0; bad=$rc
is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got [$2], want [$3])"; bad=1; fi; }
f() { printf '%s\n' "$out" | sed -n 's/^ASK //p' | python3 -c 'import json,subprocess,sys
r=subprocess.run(json.load(sys.stdin)[int(sys.argv[1])],capture_output=True,text=True); print(" ".join(sorted(x.replace(sys.argv[2]+"/home/","") for x in r.stdout.split("\n") if x)) or r.stderr.strip())' "$1" "$t"; }
is "c++ is taken literally, folders too" "$(f 0)" "code/c++ notes/"
is "hidden files stay out"               "$(f 1)" "My Plan 2026.pdf code/c++ notes/plan.txt deep/er/est/plan.txt explanation.md"
is "unless asked"                        "$(f 2)" ".config/app/plan.conf My Plan 2026.pdf code/c++ notes/plan.txt deep/er/est/plan.txt explanation.md"
is "all words must match"                "$(f 3)" "My Plan 2026.pdf"
is "from a folder"                       "$(f 4)" "code/c++ notes/plan.txt"
is "a leading dot shows hidden ones"     "$(f 5)" ".config/"
is "a star is a star"                    "$(f 6)" "a*b.txt"
is "a bare folder lists it"              "$(f 7)" "My Plan 2026.pdf a*b.txt axb.txt code/ deep/ ete-liste.txt explanation.md Été (1).txt か.md が.md"
is "an option is only text"              "$(f 8)" ""
is "ete finds Été"                       "$(f 9)" "ete-liste.txt Été (1).txt"
is "with accents and brackets typed"     "$(f 10)" "Été (1).txt"
is "a Japanese letter keeps its mark"    "$(f 11)" "が.md"
[ $bad = 0 ] && echo "files: all good"; exit $bad
