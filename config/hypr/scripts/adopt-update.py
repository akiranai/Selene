#!/usr/bin/env python3
# adopt-update.py <repo> <hypr dir> <stamp>: brings the Hyprland files of this release into a copy that is already there.
# A file you never changed is replaced. A file you changed is merged: your changes stay, the new lines come in, and where
# both changed the same lines yours stay and the place is named. The earlier versions come from the git history of <repo>.
# A copy of the folder is made first, only when something changes. Ends with 3 when it cannot tell (no history).
import difflib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

repo, hypr, stamp = os.path.realpath(sys.argv[1]), sys.argv[2].rstrip("/"), sys.argv[3]
new_dir = os.path.join(repo, "config", "hypr")
home = os.environ["HOME"]
MAIN = "hyprland.lua"
SCREENS = (MAIN, "scripts/workspace-switch.sh")  # where the installer writes your screen names


def say(mark, text):
    print("  %s %s" % (mark, text) if mark else "    " + text)


def inside_repo(path):
    real = os.path.realpath(path)
    return real == repo or real.startswith(repo + os.sep)


def read(path):
    with open(path, "rb") as f:
        return f.read()


def git(*args):
    return subprocess.run(["git", "-C", repo, *args], check=True, capture_output=True).stdout


def history():
    """{file: [blob ids, oldest first]} of everything that was ever in config/hypr"""
    log = git("log", "--reverse", "--topo-order", "--no-renames", "--relative", "--format=", "--raw", "--no-abbrev", "--", "config/hypr")
    found = {}
    for line in log.decode("utf-8", "replace").splitlines():
        meta, _, path = line.partition("\t")
        blob = meta.split()[3]
        if blob.strip("0") and path.startswith("config/hypr/"):
            ids = found.setdefault(path[len("config/hypr/"):], [])
            if blob not in ids:
                ids.append(blob)
    return found


def screen_names(text):
    """the main and the second screen as they stand in your hyprland.lua"""
    name = r'"([A-Za-z0-9_.-]+)"'
    m = re.search(r"^local screens = \{ %s, %s \}" % (name, name), text, re.M)
    if m:
        return m.group(1), m.group(2)
    a = re.search(r"tostring\(i\),\s*monitor = " + name, text)
    b = re.search(r"tostring\(i \+ 10\),\s*monitor = " + name, text)
    return (a.group(1), b.group(1)) if a and b else ("DP-2", "DP-1")


def as_yours(data, rel, mine):
    """a shipped file the way the installer would have written it for you: paths, screen names, keyboard"""
    data = re.sub(rb"/home/[a-z_][a-z0-9_-]*/", lambda m: os.fsencode(home) + b"/", data)
    if rel in SCREENS:
        a, b = (n.encode() for n in names)
        data = data.replace(b"DP-2", b"\1").replace(b"DP-1", b"\2").replace(b"\1", a).replace(b"\2", b)
    if rel == MAIN and mine is not None:
        for key in (rb"kb_layout", rb"kb_variant"):
            line = rb"(?m)^[ \t]*" + key + rb"[ \t]*=.*$"
            yours = re.search(line, mine)
            if yours:
                data = re.sub(line, lambda m: yours.group(0), data, count=1)
    return data


def distance(a, b):
    a, b = a.splitlines(), b.splitlines()
    same = sum(m.size for m in difflib.SequenceMatcher(None, a, b, autojunk=False).get_matching_blocks())
    return len(a) + len(b) - 2 * same


def hunks(base, other, side):
    """the places where <other> differs from <base>: (from, to, the lines there now, whose)"""
    ops = difflib.SequenceMatcher(None, base, other, autojunk=False).get_opcodes()
    return [(i, j, other[k:m], side) for tag, i, j, k, m in ops if tag != "equal"]


