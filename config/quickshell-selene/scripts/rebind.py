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
#   rebind.py --reset                                  restore hyprland.lua to the first-use snapshot
#
# Prints a JSON line: {"ok": true} or {"ok": false, "error": "..."}.
# On the first mutation ever, snapshots the whole file to ~/.config/selene/defaults/ so --reset
# can restore a known-good baseline.
import re, os, sys, json, argparse, subprocess, tempfile, shutil

LUA  = os.path.expanduser("~/.config/hypr/hyprland.lua")
BAK  = LUA + ".rebind-bak"
SNAP = os.path.expanduser("~/.config/selene/defaults/hyprland-original.lua")
SUBMAP_MARKER = "SHORTCUT-CAPTURE SUBMAP"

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

def ensure_snapshot(lines):
    if not os.path.exists(SNAP):
        os.makedirs(os.path.dirname(SNAP), exist_ok=True)
        with open(SNAP, "w", encoding="utf-8") as f: f.writelines(lines)

def write_lines(lines):
    # one-slot backup + atomic replace
    with open(BAK, "w", encoding="utf-8") as f: f.writelines(read_lines())
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(LUA), prefix=".rebind-", text=True)
    with os.fdopen(fd, "w", encoding="utf-8") as f: f.writelines(lines)
    os.replace(tmp, LUA)

def reload():
    try:
        subprocess.run(["hyprctl", "reload"], timeout=8,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception: pass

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

    # ---- reset: restore the first-use snapshot ----
    if a.reset:
        if not os.path.exists(SNAP): fail("no reference snapshot")
        try:
            with open(BAK, "w", encoding="utf-8") as f: f.writelines(read_lines())
            shutil.copyfile(SNAP, LUA)
        except Exception as e: fail("restore failed: %s" % e)
        reload(); ok()

    lines = read_lines()
    ensure_snapshot(lines)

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
            lines.append("\n-- Selene custom binds\n"); lines.append(newline)
        else:
            lines[ins:ins] = ["-- Selene custom bind\n", newline, "\n"]
        write_lines(lines); reload(); ok()

    # ---- per-line ops need a valid hl.bind line ----
    if a.line is None: fail("ligne manquante")
    idx = a.line - 1
    if idx < 0 or idx >= len(lines): fail("line number out of range")
    line = lines[idx]
    if "hl.bind(" not in line: fail("la ligne %d ne contient pas hl.bind(" % a.line)
    if "code:" in line or "mouse" in line.lower(): fail("ce raccourci n'est pas modifiable")

    if a.delete:
        lines[idx] = ("-- " + line) if not line.lstrip().startswith("--") else line
    else:
        if not a.combo.strip(): fail("combinaison vide")
        lua_combo = combo_to_lua(a.combo)
        new_line, n = re.subn(r'(hl\.bind\(\s*).*?(\s*,)',
                              lambda m: m.group(1) + lua_combo + m.group(2), line, count=1)
        if n == 0: fail("impossible d'analyser la ligne hl.bind")
        lines[idx] = new_line

    write_lines(lines); reload(); ok()

if __name__ == "__main__":
    main()
