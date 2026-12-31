#!/usr/bin/env bash
# check-settings.sh - shortcut editor, shared profiles, lock fallback, dependency list. Works on copies.
set -u
here="$(cd "$(dirname "$0")" && pwd)"; hypr="$here/../../hypr"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
bad=0; is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got '$2', want '$3')"; bad=1; fi; }
export HOME="$t/h" XDG_STATE_HOME="$t/h/state" T="$t"; mkdir -p "$HOME/.config/hypr/scripts" "$HOME/.config/selene/profiles" "$HOME/Downloads" "$t/bin"
for c in hyprctl qs hyprlock notify-send fcitx5-remote pidof; do printf '#!/bin/sh\nexit 1\n' > "$t/bin/$c"; done; chmod +x "$t"/bin/*
PATH="$t/bin:$PATH"

# ── shortcuts ──
L="$HOME/.config/hypr/hyprland.lua"; grep -v 'lunaris --hidden' "$hypr/hyprland.lua" > "$L"; cp "$L" "$t/before"
rb() { python3 "$here/rebind.py" "$@"; }
n="$(grep -nE '^hl\.bind\(mainMod \.\. " \+ [A-Z]",' "$L" | sed -n 2p | cut -d: -f1)"
rb --line "$n" --combo "SUPER + SHIFT + F9" >/dev/null; rb --line "$n" --combo "SUPER + SHIFT + F10" >/dev/null
rb --add --combo "SUPER + F11" --exec 'echo "hi"' --label Test >/dev/null
is "a shortcut can be changed and added" "$(grep -c 'F10"\|F11"' "$L")" 2
echo '-- my own line' >> "$L"; echo '-- my own line' >> "$t/before"
is "undo works" "$(rb --reset)" '{"ok": true, "left": 0}'
is "undo puts back the shortcuts and keeps my own edits" "$(diff "$t/before" "$L")" ""
rb --reset >/dev/null; is "undoing twice changes nothing" "$(diff "$t/before" "$L")" ""

# ── profiles ──
cat > "$HOME/.config/selene/selene.json" <<'J'
{"accent":"#e2b96a","weatherUnit":"celsius","weatherPlace":"Home","fontScale":1.2,"dnd":false,"clipboardPins":["secret"]}
J
cp "$HOME/.config/selene/selene.json" "$HOME/.config/selene/profiles/mine.json"
python3 "$here/profile-share.py" export mine
is "a shared profile holds nothing private" "$(jq -r 'keys|join(" ")' "$HOME/Downloads/selene-mine.json")" "accent dnd fontScale weatherUnit"
cat > "$HOME/Downloads/selene-evil.json" <<'J'
{"accent":"#112233","weatherUnit":"celsius'; touch /tmp/x; '","weatherPlace":"Theirs","fontScale":"big","dnd":true,"unknown":1}
J
echo '{broken' > "$HOME/Downloads/selene-broken.json"
python3 "$here/profile-share.py" import >/dev/null; P="$HOME/.config/selene/profiles"
is "an import takes looks, not commands or places" "$(jq -c '[.accent,.weatherUnit,.weatherPlace,.fontScale,.dnd,.unknown]' "$P/evil.json")" '["#112233","celsius","Home",1.2,true,null]'
is "a broken file is skipped" "$([ -e "$P/broken.json" ] && echo there)" ""

# ── lock ──
lock() { rm -f "$t/hl" "$t/locked"; timeout 9 bash "$hypr/scripts/lock.sh"; [ -e "$t/hl" ] && echo hyprlock || echo selene; }
printf '#!/bin/sh\ntouch "$T/hl"\n' > "$t/bin/hyprlock"
printf '#!/bin/sh\necho "$*" > "$T/ended"\n' > "$t/bin/pkill"; chmod +x "$t/bin/pkill"      # never the real one: it could open a real lock
printf '#!/bin/sh\n[ -e "$T/locked" ] && echo "\\"locked\\": true" || echo "\\"locked\\": false"\n' > "$t/bin/hyprctl"
printf '#!/bin/sh\ntouch "$T/locked"\n' > "$t/bin/qs"; is "Selene locks when it can" "$(lock)" selene
printf '#!/bin/sh\nexit 0\n' > "$t/bin/qs"; is "hyprlock when the shell answers but does not lock" "$(lock)" hyprlock
printf '#!/bin/sh\nsleep 20\n' > "$t/bin/qs"; s=$(date +%s); is "hyprlock when the shell hangs" "$(lock)" hyprlock
is "soon enough for closing the lid" "$([ $(($(date +%s) - s)) -le 4 ] && echo yes)" yes
printf '#!/bin/sh\n(sleep 2; touch "$T/locked") &\n' > "$t/bin/qs"; is "a slow first lock gets no second program on top" "$(lock)" selene
printf '#!/bin/sh\nexit 1\n' > "$t/bin/qs"; printf '#!/bin/sh\nexit 0\n' > "$t/bin/pidof"; chmod +x "$t/bin/pidof"; rm -f "$t/ended"
is "a hyprlock left behind without a lock keeps no new one away" "$(lock) $(cat "$t/ended" 2>/dev/null)" "hyprlock -x hyprlock"

# ── settings backup and dependency list ──
is "every dependency line is complete" "$(grep -v '^#' "$here/../deps.list" | awk -F'|' 'NF != 5 || $1 !~ /^(core|reco|opt)$/ || $3 == "" || $4 !~ /^(repo|aur)$/ || $5 == ""')" ""
is "every tool a feature asks for is listed" "$(cd "$here/.." && grep -rhoE 'Config\.has\("[a-z0-9-]+"\)' --include='*.qml' . | sed 's/.*("\(.*\)").*/\1/' | sort -u | while read -r c; do grep -q "|$c|" deps.list || echo "$c"; done)" ""
# a tool named with a package that does not bring it is missing for ever on another PC. Asked of pacman, for what is installed here
is "every tool comes from the package named for it" "$(command -v pacman >/dev/null && grep -vE '^#|^[a-z]+\|\||\|font:' "$here/../deps.list" | while IFS='|' read -r _ c p _; do w=$(command -v "$c") && [[ $w = /usr/bin/* ]] && echo "$w $c $p"; done | python3 -c '
import subprocess, sys
rows = [l.split() for l in sys.stdin]; owner = subprocess.run(["pacman", "-Qqo", *(r[0] for r in rows)], capture_output=True, text=True).stdout.split() if rows else []
if len(owner) == len(rows): print(*(f"{r[1]}: {o}, not {r[2]}" for r, o in zip(rows, owner) if o not in (r[2], r[2] + "-git", r[2] + "-bin")), sep="\n", end="")')" ""
is "every Python package a helper needs is listed" "$(python3 - "$here" "$here/../deps.list" <<'P'
import ast, glob, os, re, sys
bring = {"gi": "python-gobject", "PIL": "python-pillow", "numpy": "python-numpy"}; have = open(sys.argv[2]).read()
files = [f for f in glob.glob(sys.argv[1] + "/**/*.py", recursive=True) if not re.match(r"build-|check-|gen-", os.path.basename(f))]      # those are for makers
own = {os.path.basename(f)[:-3] for f in files}
for f in files:
    asks = [n for n in ast.walk(ast.parse(open(f).read())) if isinstance(n, (ast.Import, ast.ImportFrom))]
    asks = {(a if isinstance(a, str) else a.name).split(".")[0] for n in asks for a in ([n.module] if isinstance(n, ast.ImportFrom) else n.names)}
    for m in sorted(asks - own - set(sys.stdlib_module_names)):
        if f"|{bring.get(m, m)}|" not in have: print(os.path.basename(f), m)
P
)" ""
is "a choice on offer is not thrown away at the next start (Config.kinds)" "$(python3 - "$here/.." 2>&1 <<'P'
import glob, re, sys
known = re.search(r'var kinds: \(\{(.*?)\}\)', open(sys.argv[1] + '/Config.qml').read(), re.S)[1]
pages = ''.join(open(f).read() for f in glob.glob(sys.argv[1] + '/overlays/settings/*Page.qml'))
for key, words in re.findall(r'(\w+): \[(.*?)\]', known, re.S):
    row = re.search(r'PickRow \{ key: "%s";.*?options: (.*?)\n    \S' % key, pages, re.S)
    if not row: print(key, 'has no row'); continue
    offered = re.findall(r'\bkey: "(\w+)"', row[1]) or re.findall(r'"(\w+)"', row[1].split(']')[0])
    odd = set(offered) - set(re.findall(r'"(\w+)"', words))
    if odd or not offered: print(key, *sorted(odd) or ['offers nothing'])
P
)" ""
[ $bad = 0 ] && echo "settings: all good"; exit $bad