def merge(mine, base, new):
    """-> (merged, clashes, doubled), both lists of (line, your first line there). Lines that only touch each other do not
    clash. Where both changed the same lines yours stay; where both only put lines in at one place, both are kept."""
    mine, base, new = (d.splitlines(True) for d in (mine, base, new))
    for part in (mine, base, new):
        if part and not part[-1].endswith(b"\n"):
            part[-1] += b"\n"

    def meet(a, b):
        return (a[0] < b[1] and b[0] < a[1]) or a[0] == a[1] == b[0] == b[1]

    groups = []
    for h in sorted(hunks(base, mine, "yours") + hunks(base, new, "new"), key=lambda h: (h[0], h[1])):
        if groups and any(meet(h, o) for o in groups[-1]):
            groups[-1].append(h)
        else:
            groups.append([h])
    out, clashes, doubled, done = [], [], [], 0
    for group in groups:
        low, high = min(h[0] for h in group), max(h[1] for h in group)
        out += base[done:low]
        done = high
        texts = {}
        for side in ("yours", "new"):
            part, at = [], low
            for i, j, lines, whose in group:
                if whose == side:
                    part += base[at:i] + lines
                    at = j
            texts[side] = part + base[at:high]
        sides = {h[3] for h in group}
        if len(sides) == 1 or texts["yours"] == texts["new"]:
            out += texts[sides.pop()]
            continue
        own = next((h for h in group if h[3] == "yours"))
        at = len(out) + own[0] - low + 1
        first = next((l.decode("utf-8", "replace").strip() for l in own[2] if l.strip()), "(you took lines out here)")
        if low == high:  # at the end of the file the new lines go last (the options of Settings stand there), else yours
            if high == len(base):
                out += texts["yours"] + texts["new"]
            else:
                at += len(texts["new"])
                out += texts["new"] + texts["yours"]
            doubled.append((at, first))
        else:
            out += texts["yours"]
            clashes.append((at, first))
    return b"".join(out + base[done:]), clashes, doubled


def faults(rel, data):
    """the checks that this file fails, as a set of names; nothing is started by them"""
    bad = set()

    def fails(cmd, **kw):
        try:
            return subprocess.run(cmd, capture_output=True, timeout=60, **kw).returncode != 0
        except (OSError, subprocess.TimeoutExpired):
            return False  # that check is not to be had here

    if rel.endswith(".py"):
        try:
            compile(data, rel, "exec")
        except (SyntaxError, ValueError):
            bad.add("python")
    elif rel.endswith(".json"):
        try:
            json.loads(data)
        except ValueError:
            bad.add("json")
    elif rel.endswith(".sh") and fails(["bash", "-n"], input=data):
        bad.add("bash")
    elif rel.endswith(".lua"):
        if shutil.which("luac") and fails(["luac", "-p", "-"], input=data):
            bad.add("lua")
        if rel == MAIN and shutil.which("Hyprland"):
            # beside the real one, so that require() finds what you split off; what the file would start is made silent
            probe = os.path.join(hypr, ".selene-check.lua")
            try:
                with open(probe, "wb") as f:
                    f.write(b"if hl then hl.exec_cmd = function() end end os.execute = function() end " + data)
                with tempfile.TemporaryDirectory() as run_dir:
                    env = {k: v for k, v in os.environ.items() if k not in ("HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY")}
                    if fails(["Hyprland", "--verify-config", "-c", probe], env=dict(env, XDG_RUNTIME_DIR=run_dir)):
                        bad.add("Hyprland")
            except OSError:
                pass
            finally:
                if os.path.exists(probe):
                    os.remove(probe)
    return bad


if inside_repo(hypr) or (os.path.islink(hypr) and os.path.isdir(os.path.join(os.path.realpath(hypr), "..", "quickshell-selene"))):
    say("●", "%s is linked into Selene's folder - git pull has updated it, nothing to do" % hypr)
    sys.exit(0)

names = ("DP-2", "DP-1")
try:
    names = screen_names(read(os.path.join(hypr, MAIN)).decode("utf-8", "replace"))
except OSError:
    pass

files = []  # (file, the shipped one, yours or None)
for folder, dirs, found in os.walk(new_dir):
    dirs[:] = [d for d in dirs if d != "__pycache__"]
    for name in found:
        if name.endswith((".bak", "-bak")):
            continue
        rel = os.path.relpath(os.path.join(folder, name), new_dir)
        path = os.path.join(hypr, rel)
        try:
            mine = read(path) if os.path.exists(path) else None
        except OSError:
            mine = False  # there, but not readable
        files.append((rel, read(os.path.join(folder, name)), mine))
files.sort(key=lambda f: (f[0] == MAIN, f[0]))  # hyprland.lua last: a running Hyprland reads it at once

