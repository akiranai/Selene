#!/usr/bin/env python3
"""Launcher entries for Steam's non-Steam shortcuts.

Steam writes a .desktop file for every game it installs, so those already show
up in the Selene launcher. Shortcuts added with "Add a Non-Steam Game" get none.
This script mirrors them: one `selene-steam-<appid>.desktop` per shortcut in
~/.local/share/applications, removed again when the shortcut goes away. It only
ever touches files it created (marked X-Selene-SteamShortcut=true).

    steam-shortcut-entries.py            sync once
    steam-shortcut-entries.py --dry-run  print what a sync would do
    steam-shortcut-entries.py --install  sync + a systemd user path unit that
                                         re-syncs whenever Steam saves shortcuts
    steam-shortcut-entries.py --again    what that unit runs: sync, and watch new folders too
    steam-shortcut-entries.py --uninstall  remove the unit and the entries
"""
import glob
import os
import struct
import subprocess
import sys

HOME = os.path.expanduser("~")
DATA = os.environ.get("XDG_DATA_HOME", os.path.join(HOME, ".local/share"))
CONF = os.environ.get("XDG_CONFIG_HOME", os.path.join(HOME, ".config"))
APPS = os.path.join(DATA, "applications")
UNITS = os.path.join(CONF, "systemd/user")
UNIT = "selene-steam-entries"
MARK = "X-Selene-SteamShortcut=true"
PREFIX = "selene-steam-"


def steam_root():
    for p in (os.path.join(DATA, "Steam"), os.path.join(HOME, ".steam/steam")):
        if os.path.isdir(os.path.join(p, "userdata")):
            return os.path.realpath(p)
    return None


def parse_vdf(data, i=0):
    """Binary VDF map: 0x00 map, 0x01 string, 0x02 uint32, 0x08 end."""
    out = {}
    while i < len(data):
        t = data[i]
        i += 1
        if t == 8:
            break
        end = data.index(b"\0", i)
        key = data[i:end].decode("utf-8", "replace")
        i = end + 1
        if t == 0:
            val, i = parse_vdf(data, i)
        elif t == 1:
            end = data.index(b"\0", i)
            val = data[i:end].decode("utf-8", "replace")
            i = end + 1
        elif t == 2:
            val = struct.unpack_from("<I", data, i)[0]
            i += 4
        else:
            raise ValueError("unknown VDF type %d at %d" % (t, i - 1))
        out[key] = val
    return out, i


def get(d, name, default=None):
    """Steam is inconsistent about key case (AppName / appname)."""
    for k, v in d.items():
        if k.lower() == name:
            return v
    return default


def shortcuts(root):
    """{appid: (name, icon)} across every Steam account on this machine."""
    found = {}
    for path in sorted(glob.glob(os.path.join(root, "userdata/*/config/shortcuts.vdf"))):
        try:
            with open(path, "rb") as f:
                tree, _ = parse_vdf(f.read())
        except (OSError, ValueError, struct.error) as e:
            print("skip %s: %s" % (path, e), file=sys.stderr)
            continue
        grid = os.path.join(os.path.dirname(path), "grid")
        for sc in (get(tree, "shortcuts", {}) or {}).values():
            if not isinstance(sc, dict):
                continue
            appid = (get(sc, "appid", 0) or 0) & 0xFFFFFFFF
            name = (get(sc, "appname", "") or "").strip()
            if not appid or not name or get(sc, "ishidden", 0):
                continue
            found[appid] = (name, pick_icon(get(sc, "icon", "") or "", grid, appid))
    return found


def pick_icon(icon, grid, appid):
    if icon and os.path.isfile(icon):
        return icon
    for suffix in ("_icon", "_logo", "p", ""):
        for ext in ("png", "jpg", "ico"):
            p = os.path.join(grid, "%d%s.%s" % (appid, suffix, ext))
            if os.path.isfile(p):
                return p
    return "steam"


def entry_text(appid, name, icon):
    # Steam launches a shortcut by its 64-bit game id: appid in the high half.
    gameid = (appid << 32) | 0x02000000
    clean = " ".join(name.split())
    return (
        "[Desktop Entry]\n"
        "Type=Application\n"
        "Name=%s\n"
        "Comment=Play this game on Steam\n"
        "Exec=steam steam://rungameid/%d\n"
        "Icon=%s\n"
        "Terminal=false\n"
        "Categories=Game;\n"
        "%s\n" % (clean, gameid, icon, MARK)
    )


def ours():
    out = {}
    for p in glob.glob(os.path.join(APPS, PREFIX + "*.desktop")):
        try:
            with open(p, encoding="utf-8", errors="replace") as f:
                text = f.read()
        except OSError:
            continue
        if MARK in text:
            out[p] = text
    return out


