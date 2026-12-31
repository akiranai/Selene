#!/usr/bin/env python3
"""check-names.py - three faults that make no noise.
1. A name that is asked of one of Selene's own parts and does not exist there: QML answers "undefined" and goes on
   (all settings of a moving wallpaper did nothing for months, because Config never had the name they were written to).
2. Something bound to `running` of a timer that is started again while it runs: it blinks. Pause.qml does not.
3. An id with the name of a property: the id wins in the whole file (the pictures in the colours of a new palette were
   made and never used: a timer had got the name of the switch that was asked at the end).
Qt's own checker (qmllint, part of qt6-declarative) reads the files; without it only the second fault is looked for."""
import glob, json, os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
files = sorted(f for f in glob.glob('*.qml') + glob.glob('*/*.qml') + glob.glob('*/*/*.qml') if not os.path.basename(f).startswith('dev-'))
ours = {os.path.basename(f)[:-4] for f in files}
bad = []

lint = shutil.which('qmllint', path='/usr/lib/qt6/bin:' + os.environ.get('PATH', ''))
def ask(f):
    try:
        out = subprocess.run(['nice', '-n', '15', lint, '-I', '/usr/lib/qt6/qml', '--json', '-', f], capture_output=True, text=True, timeout=60).stdout
        return [w for part in json.loads(out)['files'] for w in part['warnings']]
    except (ValueError, KeyError, subprocess.TimeoutExpired) as e:
        return [{'id': 'missing-property', 'message': f'the checker could not read it ({type(e).__name__})', 'line': 0, 'own': True}]
if lint:
    with ThreadPoolExecutor(min(8, os.cpu_count() or 2)) as pool:
        for f, found in zip(files, pool.map(ask, files)):
            lines = open(f).read().split('\n')
            for w in found:
                h = re.match(r'Id for object \w+ shadows \w+ "(\w+)"', w['message']) if w['id'] == 'id-shadows-member' else None
                if h:      # `turn: turn` and `turn.x` mean the id
                    name, at = h.group(1), w['column'] - 1; line = lines[w['line'] - 1]
                    if line[at + len(name):][:1] != '.' and not re.search(rf'\b{name}:\s*$', line[:at]):
                        bad.append(f"{f}:{w['line']}: \"{name}\" is an id in this file and a property too: here one gets the id. Rename one")
                m = re.match(r'Member "(\w+)" not found on type "?(\w+)"?$', w['message']) if w['id'] == 'missing-property' else None
                if w.get('own') or w['id'] == 'duplicated-name' or m and m.group(2) in ours:      # a function and a property with one name: the call throws
                    bad.append(f"{f}:{w['line']}: " + (f'{m.group(2)} has no "{m.group(1)}"' if m else w['message']))
else:
    print('  qmllint is not here: names are not checked')

BIND = re.compile(r'^\s*(?:(?:readonly|required|default)\s+)*(?:property\s+[\w.<>]+\s+)?([\w.]+)\s*:\s*(?!function\b)(.+)$')
for f in files:
    text = open(f).read()
    timers = set(re.findall(r'\bTimer\s*\{\s*id:\s*(\w+)', text)) | set(re.findall(r'\bTimer\s*\{[^{}]*?\bid:\s*(\w+)', text))
    again = {t for t in timers if re.search(rf'\b{t}\.restart\(', text)}
    for n, line in enumerate(text.split('\n'), 1):
        line = re.sub(r'(?<!:)//.*', '', line)
        for t in again:
            if re.search(rf'\b{t}\.running\b', line):
                # what stands inside a function or a handler only looks once
                m = BIND.match(line); part = re.split(r'\bon[A-Z]\w*\s*:|\bfunction\b', line[:line.index(t + '.running')])
                if m and not re.match(r'on[A-Z]', m.group(1)) and len(part) == 1:
                    bad.append(f'{f}:{n}: bound to {t}.running, and {t} is started again while it runs: use Pause and its `on`')

for b in bad: print('  FAIL ', b)
print(f'names: {len(files)} files, {len(bad)} faults')
sys.exit(1 if bad else 0)
