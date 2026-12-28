#!/usr/bin/env python3
# Parse ~/.config/hypr/hyprland.lua hl.bind(...) calls into structured JSON for the Selene
# shortcuts Visualizer / Control editor. hyprctl binds returns opaque "__lua" for Lua configs,
# so the Lua file itself is the source of truth. Emits: [{mods:[], key, descKey, desc, category}].
# descKey is a stable lexicon slug (resolved by the shell as Lexicon.t("shortcuts.<descKey>"))
# so the cheat-sheet labels are translatable; desc is the French fallback used when descKey is
# null (user --selene-label: text, unknown programs, or a raw keycap fallback).
import re, os, json, sys

LUA = os.path.expanduser("~/.config/hypr/hyprland.lua")
txt = open(LUA, encoding="utf-8").read() if os.path.exists(LUA) else ""

# resolve simple `local name = "value"` vars (terminal, fileManager, menu, ...)
vars = dict(re.findall(r'local\s+(\w+)\s*=\s*"([^"]+)"', txt))
def prog_name(cmd):
    # → (descKey, French). Any other program is "Open <name>".
    c = (cmd or "").split()[0].split("/")[-1] if cmd else ""
    if cmd and "yazi" in cmd.split():   # kitty --class yazi -e yazi: in the terminal, not the window of files
        c = "yazi" if c != "kitty" else "yazi-kitty"
    table = {"kitty":      ("desc-prog-terminal",    "Terminal (kitty)"),
             "yazi":        ("desc-prog-filemanager", "File manager"),
             "yazi-kitty":  ("desc-prog-filesterm",   "Files in the terminal"),
             "thunar":      ("desc-prog-filemanager", "File manager"),
             "zen-browser": ("desc-prog-zen",         "Browser (Zen)"),
             "zen":         ("desc-prog-zen",         "Browser (Zen)")}
    return table.get(c, ("desc-prog-open" if c else None, c or "Programme"))

CAT = {"win":"WINDOWS", "ws":"WORKSPACES", "selene":"SELENE SURFACES",
       "media":"MEDIA", "sys":"SYSTEM", "prog":"PROGRAMS", "perso":"PERSONAL"}

# surface → (descKey, French)
SURF = {"launcher": ("desc-surf-launcher",  "App launcher"),
        "switcher": ("desc-surf-switcher",  "Cycle between windows"),
        "console":  ("desc-surf-console",   "Lunar Console"),
        "calendar": ("desc-surf-calendar",  "Calendar"),
        "overview": ("desc-surf-overview",  "Workspace overview"),
        "settings": ("desc-surf-settings",  "Selene Control"),
        "shortcuts":("desc-surf-shortcuts", "Shortcut map"),
        "astrolabe":("desc-surf-astrolabe", "Astrolabe (system monitor)"),
        "skychart": ("desc-surf-skychart",  "Sky chart"),
        "meteore":  ("desc-surf-meteore",   "Météore (weather)"),
        "vision":   ("desc-surf-vision",    "Vision (palettes)"),
        "sigils":   ("desc-surf-sigils",    "Sigils (glyphs & emojis)"),
        "notebook": ("desc-surf-notebook",  "Notebook (to-dos, notes)"),
        "clipboard":("desc-surf-clipboard", "Clipboard"),
        "prisme":   ("desc-surf-prisme",    "Prisme (colour picker)")}

