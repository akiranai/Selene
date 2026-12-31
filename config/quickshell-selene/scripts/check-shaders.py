#!/usr/bin/env python3
"""check-shaders.py - faults of shaders that nobody reports: the picture is only wrong. Fails when
  - a shader was changed and not baked again (its .qsb asks for other values than its source),
  - the two halves of a pair (X.vert, X.frag) list their values differently: each then reads the other's numbers,
  - a ShaderEffect does not give a value its shader asks for: it is 0 then.
  - a comment in the middle of a line hides the code behind it: "x = 1.0;   // so and so   fragColor = ..." never writes fragColor.
Baking: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X   (three have a rule of their own: see docs/MODULES/shaders.md)"""
import json, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

root = Path(__file__).resolve().parent.parent; bad = []
QSB = shutil.which("qsb") or "/usr/lib/qt6/bin/qsb"


def asks(src):
    """what a shader wants from outside: the members of its block in their order, and its pictures"""
    t = re.sub(r'#include "([^"]+)"', lambda m: (src.parent / m.group(1)).read_text(), src.read_text())
    light = re.search(r"#define LIGHT (\d)", t)      # one source baked twice (lock-tree.glsl): what stands between #if LIGHT and #else or #endif is only in the light one
    if light:
        t = re.sub(r"#if LIGHT\n(.*?)(?:#else\n(.*?))?#endif", lambda m: m.group(1) if light.group(1) == "1" else m.group(2) or "", t, flags=re.S)
    t = re.sub(r"//[^\n]*|/\*.*?\*/", "", t, flags=re.S)
    block = re.search(r"uniform\s+\w+\s*\{(.*?)\}", t, re.S)
    members = [(k, re.sub(r"\s", "", n)) for k, names in re.findall(r"(\w+)\s+([^;]+);", block.group(1)) for n in names.split(",")] if block else []
    return members, re.findall(r"uniform\s+sampler2D\s+(\w+)", t)


def baked(src):
    """the same, as it stands in the baked file"""
    out = subprocess.run([QSB, "-d", f"{src}.qsb"], capture_output=True, text=True).stdout
    if "Reflection info:" not in out:
        return None
    d = json.JSONDecoder().raw_decode(out.split("Reflection info:")[1].lstrip())[0]
    return [(m["type"], m["name"]) for b in d.get("uniformBlocks", []) for m in b["members"]], [t["name"] for t in d.get("combinedImageSamplers", [])]


shaders = {p.name: p for k in ("*.frag", "*.vert") for p in sorted((root / "shaders").glob(k))}
want = {n: asks(p) for n, p in shaders.items()}
for n in list(want):
    if n.endswith(".vert") and n[:-5] + ".frag" in want and want[n][0] != want[n[:-5] + ".frag"][0]:
        a, b = want[n][0], want[n[:-5] + ".frag"][0]
        i = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
        bad.append(f"shaders/{n}: its values differ from those of the .frag beside it, from number {i + 1} on ({' '.join(a[i]) if i < len(a) else 'nothing'} / {' '.join(b[i]) if i < len(b) else 'nothing'})")
if Path(QSB).exists():
    with ThreadPoolExecutor(8) as pool:
        for (n, p), has in zip(shaders.items(), pool.map(baked, shaders.values())):
            if has is None:
                bad.append(f"shaders/{n}: was never baked"); continue
            own = [(k, re.sub(r"\[.*", "", m)) for k, m in want[n][0]]
            if own != has[0] or set(has[1]) - set(want[n][1]):
                diff = [m for _, m in own if m not in [x for _, x in has[0]]] or [x for _, x in has[0] if x not in [m for _, m in own]] or ["another order or another kind"]
                bad.append(f"shaders/{n}: changed but not baked again ({', '.join(diff[:4])})")
for f in sorted((root / "shaders").glob("*.*")):
    if f.suffix in (".frag", ".vert", ".glsl"):
        bad += [f"shaders/{f.name}:{i}: there is code behind the comment" for i, l in enumerate(f.read_text().splitlines(), 1) if re.search(r"//.*\w\s*[-+*/]?=[^=].*;\s*$", l)]
for f in sorted([*root.glob("*.qml"), *root.glob("overlays/**/*.qml"), *root.glob("bar/*.qml")]):
    if f.name.startswith("dev-"):
        continue
    text = f.read_text()
    for m in re.finditer(r"\bShaderEffect\s*\{", text):
        e, d = m.end(), 1
        while e < len(text) and d > 0:
            d += (text[e] == "{") - (text[e] == "}"); e += 1
        block = text[m.start():e]
        for n in set(re.findall(r"shaders/([\w-]+\.(?:frag|vert))\.qsb", block)):
            if n not in want:
                bad.append(f"{f.relative_to(root)}:{text.count(chr(10), 0, m.start()) + 1}: shaders/{n} does not exist"); continue
            miss = [x for x in [re.sub(r"\[.*", "", b) for _, b in want[n][0]] + want[n][1] if x not in ("qt_Matrix", "qt_Opacity", "source") and not re.search(rf"\bproperty\s+\w+\s+{x}\b", block)]
            if miss:
                bad.append(f"{f.relative_to(root)}:{text.count(chr(10), 0, m.start()) + 1}: {n} wants {', '.join(miss[:6])}, nobody gives it")
print("\n".join(bad) or f"shaders: {len(shaders)} all good")
sys.exit(bool(bad))
