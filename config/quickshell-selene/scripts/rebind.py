#!/usr/bin/env python3
# Mutate keybindings in ~/.config/hypr/hyprland.lua for the Selene Control Raccourcis editor,
# then `hyprctl reload`. The combo is hl.bind()'s first argument; combos never contain commas,
# so we replace everything between `hl.bind(` and the first comma. SUPER is written in the
# file's idiom as `mainMod .. " + REST"`; other combos as a plain "LITERAL" string.
#
# Modes:
#   rebind.py --line N --combo "SUPER + SHIFT + X"     reassign one binding's key combo
#   rebind.py --line N --delete                        comment out one binding
#   rebind.py --add --combo "SUPER + X" --exec "CMD" [--label "Text"]   add a new exec binding
#   rebind.py --reset                                  undo every change made here, and nothing else
#
# Prints a JSON line: {"ok": true} or {"ok": false, "error": "..."}.
# Every change is noted in ~/.local/state/selene/binds.json (the line as it was, the line as it is),
# so --reset puts back those lines only: the rest of the file is the user's.
import re, os, sys, json, argparse, subprocess, tempfile, time, shutil

LUA  = os.path.expanduser("~/.config/hypr/hyprland.lua")
BAK  = LUA + ".rebind-bak"
NOTES = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "selene/binds.json")
SUBMAP_MARKER = "SHORTCUT-CAPTURE SUBMAP"
ADDED = "-- Selene custom bind\n"

def fail(msg):
    print(json.dumps({"ok": False, "error": msg})); sys.exit(1)

def ok():
    print(json.dumps({"ok": True})); sys.exit(0)

def combo_to_lua(combo):
    parts = [p.strip() for p in combo.split("+") if p.strip()]
    if not parts: fail("combinaison vide")
    if parts[0].upper() == "SUPER":
        rest = parts[1:]
        return 'mainMod .. " + ' + " + ".join(rest) + '"' if rest else 'mainMod'
    return '"' + " + ".join(parts) + '"'

def read_lines():
    if not os.path.exists(LUA): fail("hyprland.lua introuvable")
    return open(LUA, encoding="utf-8").read().splitlines(keepends=True)

def notes():
    try:
        n = json.load(open(NOTES, encoding="utf-8"))
        return [e for e in n if isinstance(e, dict) and "now" in e and "was" in e]
    except Exception: return []

def save_notes(n):
    os.makedirs(os.path.dirname(NOTES), exist_ok=True)
    tmp = NOTES + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f: json.dump(n, f, indent=1, ensure_ascii=False)
    os.replace(tmp, NOTES)

def note(was, now):   # was None = a line we added
    n = notes()
    for e in n:
        if e["now"] == was:
            e["now"] = now
            break
    else: n.append({"was": was, "now": now})
    save_notes([e for e in n if e["was"] != e["now"]])

def write_lines(lines):
    # one-slot backup + atomic replace
    with open(BAK, "w", encoding="utf-8") as f: f.writelines(read_lines())
    real = os.path.realpath(LUA)      # a link stays a link, and the file keeps who may read it
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(real), prefix=".rebind-", text=True)
    with os.fdopen(fd, "w", encoding="utf-8") as f: f.writelines(lines)
    shutil.copymode(real, tmp)
    os.replace(tmp, real)

def hypr(*a):
    try: return subprocess.run(["hyprctl", *a], timeout=8, capture_output=True, text=True).stdout
    except Exception: return ""

def errors():
    return {l.strip() for l in hypr("configerrors").splitlines() if l.strip() and l.strip() != "no errors"}

def reload(undo=None):
    """Reloads Hyprland; when that brings a new error, puts `undo` (lines, notes) back and says so."""
    hypr("reload"); time.sleep(0.3)
    new = errors() - (undo[2] if undo else set())
    if new and undo:
        write_lines(undo[0]); save_notes(undo[1]); hypr("reload")
        fail("Hyprland refused the change, nothing was kept: " + sorted(new)[0][:200])

