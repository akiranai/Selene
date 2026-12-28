#!/usr/bin/env python3
"""check-uniform.py - keeps the look in one piece. Fails when a file
  - animates without asking the motion switch (a Behavior with no `enabled:`),
  - sets words in a fixed size (use Theme.textXX or Theme.cfs(n), so the text-size setting reaches them),
  - scales a Theme.textXX size twice, or fills a panel with its own shade of midnight (use Theme.panelFill),
  - writes a colour as numbers: it would stay blue in a red palette (use Theme.tint(Theme.xxx, a); greys are fine),
  - draws a filled sign of the icon font the usual way: small holes where its outlines lie over each other
    (add renderType: Text.CurveRendering),
  - leaves stairs at an edge: a Shape without Shape.CurveRenderer, a MultiEffect mask without maskSpreadAtMin, the icon of a
    program without mipmap (it is shown much smaller than its file), a painted picture with a yes/no mask."""
import re, sys
from pathlib import Path

# things in the sky have colours of their own (stars, planets, lightning), Painted.qml is where the painted colours come from; the earlier lock screen and the screen saver keep theirs
OWN = {"Painted.qml", "SkyData.qml", "SkyChart.qml", "Meteore.qml", "WeatherFX.qml", "LockContent.qml", "IdleScreensaver.qml"}

root = Path(__file__).resolve().parent.parent
bad = []
for f in sorted([*root.glob("*.qml"), *root.glob("overlays/*.qml"), *root.glob("overlays/settings/*.qml"), *root.glob("bar/*.qml")]):
    if f.name.startswith("dev-"):
        continue
    text = f.read_text(); lines = text.split("\n")
    for i, l in enumerate(lines):
        say = lambda what: bad.append(f"{f.relative_to(root)}:{i + 1}: {what}")
        if re.search(r"Behavior on [\w.]+\s*\{", l) and "enabled" not in l + "".join(lines[i + 1:i + 3]):
            say("animation without `enabled: Motion.on`")
        if re.search(r"font\.family: Theme\.font(Sans|Mono)\b", l) and re.search(r"pixelSize: *\d+\b", l):
            say("words in a fixed size")
        if re.search(r"cfs\(Theme\.text[A-Z]", l):
            say("size scaled twice")
        if f.name != "Theme.qml" and re.search(r"tint\(Theme\.midnight, 0?\.9", l):
            say("panel fill written by hand")
        if '"tnum"' in l and "Theme.fontMono" not in " ".join(lines[max(0, i - 4):i + 2]):
            say("figures of equal width asked of a font that has none, the number trembles while it runs")
        for m in re.finditer(r"Qt\.rgba\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)\s*,", l):
            rgb = [float(x) for x in m.groups()]
            if f.name not in OWN and max(rgb) - min(rgb) > 0.06 and not l[:m.start()].endswith("Qt.tint(Painted.tones[2], "):      # brass laid over a palette colour
                say("a colour written as numbers, it does not follow the palette")
    for m in re.finditer(r'font\.variableAxes: *\(\{ *"FILL": *([^,}]+)', text):
        if m.group(1).strip() in ("0", "0.0"):
            continue
        a, d = m.start(), 0                     # the block it stands in, from brace to brace
        while a > 0 and not (text[a] == "{" and d == 0 and a < text.rfind("(", 0, m.end())):
            a -= 1; d += (text[a] == "}") - (text[a] == "{" and d > 0)
        e, d = m.end(), 1
        while e < len(text) and d >= 0:
            d += (text[e] == "{") - (text[e] == "}"); e += 1
        if "renderType" not in text[a:e]:
            i = text.count("\n", 0, m.start()); bad.append(f"{f.relative_to(root)}:{i + 1}: a filled sign without CurveRendering, it gets holes")
    for kind, wants, only, what in ((r"\bShape", "CurveRenderer", "", "a Shape without CurveRenderer, its edges get stairs"),
                                    (r"\bMultiEffect", "maskSpreadAtMin", "maskEnabled", "a mask without maskSpreadAtMin, it is cut hard"),
                                    (r"\b(?:Icon)?Image", "mipmap: true", "iconUrl(", "a program's icon without mipmap, it gets rough when small")):
        for m in re.finditer(kind + r" *\{", text):
            e, d = m.end(), 1
            while e < len(text) and d > 0:
                d += (text[e] == "{") - (text[e] == "}"); e += 1
            block = text[m.start():e]
            if only in block and wants not in block:
                bad.append(f"{f.relative_to(root)}:{text.count(chr(10), 0, m.start()) + 1}: {what}")
try:
    from PIL import Image, ImageChops
    for f in sorted((root / "assets/painted").glob("*.png")):       # how many of its edges go from nothing to all in a single pixel
        if f.name == "clock-parts.png":      # not a picture: the numbers of the clock's parts
            continue
        im = Image.open(f).convert("RGBA").split()
        for n, c in zip("rgba", [*(ImageChops.multiply(c, im[3]) for c in im[:3]), im[3]]):      # Qt multiplies by the coverage, so what counts is that
            h = [a + b for a, b in zip(*(ImageChops.difference(c, ImageChops.offset(c, x, y)).histogram() for x, y in ((1, 0), (0, 1))))]
            if sum(h[9:]) > 800 and sum(h[161:]) > 0.28 * sum(h[9:]):
                bad.append(f"{f.relative_to(root)}: channel {n} has a yes/no mask, {100 * sum(h[161:]) // sum(h[9:])} % hard edges")
except ImportError:
    pass
print("\n".join(bad) or "uniform: all good")
sys.exit(bool(bad))
