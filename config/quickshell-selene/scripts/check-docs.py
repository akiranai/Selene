#!/usr/bin/env python3
"""check-docs.py - do the pages in docs/ still say what is there?
Everything of ours that a page names has to exist: files, types, commands of `qs ipc`, settings, links. And whoever adds a window,
a shader or a script adds a line to its page; whoever adds a test adds it to selene-check.sh. Without docs/ (the login screen's copy) there is nothing to check."""
import json, os, re, sys

HERE = os.path.dirname(os.path.realpath(__file__))
SHELL = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(SHELL))
DOCS = os.path.join(ROOT, "docs")
if not os.path.isdir(DOCS):
    print("  ok    no docs here"); sys.exit()

read = lambda p: open(p, encoding="utf-8").read()
faults = []
files, code = set(), ""
for top in ("config", "art", "docs"):
    for d, sub, fs in os.walk(os.path.join(ROOT, top)):
        sub[:] = [s for s in sub if s not in (".git", "__pycache__", "node_modules", "themed-assets", "profiles", "extensions")]
        files.update(os.path.relpath(os.path.join(d, f), ROOT) for f in fs)
        files.update(os.path.relpath(os.path.join(d, s), ROOT) + "/" for s in sub)
files.update(f for f in os.listdir(ROOT) if os.path.isfile(os.path.join(ROOT, f)))
tails = {f.rstrip("/").split("/")[-1] for f in files}
qml = [os.path.join(ROOT, f) for f in files if f.endswith(".qml") and "/dev-" not in f and f.startswith("config/quickshell-selene/")]
texts = {p: read(p) for p in qml}
code = "\n".join(texts.values())
targets = set(re.findall(r'IpcHandler\s*\{[^}]*?target:\s*"(\w+)"', code))
types = {os.path.basename(p)[:-4] for p in qml}

pages = [os.path.join(d, f) for d, _, fs in os.walk(DOCS) for f in fs if f.endswith(".md") and "/dev" not in d and "/audit" not in d]
pages = [p for p in pages if os.path.basename(p) != "FEATURE-DECISIONS.md"] + [os.path.join(ROOT, "README.md")]
anchor = lambda h: re.sub(r"[^\w\- ]", "", h.strip().lower()).replace(" ", "-")
OWN = re.compile(r"^[\w./-]+\.(qml|js|frag|vert|glsl|sh|py|lua|conf|list|md)$")
ELSEWHERE = {"selene.lua", "hypr.lua", "screens.lua", "classicui.conf", "selene-colors.conf", "Selene.conf", "Extension.qml", "Hello.qml", "x.frag"}   # written while it runs, or an example

for p in pages:
    name, text = os.path.relpath(p, ROOT), read(p)
    plain = re.sub(r"```.*?```", "", text, flags=re.S)
    for link in re.findall(r"\]\(([^)\s]+)\)", plain) + re.findall(r'(?:src|href)="([^"]+)"', plain):
        if re.match(r"\w+:", link): continue
        way, _, spot = link.partition("#")
        goal = os.path.normpath(os.path.join(os.path.dirname(p), way)) if way else p
        if not os.path.exists(goal): faults.append(f"{name}: the link {link} leads nowhere")
        elif spot and spot not in {anchor(h) for h in re.findall(r"^#+ (.+)$", read(goal), re.M)}: faults.append(f"{name}: no heading for {link}")
    for word in re.findall(r"`([^`\n]+)`", plain):
        word = word.split()[0] if word.split() else ""
        if OWN.match(word) and "~" not in word and "*" not in word:
            last = word.split("/")[-1]
            if last not in tails and last not in ELSEWHERE: faults.append(f"{name}: there is no {word}")
        elif re.match(r"^[A-Z][a-z]+[A-Z]\w+$", word) and word not in types and not re.search(rf"\b{word}\b", code): faults.append(f"{name}: nothing is called {word}")
    for t in re.findall(r"ipc(?: -c selene)? call (\w+)", text):
        if t not in targets and t != "hello": faults.append(f"{name}: qs ipc has no target {t}")

def told(page, things, what):
    text = re.sub(r"```.*?```", "", read(os.path.join(DOCS, "MODULES", page)), flags=re.S)
    words = set(re.findall(r"[\w-]+", " ".join(re.findall(r"`([^`]+)`", text))))
    faults.extend(f"MODULES/{page}: no line for the {what} {t}" for t in sorted(things) if t not in words and t.replace(".qml", "") not in words)
folder = lambda sub, ends: {os.path.splitext(os.path.basename(f))[0] for f in files if os.path.dirname(f) == "config/quickshell-selene/" + sub and f.endswith(ends) and not os.path.basename(f).startswith("dev-")}
told("overlays.md", folder("overlays", ".qml") - {os.path.basename(p)[:-4] for p, t in texts.items() if t.lstrip().startswith("pragma Singleton")}, "window or part")
told("shaders.md", folder("shaders", (".frag", ".vert", ".glsl")), "shader")
told("scripts.md", {s for s in folder("scripts", (".sh", ".py")) if not s.startswith("check-")}, "script")
told("bar.md", folder("bar", ".qml"), "part")
told("singletons.md", {os.path.basename(p)[:-4] for p, t in texts.items() if t.lstrip().startswith("pragma Singleton")}, "singleton")

runs = read(os.path.join(HERE, "selene-check.sh"))
faults.extend(f"selene-check.sh does not start {f}" for f in sorted(os.listdir(HERE)) if f.startswith("check-") and f not in runs)
for f in faults: print("  FAIL  " + f)
print("some pages are out of date" if faults else f"  ok    {len(pages)} pages, everything they name is there")
sys.exit(bool(faults))
