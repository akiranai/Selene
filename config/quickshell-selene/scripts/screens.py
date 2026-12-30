#!/usr/bin/env python3
"""screens.py list             the screens as JSON, with how each is set now
           try < layout.json  use a layout for 15 s; it goes back by itself unless `keep` follows
           keep               keep the layout being tried, for this set of screens
           revert             go back now
           apply              (Hyprland, when a screen comes or goes) the layout kept for the screens plugged in
           main < name        this screen gets workspaces 1-10 and the games; the others follow
           adopt              keep what is in use now, if any layout was ever kept

A layout is [{name, on, mode, x, y, scale, turn, mirror}]. Kept layouts live in ~/.config/selene/screens.json,
one per set of screens; the one in use is written to screens.lua, which hyprland.lua reads last. The way back
is a timer of systemd's: it works even when no screen shows anything, or the shell has stopped."""
import fcntl
import json
import os
import re
import subprocess
import sys
import tempfile
import time

HOME = os.path.expanduser("~")
CONF = os.environ.get("SELENE_SCREENS_DIR", HOME + "/.config/selene")
RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
KEPT, LUA, TRIAL = CONF + "/screens.json", CONF + "/screens.lua", RUN + "/selene-screens-trial.json"
HERE = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
LID = RUN + "/selene-lid-panel-" + HERE          # lid.sh: the panel is off because the lid is shut
UNIT, SECONDS = "selene-screens-revert", 15


def fail(why):
    print(why, file=sys.stderr)
    sys.exit(1)


def hypr(*a):
    try:
        return subprocess.run(["hyprctl", *a], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def screens():
    try:
        return json.loads(hypr("monitors", "all", "-j"))
    except ValueError:
        fail("Hyprland does not answer")


def rule(m, all_):
    """how a screen is set now"""
    ids = {str(x["id"]): x["name"] for x in all_}
    mirror = str(m.get("mirrorOf", "none"))
    off = bool(m.get("disabled")) or m["width"] <= 0
    return {"name": m["name"], "on": not off,
            "mode": "preferred" if off else "%dx%d@%.2f" % (m["width"], m["height"], m["refreshRate"]),
            "x": m["x"], "y": m["y"], "scale": round(m["scale"], 4) or 1, "turn": m["transform"],
            "mirror": "" if mirror == "none" else ids.get(mirror, mirror)}


def size(r, m):
    """the room a screen takes on the desktop"""
    got = re.match(r"(\d+)x(\d+)", r["mode"]) or re.match(r"(\d+)x(\d+)", (m.get("availableModes") or ["1920x1080"])[0])
    w, h = int(got[1]) / r["scale"], int(got[2]) / r["scale"]
    return (h, w) if r["turn"] % 2 else (w, h)


def check(layout, all_):
    """a clean copy of a layout, or a reason"""
    by, out = {m["name"]: m for m in all_}, []
    if not isinstance(layout, list):
        fail("not a layout")
    for r in layout:
        m = by.get(r.get("name")) if isinstance(r, dict) else None
        if not m or not re.fullmatch(r"[A-Za-z0-9_.-]+", m["name"]):
            fail("no such screen")
        try:
            c = {"name": m["name"], "on": bool(r["on"]), "mode": str(r["mode"]), "x": round(r["x"]), "y": round(r["y"]),
                 "scale": round(float(r["scale"]), 4), "turn": int(r["turn"]), "mirror": str(r.get("mirror") or "")}
        except (KeyError, TypeError, ValueError, OverflowError):
            fail("not a layout")
        modes = [x.removesuffix("Hz") for x in m.get("availableModes") or []]
        if c["mode"] not in modes + ["preferred", rule(m, all_)["mode"]]:
            fail("%s cannot show %s" % (c["name"], c["mode"]))
        if not 0.5 <= c["scale"] <= 4 or c["turn"] not in range(8) or max(abs(c["x"]), abs(c["y"])) > 60000:
            fail("not a layout")
        out.append(c)
    if len({c["name"] for c in out}) != len(all_) or len(out) != len(all_):
        fail("the screens have changed, look again")
    real = {c["name"]: c for c in out if c["on"] and not c["mirror"]}
    if not real:
        fail("at least one screen has to stay on")
    for c in out:
        if c["on"] and c["mirror"] and c["mirror"] not in real:
            fail("%s cannot copy %s" % (c["name"], c["mirror"]))
    box = [(c["x"], c["y"], *size(c, by[n])) for n, c in real.items()]
    for i, a in enumerate(box):
        for b in box[:i]:
            if a[0] < b[0] + b[2] - 1 and b[0] < a[0] + a[2] - 1 and a[1] < b[1] + b[3] - 1 and b[1] < a[1] + a[3] - 1:
                fail("two screens lie over each other")
    return out


def order():
    """the screens by rank: whose workspaces are 1-10, 11-20, 21-30"""
    try:
        rules = {r.get("workspaceString"): r.get("monitor") for r in json.loads(hypr("workspacerules", "-j"))}
    except (ValueError, AttributeError, TypeError):
        return []
    out = []
    for i in range(1, 100, 10):
        n = rules.get(str(i))
        if n and n not in out:
            out.append(n)
    return out


def set_main(name, all_):
    here = [m["name"] for m in all_]
    if name not in here:
        fail("no such screen")
    new = [name] + [n for n in order() + sorted(here) if n != name]
    new = list(dict.fromkeys(new))
    write(CONF + "/screen-order", "".join(n + "\n" for n in new))
    hypr("reload")          # hyprland.lua reads the order again
    time.sleep(float(os.environ.get("SELENE_SCREENS_WAIT", "0.8")) / 2)
    try:
        spaces = json.loads(hypr("workspaces", "-j"))
    except ValueError:
        return
    on = {m["name"] for m in all_ if not m.get("disabled")}
    for w in sorted(spaces, key=lambda w: w["id"]):          # those that exist already go to their new screen
        rank = (w["id"] - 1) // 10
        if w["id"] > 0 and rank < len(new) and new[rank] in on and w["monitor"] != new[rank]:
            hypr("dispatch", 'hl.dsp.workspace.move({ workspace = "%d", monitor = "%s" })' % (w["id"], new[rank]))


def lua(r):
    if not r["on"]:
        return 'hl.monitor({ output = "%s", disabled = true })' % r["name"]
    pos = "auto" if r["mirror"] or r.get("auto") else "%dx%d" % (r["x"], r["y"])
    return 'hl.monitor({ output = "%s", mode = "%s", position = "%s", scale = %g, transform = %d, mirror = "%s", disabled = false })' % (
        r["name"], r["mode"], pos, r["scale"], r["turn"], r["mirror"])


def same(r, now):
    if r["on"] != now["on"]:
        return False
    if not r["on"]:
        return True
    keys = ("mode", "scale", "turn", "mirror") + (() if r["mirror"] else ("x", "y"))
    return all(abs(r[k] - now[k]) < 0.02 if k == "scale" else r[k] == now[k] for k in keys)


def use(layout):
    """screens that come on first, so there is never a moment without one"""
    todo = [lua(r) for r in sorted(layout, key=lambda r: (not r["on"], bool(r["mirror"])))]
    if todo:
        hypr("eval", " ".join(todo))


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".screens")
    with os.fdopen(fd, "w") as f:
        f.write(text)
    os.replace(tmp, path)


