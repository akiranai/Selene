#!/usr/bin/env python3
"""hypr-options.py list            Hyprland's options that Settings offers, as JSON: {name: {v: value now, was: the config's own}}
                try < {name: value}  use them now; they go back after 15 s unless `keep` follows. null = the config's own value
                keep                 keep what is being tried
                revert               go back now

Kept values live in ~/.config/selene/hypr.json and are written to hypr.lua, which hyprland.lua reads last. The way
back is a timer of systemd's, so it works even with a setting that makes the mouse or the screen unusable."""
import fcntl
import json
import os
import re
import subprocess
import sys
import tempfile

HOME = os.path.expanduser("~")
CONF = os.environ.get("SELENE_HYPR_DIR", HOME + "/.config/selene")
RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
KEPT, LUA, TRIAL = CONF + "/hypr.json", CONF + "/hypr.lua", RUN + "/selene-hypr-trial.json"
UNIT, SECONDS = "selene-hypr-revert", 15

# name → (lowest, highest) for numbers (with a dot: fractions), bool, or the words allowed
OPTIONS = {
    "general:gaps_in": (0, 60), "general:gaps_out": (0, 120), "general:border_size": (0, 12),
    "general:resize_on_border": bool, "general:layout": ("dwindle", "master", "scrolling", "monocle"),
    "decoration:rounding": (0, 40), "decoration:active_opacity": (0.3, 1.0), "decoration:inactive_opacity": (0.3, 1.0),
    "decoration:dim_inactive": bool, "decoration:dim_strength": (0.0, 0.9), "decoration:shadow:enabled": bool,
    "decoration:motion_blur:enabled": bool,
    "decoration:blur:enabled": bool, "decoration:blur:size": (1, 20), "decoration:blur:passes": (1, 5),
    "input:sensitivity": (-1.0, 1.0), "input:accel_profile": ("adaptive", "flat"), "input:follow_mouse": (0, 3),
    "input:scroll_factor": (0.1, 5.0), "input:natural_scroll": bool, "input:left_handed": bool,
    "input:repeat_rate": (5, 100), "input:repeat_delay": (100, 1500), "input:numlock_by_default": bool,
    "input:touchpad:natural_scroll": bool, "input:touchpad:tap_to_click": bool, "input:touchpad:disable_while_typing": bool,
    "input:touchpad:scroll_factor": (0.1, 5.0),
    "cursor:inactive_timeout": (0, 60), "misc:vrr": (0, 3),
}


def fail(why):
    print(why, file=sys.stderr)
    sys.exit(1)


def hypr(*a):
    try:
        return subprocess.run(["hyprctl", *a], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def fraction(kind):
    return isinstance(kind, tuple) and isinstance(kind[0], float)


def clean(name, v):
    """a value this option can take, or a reason"""
    kind = OPTIONS.get(name)
    if kind is None:
        fail("no such option: %s" % name)
    if kind is bool:
        return v if isinstance(v, bool) else fail("%s is on or off" % name)
    if isinstance(kind[0], str):
        return v if v in kind else fail("%s cannot be %s" % (name, v))
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not kind[0] <= v <= kind[1]:
        fail("%s goes from %g to %g" % (name, kind[0], kind[1]))
    return round(float(v), 3) if fraction(kind) else round(v)


def read():
    """what Hyprland uses now; options this version does not know are left out"""
    out = {}
    answers = hypr("--batch", "-j", " ; ".join("getoption " + n for n in OPTIONS))
    for m in re.finditer(r"\{[^{}]*\}", answers):
        try:
            d = json.loads(m[0])
        except ValueError:
            continue
        n = d.get("option")
        if n not in OPTIONS:
            continue
        kind = OPTIONS[n]
        if "css" in d:
            v = int((re.findall(r"-?\d+", str(d["css"])) or ["0"])[0])
        else:
            v = next((d[k] for k in ("bool", "int", "float", "str", "custom") if k in d), None)
        if kind is bool:
            v = bool(v)
        elif isinstance(kind[0], str):
            v = kind[0] if v in (None, "", "[[EMPTY]]") else str(v)      # nothing chosen: what a mouse has by itself. Hyprland takes no empty word back
        elif isinstance(v, (int, float)):
            v = round(float(v), 3) if fraction(kind) else round(v)
        else:
            continue
        out[n] = v
    return out


def lua(name, v):
    said = json.dumps(v) if not isinstance(v, float) else "%g" % v
    *path, last = name.split(":")
    return "hl.config({ " + "".join(p + " = { " for p in path) + last + " = " + said + " }" * len(path) + " })"


def use(values):
    if values:
        hypr("eval", " ".join(lua(n, v) for n, v in values.items()))


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".hypr")
    with os.fdopen(fd, "w") as f:
        f.write(text)
    os.replace(tmp, path)