if all(mine not in (None, False) and mine == as_yours(new, rel, mine) for rel, new, mine in files):
    say("●", "%s is up to date" % hypr)
    sys.exit(0)

try:
    past = history()
    blobs = {}

    def blob(i):
        if i not in blobs:
            blobs[i] = git("cat-file", "blob", i)
        return blobs[i]

    main_now = read(os.path.join(new_dir, MAIN))
    if not any(blob(i) != main_now for i in past.get(MAIN, [])):
        sys.exit(3)
except (OSError, subprocess.CalledProcessError):
    say("!", "the git history of %s could not be read" % repo)
    sys.exit(3)

changes, added, replaced, merged, notes = [], [], [], [], []
for rel, shipped, mine in files:
    path = os.path.join(hypr, rel)
    try:
        if mine is False:
            notes.append(("%s cannot be read - left as it is" % rel, []))
            continue
        if inside_repo(path):
            continue
        new = as_yours(shipped, rel, mine)
        if mine == new:
            continue
        if mine is None:
            if os.path.lexists(path):
                notes.append(("%s is a link that leads nowhere - left as it is" % rel, []))
                continue
            changes.append((rel, new))
            added.append(rel)
            continue
        before = [as_yours(blob(i), rel, mine) for i in past.get(rel, [])]
        places, doubled, broken = [], [], set()
        if mine in before:
            result = new
        elif all(b == new for b in before):
            continue  # this release changed nothing in it
        elif b"\0" in mine or b"\0" in new:
            notes.append(("%s is one you changed - yours stays" % rel, ["the new one: " + os.path.join(new_dir, rel)]))
            continue
        else:
            base = min(before, key=lambda b: distance(mine, b))  # of equals the oldest
            result, places, doubled = merge(mine, base, new)
            if result != mine:
                broken = faults(rel, result) - faults(rel, mine)
        if broken:
            notes.append(("%s: yours and the new one do not fit together (%s says no) - YOURS stays, without what is new in it"
                          % (rel, ", ".join(sorted(broken))), ["put the new lines in by hand from " + os.path.join(new_dir, rel)]))
            continue
        if result != mine and not os.access(path, os.W_OK):
            notes.append(("%s is read-only - left as it is, without what is new in it" % rel, ["the new one: " + os.path.join(new_dir, rel)]))
            continue
        if places:
            notes.append(("%s: you and this release changed the same lines - yours stay" % rel,
                          ["line %d: %s" % (n, t[:90]) for n, t in places] + ["the new one: " + os.path.join(new_dir, rel)]))
        if doubled and result != mine:
            notes.append(("%s: you and this release both added lines at one place - both are there, have a look" % rel,
                          ["line %d: %s" % (n, t[:90]) for n, t in doubled]))
        if result != mine:
            changes.append((rel, result))
            (replaced if mine in before else merged).append(rel)
    except (OSError, subprocess.CalledProcessError) as e:
        notes.append(("%s could not be updated (%s)" % (rel, e), []))

done = 0
if changes:
    copy = "%s.bak-%s" % (hypr, stamp)
    while os.path.lexists(copy):
        copy += "+"
    try:
        shutil.copytree(hypr, copy, ignore_dangling_symlinks=True)
    except (OSError, shutil.Error) as e:
        say("!", "no copy of %s could be made, so nothing in it was changed (%s)" % (hypr, str(e)[:200]))
        sys.exit(0)
    for rel, data in changes:
        path = os.path.realpath(os.path.join(hypr, rel))
        try:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            source = os.stat(os.path.join(new_dir, rel)).st_mode
            mode = (os.stat(path).st_mode | source & 0o111) if os.path.exists(path) else source
            with open(path + ".new", "wb") as f:
                f.write(data)
            os.chmod(path + ".new", mode & 0o7777)
            os.replace(path + ".new", path)
            done += 1
        except OSError as e:
            notes.append(("%s could not be written (%s)" % (rel, e.strerror), []))
    say("●", "updated %s - %d new, %d replaced, %d merged with your changes" % (hypr, len(added), len(replaced), len(merged)))
    if merged:
        say("", "merged: " + ", ".join(merged))
    say("", "how it was before: " + copy)
elif not notes:
    say("●", "%s is up to date, your changes are in it" % hypr)
for head, lines in notes:
    say("!", head)
    for line in lines:
        say("", line)
