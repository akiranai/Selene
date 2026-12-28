#!/usr/bin/env python3
"""check-plain-text.py [--fix] - text that can come from outside must not be read as markup.

QML's Text guesses its format: a window title, song, network name or notification that looks like
HTML is styled, and an <img> in it is fetched from the internet. So every Text whose content is not
only our own words (a literal, Config.t(...)) has to state its textFormat. --fix adds PlainText.
"""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
fix = "--fix" in sys.argv
OPEN = re.compile(r"(?:^|(?<=[\s{;:]))(component\s+\w+\s*:\s*)?Text\s*\{")
OWN = re.compile(r'Config\.t\((?:"[^"]*"|\'[^\']*\')\)|"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'')


def block(src, start):
    """End of the {...} that opens at start, skipping strings and comments."""
    depth, i = 0, start
    while i < len(src):
        c = src[i]
        if c in "\"'`":
            j = i + 1
            while j < len(src) and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            i = j
        elif src.startswith("//", i):
            i = src.find("\n", i)
            if i < 0:
                return len(src)
        elif src.startswith("/*", i):
            i = src.find("*/", i) + 1
        elif c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if not depth:
                return i
        i += 1
    return len(src)


def outside(expr):
    rest = re.sub(r"//.*", "", OWN.sub("", expr))
    return bool(re.search(r"[A-Za-z_]\w*", rest))


bad = 0
for f in sorted(root.rglob("*.qml")):
    if f.name.startswith("dev-") or "parked" in f.parts:
        continue
    src, out, last = f.read_text(), [], 0
    for m in OPEN.finditer(src):
        line_start = src.rfind("\n", 0, m.start()) + 1
        if "//" in src[line_start:m.start()]:
            continue
        end = block(src, m.end() - 1)
        body = src[m.end():end]
        if re.search(r"\btextFormat\s*:", body):
            continue
        t = re.search(r"(?:^|[\s;{])text\s*:(.*)", body)
        expr = t.group(1) if t else ""
        if t and expr.strip().startswith("{"):
            expr = body[t.start(1):block(body, body.index("{", t.start(1)))]
        elif t:                       # a one-line block: stop at the next property
            expr = re.split(r";\s*\w[\w.]*\s*:", expr)[0]
        if not (m.group(1) or outside(expr)):
            continue
        bad += 1
        if fix:
            out += [src[last:m.end()], " textFormat: Text.PlainText;" if body.split("\n")[0].strip() else " textFormat: Text.PlainText"]
            last = m.end()
        else:
            print(f"  {f.relative_to(root)}:{src.count(chr(10), 0, m.start()) + 1}: say textFormat (Text.PlainText)")
    if out:
        f.write_text("".join(out) + src[last:])
print(f"plain text: {bad} {'fixed' if fix else 'to fix'}" if bad else "plain text: all good")
sys.exit(bool(bad and not fix))
