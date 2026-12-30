#!/usr/bin/env bash
# check-screens.sh - screens.py with a stand-in Hyprland and a stand-in timer: no real screen is touched.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT; bad=0
mkdir -p "$t/bin" "$t/run" "$t/conf"; export T="$t" PATH="$t/bin:$PATH" XDG_RUNTIME_DIR="$t/run" SELENE_SCREENS_DIR="$t/conf" SELENE_SCREENS_WAIT=0 HYPRLAND_INSTANCE_SIGNATURE=here
cat > "$t/bin/hyprctl" <<'F'
#!/usr/bin/env python3
# keeps a list of screens and obeys hl.monitor; like the real one it still tells the old state right after an eval, to the program that sent it
import json, os, re, sys
p = os.environ["T"] + "/mons"; l = json.load(open(p)); late = os.environ["T"] + "/late-%d" % os.getppid()
if sys.argv[1] == "monitors": print(open(late).read() if os.path.exists(late) else json.dumps(l)); sys.exit()
def rules():
    try: o = open(os.environ["SELENE_SCREENS_DIR"] + "/screen-order").read().split()
    except OSError: o = ["DP-1", "eDP-1"]
    return [{"workspaceString": str(1 + 10 * i), "monitor": n} for i, n in enumerate(o)]
if sys.argv[1] == "workspacerules": print(json.dumps(rules())); sys.exit()
if sys.argv[1] == "workspaces": print('[{"id":1,"monitor":"DP-1"},{"id":12,"monitor":"eDP-1"},{"id":3,"monitor":"eDP-1"},{"id":-98,"monitor":"DP-1"}]'); sys.exit()
if sys.argv[1] in ("reload", "dispatch"): open(os.environ["T"] + "/did", "a").write(" ".join(sys.argv[1:]) + "\n"); sys.exit()
open(os.environ["T"] + "/did", "a").write(sys.argv[2] + "\n")
open(late, "w").write(json.dumps(l))
for b in re.findall(r"hl\.monitor\(\{(.*?)\}\)", sys.argv[2]):
    v = {k: s or n for k, s, n in re.findall(r'(\w+) = (?:"([^"]*)"|([^,\s]+))', b)}
    m = next(m for m in l if m["name"] == v["output"]); m["disabled"] = v.get("disabled") == "true"
    if m["disabled"]: continue
    mode = m["availableModes"][0][:-2] if v["mode"] == "preferred" else v["mode"]
    m["width"], m["height"], m["refreshRate"] = (f(x) for f, x in zip((int, int, float), re.split("[x@]", mode)))
    if v["position"] != "auto": m["x"], m["y"] = map(int, re.match(r"(-?\d+)x(-?\d+)", v["position"]).groups())
    m["scale"], m["transform"] = float(v["scale"]), int(v["transform"]); m["mirrorOf"] = next((str(o["id"]) for o in l if o["name"] == v["mirror"]), "none")