def describe(action):
    # → (descKey, desc, cat). descKey resolves to Lexicon.t("shortcuts.<descKey>") in the shell;
    # desc is the French fallback. When neither matches, returns (None, None, "perso").
    a = action.strip()
    # qs ipc … call <surface> toggle  → Selene surface
    m = re.search(r'qs ipc[^"]*call\s+(\w+)', a)
    if m and m.group(1) in SURF:
        k, fr = SURF[m.group(1)]; return k, fr, "selene"
    if "loginctl lock-session" in a: return "desc-lock-session", "Lock the session", "sys"
    if "hyprshutdown" in a or "hl.dsp.exit" in a or "dispatch exit" in a: return "desc-quit-session", "Quit the session", "sys"
    if "swappy" in a: return "desc-screenshot-annotate", "Screenshot + annotation", "sys"
    if "grimblast" in a or "hyprshot" in a:
        if "screen" in a or "-m output" in a: return "desc-screenshot-full", "Screenshot (full)", "sys"
        return "desc-screenshot-area", "Screenshot (area)", "sys"
    if "replay save" in a: return "desc-replay-save", "Save the last seconds of a game", "sys"
    if "record.sh" in a: return "desc-record-toggle", "Screen recording", "sys"
    if "selene-reload" in a: return "desc-shell-reload", "Restart the shell", "sys"
    if "playerctl next" in a: return "desc-media-next", "Next track", "media"
    if "playerctl previous" in a: return "desc-media-prev", "Previous track", "media"
    if "play-pause" in a: return "desc-media-playpause", "Play / pause", "media"
    if "playerctl stop" in a: return "desc-media-stop", "Stop playback", "media"
    if "set-volume" in a and "5%+" in a: return "desc-vol-up", "Volume +5 %", "media"
    if "set-volume" in a and "5%-" in a: return "desc-vol-down", "Volume −5 %", "media"
    if "set-mute @DEFAULT_AUDIO_SINK" in a: return "desc-mute-sink", "Mute audio", "media"
    if "set-mute @DEFAULT_AUDIO_SOURCE" in a: return "desc-mute-source", "Mute microphone", "media"
    if "brightnessctl" in a and "5%+" in a: return "desc-bright-up", "Brightness +", "media"
    if "brightnessctl" in a and "5%-" in a: return "desc-bright-down", "Brightness −", "media"
    if "cyclenext prev" in a or ("cyclenext" in a and "prev" in a): return "desc-win-prev", "Previous window", "win"
    if "cyclenext" in a: return "desc-win-next", "Next window", "win"
    if "cycle_next" in a:
        return ("desc-win-prev", "Previous window", "win") if "next = false" in a else ("desc-win-next", "Next window", "win")
    if "call audio next" in a: return "desc-audio-next", "Next sound output", "media"
    if "keyboard-layout" in a or "switchxkblayout" in a: return "desc-kb-layout", "Next keyboard layout", "sys"
    if "focus-under-cursor" in a: return "desc-focus-cursor", "Focus under cursor", "win"
    if "wl-paste" in a or "cliphist" in a: return "desc-clipboard", "Clipboard", "sys"
    # hl.dsp.* dispatchers
    if "window.close" in a: return "desc-win-close", "Close window", "win"
    if "window.float" in a: return "desc-win-float", "Basculer flottant", "win"
    if "fullscreen" in a: return "desc-fullscreen", "Fullscreen", "win"
    if "window.pseudo" in a: return "desc-win-pseudo", "Pseudo-tuilage", "win"
    if "layout(" in a: return "desc-layout-orient", "Basculer l'orientation", "win"
    if "window.pin" in a: return "desc-win-pin", "Pin window", "win"
    if "focus({ direction = \"left\"" in a or "direction = \"left\"" in a: return "desc-focus-left", "Focus gauche", "win"
    if "direction = \"right\"" in a: return "desc-focus-right", "Focus droite", "win"
    if "direction = \"up\"" in a: return "desc-focus-up", "Focus haut", "win"
    if "direction = \"down\"" in a: return "desc-focus-down", "Focus bas", "win"
    if "toggle_special(\"minimized\")" in a: return "desc-ws-minimized", "Minimized workspace", "ws"
    if "special:minimized" in a: return "desc-win-minimize", "Minimize window", "win"
    if "toggle_special(\"magic\")" in a: return "desc-ws-magic", "Magic workspace", "ws"
    if "special:magic" in a: return "desc-to-magic", "To the magic workspace", "ws"
    if "workspace = \"e+1\"" in a: return "desc-ws-next", "Next workspace", "ws"
    if "workspace = \"e-1\"" in a: return "desc-ws-prev", "Previous workspace", "ws"
    if "window.drag" in a: return "desc-win-drag", "Move (mouse)", "win"
    if "window.resize" in a: return "desc-win-resize", "Resize (mouse)", "win"
    if "swap_monitors" in a: return "desc-ws-swap-monitors", "Swap monitors", "ws"
    if re.search(r'focus\(\{\s*monitor', a): return "desc-focus-monitor", "Next monitor", "win"
    # exec_cmd("<prog>") where prog is a resolved var
    m = re.search(r'exec_cmd\(\s*([A-Za-z_]\w*)\s*\)', a)
    if m and m.group(1) in vars:
        k, fr = prog_name(vars[m.group(1)]); return k, fr, "prog"
    m = re.search(r'exec_cmd\(\s*"([^"]+)"', a)
    if m:
        cmd = m.group(1)
        if cmd.split()[0] in ("kitty","yazi","thunar","zen-browser","zen","firefox"):
            k, fr = prog_name(cmd); return k, fr, "prog"
    return None, None, "perso"

