#!/usr/bin/env python3
# adopt-monitors.py <hyprland.lua> [--add <output> | --fresh]  < `hyprctl monitors -j`
# Rewrites each named hl.monitor block to the mode, position and scale that screen has right now,
# so installing on a new machine (a laptop at scale 1.5, say) keeps its layout.
# --fresh (a new install) lets Hyprland place the named screens that are not plugged in.
# --add also gives that output a block of its own when it has none.
import json
import os
import re
import shutil
import sys

path = sys.argv[1]
now = {m["name"]: m for m in json.load(sys.stdin)}
text = open(path).read()


def block(m):
    body = m.group(0)
    name = re.search(r'output\s*=\s*"([^"]+)"', body)
    mon = now.get(name.group(1)) if name else None
    if not mon and not ("--fresh" in sys.argv and name and name.group(1)):
        return body
    vals = {"mode": '"preferred"', "position": '"auto"', "scale": '"auto"'} if not mon else {
        "mode": '"%dx%d@%.2f"' % (mon["width"], mon["height"], mon["refreshRate"]),
        "position": '"%dx%d"' % (mon["x"], mon["y"]),
        "scale": "%g" % round(mon["scale"], 4),
    }
    for key, val in vals.items():
        body = re.sub(r"(\b%s\s*=\s*)[^,\n]+" % key, lambda k: k.group(1) + val, body)
    return body


text = re.sub(r"^hl\.monitor\(\{.*?^\}\)", block, text, flags=re.S | re.M)
if len(sys.argv) > 3 and sys.argv[2] == "--add" and sys.argv[3] in now:
    name = sys.argv[3]
    if not re.search(r'^hl\.monitor\(\{[^}]*output\s*=\s*"%s"' % re.escape(name), text, re.M):
        new = block(re.match(r"(?s).*", 'hl.monitor({\n    output   = "%s",\n    mode     = "",\n    position = "",\n    scale    = 1,\n})\n' % name))
        at = re.search(r"^(-- [^\n]*\n)?hl\.monitor\(\{", text, re.M)
        text = text[:at.start()] + new + text[at.start():] if at else text + "\n" + new
tmp = os.path.realpath(path) + ".new"
with open(tmp, "w") as f:
    f.write(text)
shutil.copymode(path, tmp)
os.replace(tmp, os.path.realpath(path))
