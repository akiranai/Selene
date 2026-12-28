#!/usr/bin/env bash
# check-lists.sh - no list that is shown holds a theme colour. A colour change crosses over in some 25 steps, and each step
# would throw all rows of such a list away and build them again (that made the shell crawl at 22 frames a second).
# The list keeps the colour's name, "gold"; what shows it asks Theme.hue(name).
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
python3 - <<'P'
import re, glob, sys
COLOUR = r'(?:Theme\.(?:accent|void_|midnight|indigo|nebula|astral|magenta|crystal|crystalGlow|cyan|starlight|gold|deepgold|moonstone|rose|teal|aurora|mist|ink|tint)\b|Painted\.(?:colours|warm|tones|sky|fire)\b|Config\.accent\b)'
# not shown as rows: figures for a shader, one look-up table
FINE = {('overlays/ArcanumSwitcher.qml', 'tones'), ('overlays/ArcanumSwitcher.qml', 'skyc'), ('overlays/ArcanumSwitcher.qml', 'fire'), ('overlays/NotificationLayer.qml', 'catMeta'), ('overlays/VisionNight.qml', 'p')}
def lists(s):
    for m in re.finditer(r'(?:\bmodel\s*:|property\s+var\s+(\w+)\s*:)\s*', s):
        i = j = m.end(); depth = 0
        while j < len(s):
            c = s[j]
            if c in '[{(': depth += 1
            elif c in ']})':
                depth -= 1
                if depth < 0: break
            elif c in '\n;' and depth == 0: break
            j += 1
        yield m.group(1) or 'model', s[i:j], s.count('\n', 0, m.start()) + 1
bad = 0
for f in sorted(glob.glob('*.qml') + glob.glob('*/*.qml') + glob.glob('*/*/*.qml')):
    if f.startswith('dev-'): continue
    for name, body, line in lists(open(f).read()):
        if (f, name) not in FINE and re.search(COLOUR, body):
            bad += 1; print(f'  FAIL  {f}:{line} {name}: holds {re.search(COLOUR, body).group(0)}; keep the name of the colour and ask Theme.hue()')
# "gold", "teal", "cyan"... are colours of their own in QML: a name that is shown without Theme.hue() gives the wrong gold, and no error
NAME = r'"(?:accent|void_|midnight|indigo|nebula|astral|magenta|crystal|crystalGlow|cyan|starlight|gold|deepgold|moonstone|rose|teal|aurora)"'
for f in sorted(glob.glob('*.qml') + glob.glob('*/*.qml') + glob.glob('*/*/*.qml')):
    if f.startswith('dev-'): continue
    s = open(f).read(); keys = set(re.findall(r'\b(accent|color|a|b)\s*:\s*' + NAME, s))
    if f.startswith('overlays/Car') or f.startswith('overlays/Cosmic'): keys |= {'a', 'b'}      # rows of CarouselManager
    if not keys: continue
    for m in re.finditer(r'(?:[\w.]+\.)?(?:modelData|meta|modeDef|look|grp|held|surf|to|fromS|toS|surfaces\[[^\]]*\])\.(?:' + '|'.join(sorted(keys)) + r')\b(?!\s*[!=]==)', s):
        if not s[:m.start()].endswith('Theme.hue(') and not s[:m.start()].endswith('Theme.hue(CarouselManager.'):
            bad += 1; print(f'  FAIL  {f}:{s.count(chr(10), 0, m.start()) + 1}: {m.group(0)} is the name of a colour, show Theme.hue({m.group(0)})')
print('  FAIL  see above' if bad else 'all good'); sys.exit(1 if bad else 0)
P