def statement(lines, i):
    """Index after the last line of the call that starts on line i (its brackets closed)."""
    depth = 0
    for j in range(i, min(i + 40, len(lines))):
        code = re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', "", lines[j]).split("--")[0]
        depth += sum(code.count(c) for c in "({") - sum(code.count(c) for c in ")}")
        if depth <= 0: return j + 1
    fail("impossible d'analyser la ligne hl.bind")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--line", type=int)
    ap.add_argument("--combo", default="")
    ap.add_argument("--exec", dest="execcmd", default="")
    ap.add_argument("--label", default="")
    ap.add_argument("--delete", action="store_true")
    ap.add_argument("--add", action="store_true")
    ap.add_argument("--reset", action="store_true")
    a = ap.parse_args()

    lines = read_lines(); undo = (list(lines), notes(), errors())   # before writing: Hyprland reloads by itself

    # ---- reset: put back the lines this editor changed ----
    if a.reset:
        gone = 0
        for e in reversed(notes()):
            if e["now"] not in lines: gone += 1; continue      # edited by hand since: leave it
            i = lines.index(e["now"])
            if e["was"] is not None: lines[i] = e["was"]
            else:
                del lines[i]
                if i and lines[i-1] == ADDED: del lines[i-1]; i -= 1
                if i < len(lines) and lines[i] == "\n": del lines[i]
                elif i == len(lines) and i and lines[i-1] == "\n": del lines[i-1]   # it was added at the very end
        write_lines(lines); save_notes([]); reload()
        print(json.dumps({"ok": True, "left": gone})); return

    # ---- add: append a new exec binding before the submap section ----
    if a.add:
        if not a.combo.strip(): fail("combinaison vide")
        if not a.execcmd.strip(): fail("commande vide")
        lua_combo = combo_to_lua(a.combo)
        cmd = a.execcmd.replace("\\", "\\\\").replace('"', '\\"')
        label = a.label.replace("\n", " ").strip()
        newline = 'hl.bind(%s, hl.dsp.exec_cmd("%s"))' % (lua_combo, cmd)
        if label: newline += "  -- selene-label: " + label
        newline += "\n"
        # insertion point: just before the submap section header block (keep submap last)
        ins = None
        for i, ln in enumerate(lines):
            if SUBMAP_MARKER in ln:
                ins = i
                while ins > 0 and lines[ins-1].lstrip().startswith("---"): ins -= 1  # back over header dashes
                break
        if ins is None:
            lines += ["\n", ADDED, newline]
        else:
            lines[ins:ins] = [ADDED, newline, "\n"]
        write_lines(lines); note(None, newline); reload(undo); ok()

    # ---- per-line ops need a valid hl.bind line ----
    if a.line is None: fail("ligne manquante")
    idx = a.line - 1
    if idx < 0 or idx >= len(lines): fail("line number out of range")
    line = lines[idx]
    if "hl.bind(" not in line: fail("la ligne %d ne contient pas hl.bind(" % a.line)
    if "code:" in line or "mouse" in line.lower(): fail("ce raccourci n'est pas modifiable")

    if a.delete:
        # a binding may run over several lines: all of it goes, or the file no longer loads
        end = idx + 1 if line.lstrip().startswith("--") else statement(lines, idx)
        for j in range(idx, end):
            if not lines[j].lstrip().startswith("--"): lines[j] = "-- " + lines[j]
        write_lines(lines)
        for j in range(idx, end): note(undo[0][j], lines[j])
        reload(undo); ok()
    else:
        if not a.combo.strip(): fail("combinaison vide")
        lua_combo = combo_to_lua(a.combo)
        new_line, n = re.subn(r'(hl\.bind\(\s*).*?(\s*,)',
                              lambda m: m.group(1) + lua_combo + m.group(2), line, count=1)
        if n == 0: fail("impossible d'analyser la ligne hl.bind")
        lines[idx] = new_line

    write_lines(lines); note(line, lines[idx]); reload(undo); ok()

if __name__ == "__main__":
    main()