json.dump(l, open(p, "w"))
F
printf '#!/bin/sh\necho "$*" > "$T/timer"; exit $(cat "$T/norun" 2>/dev/null || echo 0)\n' > "$t/bin/systemd-run"
printf '#!/bin/sh\nrm -f "$T/timer"\n' > "$t/bin/systemctl"; chmod +x "$t"/bin/*
M() { jq -nc --arg n "$1" --arg d "$2" --argjson id "$3" --argjson w "$4" --argjson h "$5" --argjson x "$6" '{id:$id,name:$n,description:$d,make:$d,model:"M",width:$w,height:$h,refreshRate:60,x:$x,y:0,scale:1,transform:0,disabled:false,mirrorOf:"none",availableModes:["\($w)x\($h)@60.00Hz","1280x720@60.00Hz"]}'; }
plug() { printf '%s\n' "$@" | jq -sc . > "$t/mons"; }
PANEL=$(M eDP-1 Panel 0 1920 1080 0); BIG=$(M DP-1 Big 1 3440 1440 1920)
s() { python3 "$here/screens.py" "$@"; }
now() { s list | jq -c "[.[]|$1]"; }
ok() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got $2, want $3)"; bad=1; fi; }
change() { s list | jq -c "$1" | s try 2>&1; }
plug "$PANEL" "$BIG"
ok "lists the screens"                         "$(now '[.name,.panel,.mode,.on]')" '[["eDP-1",true,"1920x1080@60.00",true],["DP-1",false,"3440x1440@60.00",true]]'
ok "two over each other: refused"              "$(change '.[1].x=100')" "two screens lie over each other"
ok "all off: refused"                          "$(change 'map(.on=false)')" "at least one screen has to stay on"
ok "a mode it does not have: refused"          "$(change '.[0].mode="9999x9@1"')" "eDP-1 cannot show 9999x9@1"
ok "words in place of numbers: refused"        "$(change '.[0].x="0 }) os.execute(1)"')" "not a layout"
echo 1 > "$t/norun"
ok "no safety timer: nothing changes"          "$(change '.[0].on=false' | cut -c1-17; now .on)" $'the safety timer \n[true,true]'
rm "$t/norun"
ok "a try starts the timer first"              "$(change '.[0].on=false'; now .on; grep -c 'on-active=15s.*revert' "$t/timer")" $'15\n[false,true]\n1'
ok "nothing is kept yet"                       "$(ls "$t/conf")" ""
ok "a second try still goes back to the start" "$(change '.[0].on=true|.[0].scale=1.5|.[1].x=1280'; s revert; now '[.scale+0,.x]')" $'15\n[[1,0],[1,1920]]'
ok "a try that is over cannot be kept"         "$(s keep 2>&1)" "nothing is being tried"
ok "turned: its height counts as width"        "$(change '.[0].turn=1|.[1].x=1080'; s revert)" 15
change '.[0].on=false|.[1].x=0' > /dev/null; s keep
ok "kept: written for Hyprland, timer stopped" "$(grep -c '^hl.monitor' "$t/conf/screens.lua"; ls "$t/timer" 2>/dev/null; Hyprland --verify-config -c "$t/conf/screens.lua" 2>&1 | tail -1)" $'2\nconfig ok'
plug "$(jq -c '.[0]' "$t/mons")"
ok "the monitor is gone: the panel comes back" "$(s apply; now .on; grep -c disabled\ =\ true "$t/conf/screens.lua")" $'[true]\n0'
plug "$PANEL" "$(M DP-3 Big 1 3440 1440 1920)"
ok "back on another socket: its layout too"    "$(s apply; now '[.name,.on,.x]')" '[["eDP-1",false,0],["DP-3",true,0]]'
: > "$t/did"; s apply
ok "nothing to change: nothing is sent"        "$(wc -c < "$t/did")" 0
change '.[0].on=true|.[0].mirror="DP-3"' > /dev/null; s keep
ok "a copy of the other screen"                "$(now .mirror)" '["DP-3",""]'
ok "the main screen, from Hyprland's rules"    "$(s list | jq -c '[.[]|.main]')" '[false,false]'
: > "$t/did"
ok "another main screen: refused if unknown"   "$(printf 'HDMI-9' | s main 2>&1; ls "$t/conf/screen-order" 2>/dev/null)" "no such screen"
printf 'eDP-1' | s main
ok "another main screen: order kept"           "$(paste -sd' ' "$t/conf/screen-order"; s list | jq -c '[.[]|.main]')" $'eDP-1 DP-1 DP-3\n[true,false]'
ok "its workspaces come along, no others"      "$(cat "$t/did")" $'reload\ndispatch hl.dsp.workspace.move({ workspace = "1", monitor = "eDP-1" })'
printf '#!/bin/sh\n[ "$1" = monitors ] && echo "[{\\"name\\":\\"VGA-1\\"},{\\"name\\":\\"HDMI-A-1\\"},{\\"name\\":\\"eDP-1\\"}]" && exit; [ "$1" = activeworkspace ] && echo "{\\"monitor\\":\\"$ON\\"}" || echo "$2"\n' > "$t/ws-hyprctl"; mkdir "$t/b2"; mv "$t/ws-hyprctl" "$t/b2/hyprctl"; chmod +x "$t/b2/hyprctl"
W() { ON=$1 PATH="$t/b2:$PATH" bash "$here/../../hypr/scripts/workspace-switch.sh" "$2" "$3" | grep -o '"[0-9]*"'; }
ok "number keys follow the order"              "$(W eDP-1 2; W DP-1 2; W DP-3 2 move; W HDMI-A-1 2)" $'"2"\n"12"\n"22"\n"32"'
rm "$t/conf/screen-order"
ok "no order kept: the two of the config"      "$(W DP-2 4; W DP-1 4)" $'"4"\n"14"'
# after an unplug: $1 the workspace shown, $2 the key, $3 action; 1 is empty, 2 and 21 22 32 have windows, 12 is on the other screen
cat > "$t/b2/hyprctl" <<'F'
#!/bin/sh
case "$1" in
  monitors) echo '[{"name":"DP-2"},{"name":"DP-1"}]' ;;
  activeworkspace) echo "{\"monitor\":\"DP-2\",\"id\":$ON}" ;;
  workspaces) echo '[{"id":1,"monitor":"DP-2","windows":0},{"id":2,"monitor":"DP-2","windows":1},{"id":12,"monitor":"DP-1","windows":4},{"id":21,"monitor":"DP-2","windows":1},{"id":22,"monitor":"DP-2","windows":1},{"id":32,"monitor":"DP-2","windows":1},{"id":-98,"monitor":"DP-2","windows":1}]' ;;
  *) echo "$2" ;;
esac
F
ok "its own is empty: the key finds the guest" "$(W 5 1; W 21 1)" $'"21"\n"1"'
ok "its own has windows: that first, then on"  "$(W 5 2; W 2 2; W 22 2; W 32 2)" $'"2"\n"22"\n"32"\n"2"'
ok "no guest there, or moving a window: as before" "$(W 5 3; W 5 1 move)" $'"3"\n"1"'
echo x > "$t/run/selene-lid-panel-here"; hyprctl eval 'hl.monitor({ output = "eDP-1", disabled = true })'
ok "the lid is shut: the panel stays off"      "$(s apply; now .on)" "[false,true]"
ok "the lid of a Hyprland that is gone"        "$(HYPRLAND_INSTANCE_SIGNATURE=next s apply; now .on)" "[true,true]"
rm "$t/run/selene-lid-panel-here"
# a screen comes or goes while something is tried
fresh() { rm -f "$t"/conf/screens.* "$t/run/selene-screens-trial.json" "$t/timer"; }
A=$(M DP-1 Big 1 3440 1440 0); P=$(M eDP-1 Panel 0 1920 1080 0); B=$(M DP-2 Small 2 1920 1080 3440 | jq -c '.disabled=true')
fresh; plug "$A" "$B"; change '.[1].on=true' > /dev/null; plug "$(jq -c '.[1]' "$t/mons")"
ok "the only screen left was off before: it stays on" "$(s apply; now .on; s revert; now .on)" $'[true]\n[true]'
fresh; plug "$P" "$BIG"; change '.[0].scale=1.5|.[1].x=1280' > /dev/null; s keep; plug "$P"; s apply; change '.[0].scale=1.5' > /dev/null
plug "$(jq -c '.[0]' "$t/mons")" "$BIG"; s apply; cp "$t/mons" "$t/tried"; cp "$t/run/selene-screens-trial.json" "$t/open"
ok "one plugged in: refused, and it goes back"  "$(s keep 2>&1; ls "$t/run/selene-screens-trial.json" "$t/timer" 2>/dev/null)" "the screens have changed, look again"
ok "then the layout kept for both is used"     "$(now '[.scale+0,.x]')" '[[1.5,0],[1,1280]]'
cp "$t/tried" "$t/mons"; cp "$t/open" "$t/run/selene-screens-trial.json"
ok "the same when it goes back by itself"      "$(s revert; now '[.scale+0,.x]')" '[[1.5,0],[1,1280]]'
C=$(M DP-3 Other 3 2560 1440 1280); plug "$P"; s apply; change '.[0].scale=1.5' > /dev/null; plug "$(jq -c '.[0]' "$t/mons")" "$C"; s apply
ok "never seen together: what was tried goes"  "$(s revert; now '[.on,.scale+0]')" '[[true,1],[true,1]]'
fresh; plug "$P" "$A"; change '.[0].on=false' > /dev/null; s keep; HYPRLAND_INSTANCE_SIGNATURE=ended change '.[1].scale=1.5' > /dev/null
plug "$(jq -c '.[0]' "$t/mons")"
ok "Hyprland ended during a try: that try is over" "$(HYPRLAND_INSTANCE_SIGNATURE=next s apply; now .on)" "[true]"
fresh; plug "$PANEL" "$BIG"; change '.[1].y=10' > /dev/null; s keep
echo '{broken' > "$t/conf/screens.json"
ok "an unreadable file is put aside"           "$(s apply; ls "$t/conf" | paste -sd' ')" "screens.json.unreadable screens.lua"
bash "$here/js-check.sh" "$here/../screens-logic.js" <<'J' || bad=1
var P = { name: "eDP-1", on: true, mode: "1920x1080@60.00", x: 0, y: 0, scale: 1, turn: 0, mirror: "", modes: ["1920x1080@60.00", "1280x720@60.00"] }
var B = { name: "DP-1", on: true, mode: "3440x1440@144.00", x: 1920, y: 0, scale: 1, turn: 0, mirror: "", modes: ["3440x1440@60.00", "3440x1440@144.00", "2560x1440@60.00"] }
var at = function(l) { return l.map(function(s) { return [s.x, s.y] }) }
is("turned", size(Object.assign({}, B, { turn: 1 })), { w: 1440, h: 3440 })
is("resolutions, rates", [resolutions(B), rates(B, "3440x1440"), best(B, "3440x1440")], [["3440x1440", "2560x1440"], ["144.00", "60.00"], "3440x1440@144.00"])
is("only sizes that give whole pixels", scales(P).map(function(k) { return Math.round(k * 100) }), [100, 125, 133, 150])
is("dropped a bit off: against the edge, lined up", snap([P, B], "DP-1", 1890, 40), { x: 1920, y: 0 })
is("dropped above: over the middle", snap([P, B], "DP-1", -700, -1500), { x: -760, y: -1440 })
is("dropped on top of it: pushed out", snap([P, B], "DP-1", 200, 900), { x: 200, y: 1080 })
is("far away: it still touches", snap([P, B], "DP-1", 9000, 9000), { x: 1920, y: 980 })
is("bigger text: the neighbour closes up", at(change([P, B], "eDP-1", { scale: 1.5 })), [[0, 0], [1280, 0]])
is("a copied screen that goes off frees its copy", change([P, Object.assign({}, B, { mirror: "eDP-1" })], "eDP-1", { on: false })[1].mirror, "")
is("a layout already good is left alone", same(settle([P, B]), [P, B]), true)
J
exit $bad