def mods_key(combo):
    # combo like 'SUPER + SHIFT + Q', 'ALT + Tab', 'XF86AudioPlay', 'Print'
    parts = [p.strip() for p in combo.split("+")]
    mods, key = [], parts[-1] if parts else ""
    for p in parts[:-1]:
        u = p.upper()
        if u in ("SUPER","SHIFT","CTRL","CONTROL","ALT"):
            mods.append("CTRL" if u=="CONTROL" else u)
    return mods, key

out = []
# normalize: replace `mainMod .. " + "` with SUPER prefix textually per-line
for lineno, line in enumerate(txt.splitlines(), start=1):
    s = line.strip()
    if not s.startswith("hl.bind(") and "hl.bind(" not in s: continue
    if s.startswith("--"): continue
    # workspace loop: handled separately below
    if "code:\" .. keycode" in s: continue
    m = re.search(r'hl\.bind\(\s*(.+?),\s*hl\.dsp\.(.+)$', s)
    if not m:
        m2 = re.search(r'hl\.bind\(\s*(.+?),\s*(.+)$', s)
        if not m2: continue
        combo_raw, action = m2.group(1), m2.group(2)
    else:
        combo_raw, action = m.group(1), "hl.dsp." + m.group(2)
    if "submap" in action:   # submap-internal binds (the capture-grab escape) aren't user shortcuts
        continue
    # resolve combo
    combo = combo_raw
    combo = combo.replace('mainMod .. " + "', '"SUPER + "')
    cm = re.search(r'mainMod\s*\.\.\s*"\s*\+\s*([^"]+)"', combo_raw)
    if cm:
        combo = "SUPER + " + cm.group(1).strip()
    else:
        lm = re.search(r'"([^"]+)"', combo_raw)
        combo = lm.group(1) if lm else combo_raw
    if "mouse" in combo.lower(): continue   # skip mouse binds in the cheat sheet
    if combo.startswith("switch:") or combo == "Caps_Lock": continue   # the lid, the caps mark: not shortcuts
    mods, key = mods_key(combo)
    desc_key, desc, cat = describe(action)
    if desc is None:
        desc = (key or "?")  # fallback keycap - no translatable key
    # inline `-- selene-label: Text` overrides the description (custom binds / user labels)
    lbl = re.search(r'--\s*selene-label:\s*(.+?)\s*$', line)
    if lbl:
        desc = lbl.group(1); desc_key = None   # user-authored label, not translatable
    out.append({"mods": mods, "key": key, "descKey": desc_key, "desc": desc,
                "category": CAT.get(cat, CAT["perso"]), "line": lineno, "editable": True})

# workspace loop (SUPER + 1..0 switch, SUPER+SHIFT + 1..0 move) - collapse the range into
# two representative rows with a "1‒0" keycap (matches the mockup; avoids 20 rows).
if "code:\" .. keycode" in txt:
    out.append({"mods":["SUPER"], "key":"1‒0", "descKey":"desc-ws-goto-n", "desc":"Go to workspace N",
                "category":CAT["ws"], "line":-1, "editable":False})
    out.append({"mods":["SUPER","SHIFT"], "key":"1‒0", "descKey":"desc-ws-move-n", "desc":"Move window to workspace N",
                "category":CAT["ws"], "line":-1, "editable":False})

# dedupe identical (mods, key) bindings (the Lua defines some media keys twice)
seen, deduped = set(), []
for b in out:
    k = (tuple(b["mods"]), b["key"])
    if k in seen: continue
    seen.add(k); deduped.append(b)

print(json.dumps(deduped, ensure_ascii=False))
