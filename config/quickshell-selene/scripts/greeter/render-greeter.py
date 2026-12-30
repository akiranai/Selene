#!/usr/bin/env python3
"""render-greeter.py <hyprland-greeter.lua> <out> - what the login screen takes from this account.

LAYOUT, VARIANT and SESSION come from install-greeter.sh. Writes the login screen's Hyprland file
and a home folder with the look settings and the language.
"""
import json, os, shutil, sys

# Only the look: no place, app, history or rule goes into a file outside the account.
LOOK = """accent activePalette paletteTokens fontSerif fontSans fontMono fontScale uiLocale animations animSpeed
animFps barClock24 cosmicBackdrop cosmicIntensity cosmicDrift cosmicStars cosmicStarDensity cosmicMeteors cosmicDetail
cosmicHeart cosmicAurora cosmicAuroraColor cosmicAuroraSpeed cosmicVibrance cosmicVignette cosmicMeteorBright
cosmicMeteorTrail moonGlow moonHaloSpeed moonPulse moonMaria moonEarthshine moonGlowColor lockBackdropBright lockScene
lockSeason lockSurprises lockFireflies lightScenes ornaments""".split()

src, out = sys.argv[1:]
env = os.environ
lua = open(src).read()
for old, new in (
    ('kb_layout = "us", kb_variant = ""', f'kb_layout = {json.dumps(env["LAYOUT"])}, kb_variant = {json.dumps(env["VARIANT"])}'),
    ('"SELENE_GREETER_SESSION", "start-hyprland"', f'"SELENE_GREETER_SESSION", {json.dumps(env["SESSION"])}'),
):
    if lua.count(old) != 1:
        sys.exit(f"render-greeter: '{old}' is not in {src} exactly once")
    lua = lua.replace(old, new)
conf = os.path.join(out, "home/.config/selene")
os.makedirs(conf, exist_ok=True)
open(os.path.join(out, "hyprland-greeter.lua"), "w").write(lua)

mine = os.path.expanduser("~/.config/selene/")
try:
    settings = json.load(open(mine + "selene.json"))
except Exception:
    settings = {}
keep = {k: settings[k] for k in LOOK if k in settings}
keep.setdefault("uiLocale", "en")
keep["weatherPlace"] = ""      # none: else it shows the weather of the plain place as if it were here
# an own lock picture: a copy goes along, because the login screen cannot read a home
picture = os.path.expanduser(str(settings.get("lockPicture", "")))
if keep.get("lockScene") == "picture" and os.path.isfile(picture):
    name = "lock-picture" + os.path.splitext(picture)[1].lower()
    shutil.copyfile(picture, os.path.join(conf, name))
    keep["lockPicture"] = os.path.join(env.get("GHOME", ""), ".config/selene", name)
json.dump(keep, open(os.path.join(conf, "selene.json"), "w"), indent=2)
lexicon = f"lexicon.{os.path.basename(str(keep['uiLocale']))}.json"
if os.path.exists(mine + lexicon):
    shutil.copyfile(mine + lexicon, os.path.join(conf, lexicon))
print(f"  keyboard: {env['LAYOUT']}   session: {env['SESSION']}   language: {keep['uiLocale']}")
