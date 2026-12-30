#!/usr/bin/env python3
"""settings-index.py [--check] - lists what one can find in the Settings window in settings-index.js, for
the search there and in the launcher: every row of overlays/settings/*Page.qml with its title, its hint and
the words of its choices, the titles themselves, and what else a person would type for them ("find.<key>" in
the word files). Run it after adding or moving a setting."""
import json, pathlib, re, sys

here = pathlib.Path(__file__).resolve().parent.parent
ui = here / "overlays"
strings = json.loads((here / "strings/fr.json").read_text())
chapters = json.loads(re.search(r"readonly property var ids: (\[[^\]]+\])", (ui / "SeleneControl.qml").read_text())[1])
BUTTONS = {"control.paletteVision", "control.lockTest", "control.idleTest", "control.welcomeOpen", "control.profilesImport"}      # those one looks for
T = r'Config\.t\("([^"]+)"\)'
START = re.compile(r'\bHead \{[^}\n]*?\btext: ' + T + r'|(\w+) \{[^\n]*?\blabel: ' + T + r'|(?<=\[)"[\w-]+", ' + T)
out, seen, laptop = [], set(), []


def choices(text, page):
    """the keys of what a row lets one choose, also those built from a list: ["a", "b"].map(… "x." + k)"""
    for name in re.findall(r"(?<=concat\(page\.)\w+(?=\))|(?<=page\.)ways\b", text): text += re.search(rf"property var {name}: .*", page)[0]
    keys = re.findall(r'\{ ?key: [^,{}]*, label: ' + T, text) + re.findall(r'(?<=\[)"[\w.]+", ' + T, text)
    for names, start in re.findall(r'(\[[^\[\]]*\]|\w+\.names)(?:\)?\.concat\()?\.map\(function\(k\) \{ return \{ key: [^{}]*?label: Config\.t\("([^"]+)" \+ k\)', text):
        if names[0] != "[": names = re.search(r"property var names: (\[[^\]]+\])", (here / (names.split(".")[0] + ".qml")).read_text())[1]
        keys += [start + str(k) for k in json.loads(names)]
    return keys


for cat, name in enumerate(chapters):
    page = (ui / f"settings/{name}Page.qml").read_text()
    page = page.replace("ScreensPanel {", "".join(f'Row {{ label: {t}\n' for t in re.findall(r"Head \{.*?(Config\.t\([^)]*\))", (ui / "ScreensPanel.qml").read_text())) + "ScreensPanel {")
    found = [m for m in START.finditer(page) if name != "Shortcuts"
             and not re.search(r"\{ ?key: [^,{}]*, $", page[:m.start(3)].rsplit("label:", 1)[0][-60:] if m[3] else "")
             and not re.search(r"options: [^;}]*$", page[page.rfind("\n", 0, m.start()) + 1:m.start()])
             and (m[2] != "SelButton" or m[3] in BUTTONS)]
    title, fold, deep = "", "", 99          # the last title; an open Fold and how far it is indented
    for m, after in zip(found, found[1:] + [None]):
        far = len(re.match(" *", page[page.rfind("\n", 0, m.start()) + 1:])[0])
        if far <= deep: fold, deep = "", 99
        key = m[1] or m[3] or m[4]; text = page[m.end():after.start() if after else len(page)]
        if m[1]:
            title = key; info = re.match(r"[^\n]*\n\s*Info \{[^\n]*?" + T, text); hint, more = info[1] if info else "", []
        else:
            text = re.split(r"\n    (?:Head|Info|component|readonly|function|Flow|Row) ", text)[0] if m[2] else text[:text.find("]")]
            said = re.findall(r'"(\w+\.\w[\w.-]+)"', re.search(r"\bhint: ([^;}\n]*)|$", text)[1] or "") if m[2] else re.findall(T, text)
            hint, more = said[0] if said else "", [fold or title] + list(dict.fromkeys(said[1:] + choices(text, page)))
        if m[2] == "Fold": fold, deep = key, far
        if "find." + key in strings: more = (more or [""]) + ["find." + key]
        if key in seen: continue
        for k in [key, hint] + more:
            if k and k not in strings: sys.exit(f"settings index: {name}Page.qml: no words for {k}")
        seen.add(key); out.append([key, hint, cat, more])
        if re.search(r"(shown|visible): Laptop\.present", page[m.start():page.find("\n", m.start())]): laptop.append(key)
text = ("// Written by scripts/settings-index.py: do not edit.\n.pragma library\n"
        "var chapters = " + json.dumps(chapters) + "\n// [label, hint, chapter, [the title it stands under, other words: its choices, what one would type …]]\nvar rows = [\n"
        + ",\n".join("    " + json.dumps(r) for r in out) + "\n]\n// only a laptop has these\nvar laptop = " + json.dumps(laptop) + "\n")
dst = here / "settings-index.js"
if "--check" in sys.argv:
    ok = dst.exists() and dst.read_text() == text
    print("settings index: up to date" if ok else "settings index: out of date, run scripts/settings-index.py"); sys.exit(not ok)
dst.write_text(text); print(len(out), "settings in", len(chapters), "chapters")
