#!/usr/bin/env python3
"""profile-share.py export <name> | import | load <name> - settings profiles from and to ~/Downloads.

A shared file carries looks and behaviour only: nothing about the person, the place or the machine,
in either direction. An imported value must also have the same type as the setting it replaces and
may not contain characters a shell would act on.
load puts a profile in use; pins, favourites and how often apps are used stay as they are now.
"""
import json, pathlib, re, sys

HOME = pathlib.Path.home()
PROFILES = HOME / ".config/selene/profiles"
DOWN = HOME / "Downloads"
PRIVATE = {"clipboardPins", "clipboardPics", "glyphRecents", "calcHistory", "colourHistory", "appUsage", "appFavorites", "weatherPlace", "weatherLat", "weatherLon", "notifRules",
           "wallpaper", "wallpapersByScreen", "liveWallpaperByScreen", "liveWallpaperProps", "wallFavs", "wallHours",
           "wallLast", "wallPart", "effectsExclusions", "brightTrim", "brightPart", "ddcBuses", "paletteFileRoot",
           "lockChibi", "lockPicture", "menuPicture",
           "discSky", "switcherSky", "lockSky", "discSkyMoonFor", "switcherSkyMoonFor", "lockSkyMoonFor",      # no settings any more, but still in profiles saved before
           "dndUntil", "themedAssetsReady", "assetVersion", "welcomed"}
MINE = {"clipboardPins", "clipboardPics", "glyphRecents", "calcHistory", "colourHistory", "appUsage", "appFavorites", "wallFavs", "dndUntil", "welcomed", "assetVersion"}
NAME = r"[^/\n]+"          # as the file is called, also one somebody put there by hand
SHELL = re.compile(r"[`$;|&<>\\\"'\n\r]")


def risky(v):
    if isinstance(v, str):
        return bool(SHELL.search(v)) or ".." in v
    if isinstance(v, dict):
        return any(risky(k) or risky(x) for k, x in v.items())
    if isinstance(v, list):
        return any(map(risky, v))
    return False


def same_type(a, b):
    num = (int, float)
    if isinstance(a, bool) or isinstance(b, bool):
        return isinstance(a, bool) and isinstance(b, bool)
    return isinstance(a, num) and isinstance(b, num) or type(a) is type(b)


def read(path):
    d = json.loads(path.read_text())
    if not isinstance(d, dict):
        raise ValueError("not a settings file")
    return d


if sys.argv[1:2] == ["export"] and len(sys.argv) == 3 and re.fullmatch(NAME, sys.argv[2]):
    d = read(PROFILES / f"{sys.argv[2]}.json")
    DOWN.mkdir(exist_ok=True)
    (DOWN / f"selene-{sys.argv[2]}.json").write_text(json.dumps({k: v for k, v in d.items() if k not in PRIVATE}, indent=2))
elif sys.argv[1:2] == ["load"] and len(sys.argv) == 3 and re.fullmatch(NAME, sys.argv[2]):
    conf = HOME / ".config/selene/selene.json"
    d, now = read(PROFILES / f"{sys.argv[2]}.json"), read(conf)
    d = {k: v for k, v in d.items() if k not in MINE} | {k: v for k, v in now.items() if k in MINE}
    tmp = conf.with_name("selene.json.new")
    tmp.write_text(json.dumps(d, indent=4))
    tmp.replace(conf.resolve())
elif sys.argv[1:] == ["import"]:
    PROFILES.mkdir(parents=True, exist_ok=True)
    mine = read(HOME / ".config/selene/selene.json")
    for f in sorted(DOWN.glob("selene-*.json")):
        name = re.sub(r"[^A-Za-z0-9_-]", "", f.stem[len("selene-"):])
        try:
            theirs = read(f)
        except (ValueError, OSError) as e:
            print(f"{f.name}: skipped, {e}")
            continue
        # start from the settings of this machine, so what a profile does not say stays as it is
        take = {k: v for k, v in theirs.items() if k in mine and k not in PRIVATE and same_type(mine[k], v) and not risky(v)}
        if name and take:
            (PROFILES / f"{name}.json").write_text(json.dumps({**mine, **take}, indent=2))
            print(f"{f.name}: {len(take)} settings taken, {len(theirs) - len(take)} left out")
else:
    sys.exit(__doc__)
