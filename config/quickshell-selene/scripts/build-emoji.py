#!/usr/bin/env python3
"""build-emoji.py - writes emoji.js, every emoji with its French and English names and keywords.

Read from the list GTK 4 brings along (made from Unicode's own names, so it is as new as the installed
GTK). Only needed again when Unicode adds emoji; the result is part of Selene, GTK is not."""
import json, pathlib, re, subprocess, unicodedata
from gi.repository import GLib

here = pathlib.Path(__file__).resolve().parent.parent
TONE = 0x1F3FB                                   # stands where a skin tone goes
TEXT_FIRST = {0x1F3CB, 0x1F3CC, 0x1F574, 0x1F575}  # like everything below 1F000: black and white without FE0F


def load(path, lang):
    raw = subprocess.run(["gresource", "extract", path, f"/org/gtk/libgtk/emoji/{lang}.data"], capture_output=True, check=True).stdout
    return GLib.Variant.new_from_bytes(GLib.VariantType("a(aussasasu)"), GLib.Bytes(raw), False).unpack()


def fold(s):
    s = unicodedata.normalize("NFD", s.lower())
    s = "".join(c for c in s if not unicodedata.combining(c)).replace("œ", "oe").replace("æ", "ae")
    return re.sub(r"[^a-z0-9]+", " ", s).strip()


en = {tuple(e[0]): e for e in load("/usr/lib/libgtk-4.so.1", "en")}
out = []
for codes, name, french, kw, kwfr, group in load("/usr/share/gtk-4.0/emoji/fr.gresource", "fr"):
    if group == 2: continue                      # skin tones and hair on their own
    plain, toned = [], TONE in codes
    for i, c in enumerate(codes):
        if c == 0: c = 0xFE0F
        if c != TONE: plain.append(c)
        elif codes[i - 1] < 0x1F000 or codes[i - 1] in TEXT_FIRST: plain.append(0xFE0F)
    french = re.sub(r"\s*:\s*", " : ", french.replace("\u202f", " ")).strip()
    words = dict.fromkeys(fold(" ".join([name, french, *kw, *kwfr])).split())
    e = {"g": "".join(map(chr, plain)), "n": name, "f": french, "k": " " + " ".join(words), "c": group}
    if toned: e["t"] = "".join(chr(0xFE0F if c == 0 else c) for c in codes)
    out.append(e)
(here / "emoji.js").write_text("// Written by scripts/build-emoji.py: do not edit. g: emoji, n/f: English/French name, k: words to search,\n"
    "// c: group, t: the same with a light skin tone where one can go. Names: Unicode CLDR (Unicode License v3).\n.pragma library\nvar list = [\n"
    + ",\n".join(json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in out) + "\n]\n")
print(len(out), "emoji,", sum("t" in e for e in out), "with skin tones")