def sync(dry=False, wanted=None):
    if wanted is None:
        root = steam_root()
        if not root:
            print("Steam not found; nothing to do")
            return 0
        wanted = shortcuts(root)
    have = ours()
    target = {
        os.path.join(APPS, "%s%d.desktop" % (PREFIX, appid)): entry_text(appid, name, icon)
        for appid, (name, icon) in wanted.items()
    }
    changed = 0
    for path, text in sorted(target.items()):
        if have.get(path) == text:
            continue
        changed += 1
        print("%s %s" % ("update" if path in have else "add", os.path.basename(path)))
        if not dry:
            os.makedirs(APPS, exist_ok=True)
            tmp = path + ".tmp"
            with open(tmp, "w", encoding="utf-8") as f:
                f.write(text)
            os.replace(tmp, path)
    for path in sorted(set(have) - set(target)):
        changed += 1
        print("remove %s" % os.path.basename(path))
        if not dry:
            os.remove(path)
    if not changed:
        print("up to date (%d shortcut entries)" % len(target))
    elif not dry:
        subprocess.run(["update-desktop-database", APPS], stderr=subprocess.DEVNULL, check=False)
    return 0


def write_units(root):
    """The service and the folders it watches; True if something in them is new."""
    # every folder on the way: a first shortcut or a new account is noticed too
    watch = [os.path.join(root, "userdata")]
    for deep in ("userdata/*/", "userdata/*/config/"):
        watch += [p.rstrip("/") for p in sorted(glob.glob(os.path.join(root, deep)))]
    texts = {
        # Steam saves many times within seconds: wait until it is done, and never give up because of it
        ".service": "[Unit]\nDescription=Selene: launcher entries for non-Steam shortcuts\nStartLimitIntervalSec=0\n\n"
                    "[Service]\nType=oneshot\nExecStartPre=/usr/bin/sleep 2\n"
                    "ExecStart=/usr/bin/python3 \"%s\" --again\n" % os.path.realpath(__file__),
        ".path": "[Unit]\nDescription=Selene: watch Steam's shortcut list\n\n"
                 "[Path]\n%sUnit=%s.service\n\n[Install]\nWantedBy=default.target\n"
                 % ("".join("PathChanged=%s\n" % p for p in watch), UNIT),
    }
    new = False
    os.makedirs(UNITS, exist_ok=True)
    for ext, text in texts.items():
        path = os.path.join(UNITS, UNIT + ext)
        try:
            with open(path) as f:
                same = f.read() == text
        except OSError:
            same = False
        if not same:
            new = True
            with open(path, "w") as f:
                f.write(text)
    return new


def again():
    if not os.path.exists(os.path.join(UNITS, UNIT + ".path")):
        return 0          # uninstalled while the service waited
    root = steam_root()
    if root and write_units(root):
        subprocess.run(["systemctl", "--user", "daemon-reload"], check=False)
        subprocess.run(["systemctl", "--user", "restart", UNIT + ".path"], check=False)
    return sync()


def install():
    root = steam_root()
    if not root:
        print("Steam not found", file=sys.stderr)
        return 1
    write_units(root)
    subprocess.run(["systemctl", "--user", "daemon-reload"], check=False)
    subprocess.run(["systemctl", "--user", "reset-failed", UNIT + ".path", UNIT + ".service"], stderr=subprocess.DEVNULL, check=False)
    subprocess.run(["systemctl", "--user", "enable", UNIT + ".path"], check=False)
    subprocess.run(["systemctl", "--user", "restart", UNIT + ".path"], check=False)
    return sync()


def uninstall():
    subprocess.run(["systemctl", "--user", "disable", "--now", UNIT + ".path"], check=False)
    subprocess.run(["systemctl", "--user", "stop", UNIT + ".service"], stderr=subprocess.DEVNULL, check=False)
    for ext in (".path", ".service"):
        try:
            os.remove(os.path.join(UNITS, UNIT + ext))
        except FileNotFoundError:
            pass
    subprocess.run(["systemctl", "--user", "daemon-reload"], check=False)
    return sync(wanted={})


if __name__ == "__main__":
    arg = sys.argv[1] if len(sys.argv) > 1 else ""
    if arg == "--install":
        sys.exit(install())
    if arg == "--again":
        sys.exit(again())
    if arg == "--uninstall":
        sys.exit(uninstall())
    if arg in ("", "--dry-run"):
        sys.exit(sync(dry=arg == "--dry-run"))
    print(__doc__)
    sys.exit(2)