def kept():
    try:
        d = json.load(open(KEPT))
        return [s for s in d if isinstance(s, list)] if isinstance(d, list) else []
    except FileNotFoundError:
        return []
    except (OSError, ValueError):
        if os.path.exists(KEPT):
            os.replace(KEPT, KEPT + ".unreadable")
        return []


def called(m):
    return m.get("description") or m["name"]          # the same screen on another socket is still that screen


def store(layout, all_):
    by = {m["name"]: called(m) for m in all_}
    mine = [dict(r, screen=by[r["name"]]) for r in layout]
    key = sorted(by.values())
    write(KEPT, json.dumps([mine] + [s for s in kept() if sorted(r.get("screen", "") for r in s) != key][:19], indent=1))
    write_lua(layout)


def write_lua(layout):
    write(LUA, "-- written by Selene (Settings, Screens): the layout in use. hyprland.lua reads it last.\n" + "".join(lua(r) + "\n" for r in layout))


def find(all_):
    """the kept layout for these screens, with the names their sockets have today"""
    key = sorted(called(m) for m in all_)
    for s in kept():
        try:
            if sorted(r["screen"] for r in s) != key:
                continue
            free, new = sorted(all_, key=lambda m: m["name"]), {}
            for r in sorted(s, key=lambda r: r["name"]):
                m = next((m for m in free if called(m) == r["screen"] and m["name"] == r["name"]), None) or next(m for m in free if called(m) == r["screen"])
                free.remove(m)
                new[r["name"]] = m["name"]
            return [dict({k: r[k] for k in ("on", "mode", "x", "y", "scale", "turn")}, name=new[r["name"]], mirror=new.get(r["mirror"], "")) for r in s]
        except (KeyError, TypeError, StopIteration):
            continue
    return None


def lit(r):
    return dict(r, on=True, mode="preferred", mirror="", scale=r["scale"] or 1, auto=True)