def load(path):
    try:
        d = json.load(open(path))
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def timer(on):
    subprocess.run(["systemctl", "--user", "stop", UNIT + ".timer"], capture_output=True)
    if not on:
        return True
    keep = ["--setenv=%s=%s" % (k, os.environ[k]) for k in ("HYPRLAND_INSTANCE_SIGNATURE", "XDG_RUNTIME_DIR", "SELENE_HYPR_DIR") if k in os.environ]
    return subprocess.run(["systemd-run", "--user", "--collect", "--quiet", "--unit=" + UNIT, "--on-active=%ds" % SECONDS,
                           "--timer-property=AccuracySec=200ms", *keep, sys.executable, os.path.realpath(__file__), "revert"], capture_output=True).returncode == 0


def main(what, given=""):
    kept = load(KEPT)
    if what == "list":
        now = read()
        if not now:
            fail("Hyprland does not answer")
        print(json.dumps({n: {"v": v, "was": kept.get(n, {}).get("was", v), "kept": n in kept} for n, v in now.items()}))
    elif what == "try":
        try:
            asked = json.loads(given)
        except ValueError:
            asked = None
        if not isinstance(asked, dict) or not asked:
            fail("nothing to try")
        now, old = read(), load(TRIAL)
        before, new, own = old.get("before", {}), old.get("new", {}), old.get("was", {})
        todo = {}
        for n, v in asked.items():
            if n in OPTIONS and n not in now:
                fail("this Hyprland has no %s" % n)
            was = kept.get(n, {}).get("was", own.get(n, now.get(n)))
            todo[n] = was if v is None else clean(n, v)
            before.setdefault(n, now[n]); own.setdefault(n, was); new[n] = todo[n]
        write(TRIAL, json.dumps({"before": before, "new": new, "was": own}))
        if not timer(True):
            if old: write(TRIAL, json.dumps(old))
            else: os.remove(TRIAL)
            fail("the safety timer did not start, so nothing was changed")
        use(todo)
        print(SECONDS)
    elif what == "keep":
        t = load(TRIAL)
        if not t:
            fail("nothing is being tried")
        timer(False)
        os.remove(TRIAL)
        for n, v in t["new"].items():
            if v == t["was"][n]: kept.pop(n, None)          # the config's own again: nothing to remember
            else: kept[n] = {"v": clean(n, v), "was": t["was"][n]}
        write(KEPT, json.dumps(kept, indent=1))
        write(LUA, "-- written by Selene (Settings, Windows and mouse). hyprland.lua reads it last.\n" + "".join(lua(n, k["v"]) + "\n" for n, k in kept.items()))
    elif what == "revert":
        t = load(TRIAL)
        if t:
            os.remove(TRIAL)
            use(t["before"])
        timer(False)
    else:
        fail(__doc__)


if len(sys.argv) != 2:
    fail(__doc__)
given = sys.stdin.read() if sys.argv[1] == "try" else ""          # before the lock: whoever writes it may need us
with open(RUN + "/selene-hypr.lock", "w") as lock:
    fcntl.flock(lock, fcntl.LOCK_EX)
    main(sys.argv[1], given)
