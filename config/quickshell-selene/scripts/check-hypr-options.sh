#!/usr/bin/env bash
# check-hypr-options.sh - hypr-options.py with a stand-in Hyprland and timer: no real setting is touched.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT; bad=0
mkdir -p "$t/bin" "$t/run" "$t/conf"; export T="$t" PATH="$t/bin:$PATH" XDG_RUNTIME_DIR="$t/run" SELENE_HYPR_DIR="$t/conf"
cat > "$t/bin/hyprctl" <<'F'
#!/usr/bin/env python3
# a few options, in the forms Hyprland answers in; obeys hl.config
import json, os, re, sys
p = os.environ["T"] + "/opts"; o = json.load(open(p))
if sys.argv[1] == "--batch":
    for n in re.findall(r"getoption (\S+)", sys.argv[3]): print(json.dumps(dict(option=n, set=True, **o[n])) if n in o else "no such option", end="\n\n\n")
    sys.exit()
open(os.environ["T"] + "/did", "a").write(sys.argv[2] + "\n")
for path, last, v in re.findall(r"hl\.config\(\{ ((?:\w+ = \{ )+)(\w+) = ([^}]+?) \}", sys.argv[2]):
    n = ":".join(re.findall(r"(\w+) = \{", path) + [last]); k = next(iter(o[n])); v = json.loads(v)
    if v == "": sys.exit("refused")
    o[n] = {k: "%d %d %d %d" % ((v,) * 4) if k == "css" else v}
json.dump(o, open(p, "w"))
F
printf '#!/bin/sh\necho "$*" > "$T/timer"; exit $(cat "$T/norun" 2>/dev/null || echo 0)\n' > "$t/bin/systemd-run"
printf '#!/bin/sh\nrm -f "$T/timer"\n' > "$t/bin/systemctl"; chmod +x "$t"/bin/*
echo '{"general:gaps_in":{"css":"5 5 5 5"},"decoration:rounding":{"int":10},"decoration:active_opacity":{"float":0.92},"input:accel_profile":{"str":"[[EMPTY]]"},"input:natural_scroll":{"bool":false},"decoration:blur:size":{"int":8}}' > "$t/opts"
s() { python3 "$here/hypr-options.py" "$@"; }
now() { s list | jq -c "[.\"general:gaps_in\".v,.\"decoration:active_opacity\".v,.\"input:accel_profile\".v,.\"input:natural_scroll\".v]"; }
try() { echo "$1" | s try 2>&1; }
ok() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got $2, want $3)"; bad=1; fi; }
ok "reads every form of answer"          "$(now)" '[5,0.92,"adaptive",false]'
ok "out of range: refused"               "$(try '{"general:gaps_in":900}')" "general:gaps_in goes from 0 to 60"
ok "an unknown option: refused"          "$(try '{"exec:rm":1}')" "no such option: exec:rm"
ok "words with code in them: refused"    "$(try '{"input:accel_profile":"flat\" }) os.execute(1)"}' | cut -c1-29)" "input:accel_profile cannot be"
ok "a yes for a number: refused"         "$(try '{"general:gaps_in":true}')" "general:gaps_in goes from 0 to 60"
ok "one this Hyprland lacks: refused"    "$(try '{"misc:vrr":1}')" "this Hyprland has no misc:vrr"
echo 1 > "$t/norun"
ok "no safety timer: nothing changes"    "$(try '{"general:gaps_in":9}' | cut -c1-16; now; ls "$t/run" | grep -c trial)" $'the safety timer\n[5,0.92,"adaptive",false]\n0'
rm "$t/norun"
ok "a try, with its timer"               "$(try '{"general:gaps_in":9}'; now; grep -c 'on-active=15s.*revert' "$t/timer")" $'15\n[9,0.92,"adaptive",false]\n1'
ok "a second one joins it"               "$(try '{"input:accel_profile":"flat","input:natural_scroll":true}'; now)" $'15\n[9,0.92,"flat",true]'
s revert
ok "back to the start, both"             "$(now; ls "$t/conf")" '[5,0.92,"adaptive",false]'
ok "a try that is over cannot be kept"   "$(s keep 2>&1)" "nothing is being tried"
try '{"general:gaps_in":9,"decoration:active_opacity":0.8}' > /dev/null; s keep
ok "kept, and Hyprland can read it"      "$(now; grep -c '^hl.config' "$t/conf/hypr.lua"; ls "$t/timer" 2>/dev/null; Hyprland --verify-config -c "$t/conf/hypr.lua" 2>&1 | tail -1)" $'[9,0.8,"adaptive",false]\n2\nconfig ok'
ok "the config's own value is remembered" "$(s list | jq -c '."general:gaps_in"')" '{"v":9,"was":5,"kept":true}'
try '{"general:gaps_in":12}' > /dev/null; s revert
ok "back means to the kept one"          "$(now)" '[9,0.8,"adaptive",false]'
try '{"general:gaps_in":null}' > /dev/null; s keep
ok "null: the config's own, forgotten"   "$(now; jq -c keys "$t/conf/hypr.json")" $'[5,0.8,"adaptive",false]\n["decoration:active_opacity"]'
[ $bad = 0 ] && echo "Hyprland options: all good"; exit $bad