def settle(all_, now, old):
    """the layout kept for the screens plugged in; none kept: like `old`"""
    layout = find(all_)
    if layout is None:
        # screens never arranged together: none may stay dark or show a copy because of another set's layout
        layout = [r if r["on"] and not r["mirror"] else lit(r) for r in old]
    shut = os.path.exists(LID) and os.path.getsize(LID) > 0
    lid = [r["name"] for r in layout if shut and re.match(r"eDP|LVDS|DSI", r["name"])]
    if lid and any(r["on"] and r["name"] not in lid for r in layout):
        layout = [r for r in layout if r["name"] not in lid]          # lid.sh has the panel
    by = {r["name"]: r for r in now}
    write_lua(layout)
    use([r for r in layout if not same(r, by[r["name"]])])          # one time only: right after it Hyprland still tells the old state


def timer(on):
    subprocess.run(["systemctl", "--user", "stop", UNIT + ".timer"], capture_output=True)
    if not on:
        return True
    keep = ["--setenv=%s=%s" % (k, os.environ[k]) for k in ("HYPRLAND_INSTANCE_SIGNATURE", "XDG_RUNTIME_DIR", "SELENE_SCREENS_DIR") if k in os.environ]
    return subprocess.run(["systemd-run", "--user", "--collect", "--quiet", "--unit=" + UNIT, "--on-active=%ds" % SECONDS,
                           "--timer-property=AccuracySec=200ms", *keep, sys.executable, os.path.realpath(__file__), "revert"], capture_output=True).returncode == 0


def trial():
    try:
        t = json.load(open(TRIAL))
    except (OSError, ValueError):
        return None
    return t if t.get("of") == HERE else None          # it ended with the Hyprland it was made in


def main(what, given=""):
    all_ = screens()
    now = [rule(m, all_) for m in all_]
    if what == "list":
        first = (order() or [""])[0]
        modes = [[x.removesuffix("Hz") for x in m.get("availableModes") or []] for m in all_]
        print(json.dumps([dict(r, main=r["name"] == first, title=" ".join(x for x in (m.get("make", ""), m.get("model", "")) if x).strip() or m["name"],
                               panel=bool(re.match(r"eDP|LVDS|DSI", m["name"])), modes=l if r["mode"] in l + ["preferred"] else l + [r["mode"]])          # also one of the user's own making
                          for r, m, l in zip(now, all_, modes)]))
    elif what == "try":
        try:
            layout = check(json.loads(given), all_)
        except ValueError:
            fail("not a layout")
        old = trial()
        write(TRIAL, json.dumps({"of": HERE, "before": old["before"] if old else now, "new": layout}))
        if not timer(True):
            os.remove(TRIAL)
            fail("the safety timer did not start, so nothing was changed")
        use(layout)
        print(SECONDS)
    elif what == "keep":
        t = trial()
        if not t:
            fail("nothing is being tried")
        try:
            layout = check(t["new"], all_)
        except SystemExit:          # a screen came or went: said, and back at once
            main("revert")
            raise
        timer(False)
        os.remove(TRIAL)
        store(layout, all_)
    elif what == "revert":
        t = trial()
        if t:
            os.remove(TRIAL)
            was = {r["name"]: r for r in t["before"]}
            back = [was[r["name"]] for r in now if r["name"] in was]
            if len(back) == len(was) == len(now) or not os.path.exists(LUA):
                use(back if any(r["on"] and not r["mirror"] for r in back) else map(lit, back))          # those that were on are gone
            else:          # a screen came or went, and `apply` left it to us
                settle(all_, now, [was.get(r["name"], r) for r in now])
        timer(False)
    elif what == "main":
        if trial():
            fail("a layout is being tried")
        set_main(given.strip(), all_)
    elif what == "adopt":
        if os.path.exists(LUA) and not trial():
            store(now, all_)
    elif what == "apply":
        if trial() or not os.path.exists(LUA):
            return
        settle(all_, now, now)
    else:
        fail(__doc__)


if len(sys.argv) != 2:
    fail(__doc__)
if sys.argv[1] == "list":
    main("list")
    sys.exit()
given = sys.stdin.read() if sys.argv[1] in ("try", "main") else ""          # before the lock: whoever writes it may need us
with open(RUN + "/selene-screens.lock", "w") as lock:
    fcntl.flock(lock, fcntl.LOCK_EX)          # two screens plugged in together: one after the other
    if sys.argv[1] == "apply":
        time.sleep(float(os.environ.get("SELENE_SCREENS_WAIT", "0.8")))          # let the outputs settle
    main(sys.argv[1], given)
