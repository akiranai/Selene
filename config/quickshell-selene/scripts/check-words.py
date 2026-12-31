#!/usr/bin/env python3
"""check-words.py - every word the shell asks for is there, in both languages, with the same %1 %2 in it.
Some names are put together while the shell runs ("devices" + ".title"). A search for the whole name does not find those, so they look
unused and were cleaned away more than once: they are listed in MADE. Whoever adds such a name adds it there; one that is not listed is a fault."""
import glob, json, os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.realpath(__file__)), '..'))
fr, en = json.load(open('strings/fr.json')), json.load(open('../selene/lexicon.en.json'))
MADE = {
    '': 'keyboard.title|devices.title',
    'almanac.': 'break',
    'almanac.cat-': 'personal|work|project|celestial',
    'almanac.repeat-': 'never|day|week|month|year',
    'astrolabe.footer-': 'detail|main|prey|plain',
    'astrolabe.prey-': 'look|ask|wait|stuck|gone|other|desktop',
    'astrolabe.sensor-': 'amd|battery|board|chipset|cpu|drive|intel|lan|nvidia|ram|wifi',
    'astrolabe.sort-': 'cpu|mem',
    'bar.': 'moonNew|moonWaxingCrescent|moonFirstQuarter|moonWaxingGibbous|moonFull|moonWaningGibbous|moonLastQuarter|moonWaningCrescent',
    'calendar.month': '0|1|2|3|4|5|6|7|8|9|10|11',
    'calendar.weekday': '0|1|2|3|4|5|6',
    'capture.done-': 'picture|video|text|qr|code|error',
    'capture.mode-': 'picture|monitor|record|text|qr|colour',
    'capture.tool-': 'arrow|box|pen|marker|text|number|blur|hide',
    'claude.': 'title|waiting|busy|done|idle',
    'control.blurStyle_': 'kawase|frost|acrylic|prism|water|aurora|haze|drops|ripple|heat_shimmer|fluid_jar',
    'control.chap': 'AboutKeys|AboutName|AboutSub|LookName|LookSub|LookKeys|WallName|WallSub|WallKeys|MenusName|MenusSub|MenusKeys|BarName|BarSub|BarKeys|WindowsName|WindowsSub|WindowsKeys|InputName|InputSub|InputKeys|ShortcutsSub|AstrolabeKeys|AstrolabeName|AstrolabeSub|LockKeys|LockName|LockSub|MotionKeys|MotionName|MotionSub|NotifKeys|NotifName|NotifSub|ShortcutsKeys|ShortcutsName|WeatherKeys|WeatherName|WeatherSub|OrbitName|OrbitSub|OrbitKeys|ScreensName|ScreensSub|ScreensKeys',
    'control.fx-': 'void|blossom|butterflies|aurora|starlight|stardust|leaves|fireflies|none',
    'control.fxWay-': 'season|each|one|none',
    'control.wall-': 'moon-gate|open-lake|dawn|day|dusk|night',
    'control.wallWay-': 'moonrise|aurora|stardust|comet|surprise|fade',
    'filter.': 'mono|invert|sepia|contrast|protan|deutan|tritan',
    'hypr.layout-': 'dwindle|master|scrolling|monocle',
    'journal.filter_': 'all|unread',
    'laptop.': 'willPowerOff|willSleep',
    'notebook.hint': 'Entry|List|Edit|Strip|Page',
    'power.': 'lock|suspend|reboot|firmware|poweroff|logout',
    'shortcuts.': 'desc-bright-down|desc-bright-up|desc-clipboard|desc-focus-cursor|desc-focus-down|desc-focus-left|desc-focus-monitor|desc-focus-right|desc-focus-up|desc-fullscreen|desc-layout-orient|desc-lock-session|desc-media-next|desc-media-playpause|desc-media-prev|desc-media-stop|desc-mute-sink|desc-mute-source|desc-prog-filemanager|desc-prog-filesterm|desc-prog-terminal|desc-prog-zen|desc-quit-session|desc-record-toggle|desc-screenshot-annotate|desc-screenshot-area|desc-screenshot-full|desc-shell-reload|desc-surf-astrolabe|desc-surf-calendar|desc-surf-clipboard|desc-surf-console|desc-surf-launcher|desc-surf-meteore|desc-surf-overview|desc-surf-prisme|desc-surf-settings|desc-surf-shortcuts|desc-surf-sigils|desc-surf-skychart|desc-surf-switcher|desc-surf-vision|desc-to-magic|desc-vol-down|desc-vol-up|desc-win-close|desc-win-drag|desc-win-float|desc-win-minimize|desc-win-next|desc-win-pin|desc-win-prev|desc-win-pseudo|desc-win-resize|desc-ws-goto-n|desc-ws-magic|desc-ws-minimized|desc-ws-move-n|desc-ws-next|desc-ws-prev|desc-ws-swap-monitors|desc-surf-notebook|desc-replay-save|desc-audio-next|desc-kb-layout|desc-prog-open',
    'shortcuts.cat-': 'MEDIA|PERSONAL|PROGRAMS|SELENE SURFACES|SYSTEM|WINDOWS|WORKSPACES',
    'sigils.group': '-2|-1|0|1|3|4|5|6|7|8|9',
    'sky.': 'solar-total|solar-annular|solar-hybrid|solar-partial|lunar-total|lunar-partial',
    'sky.shower-': 'quadrantids|lyrids|eta-aquariids|delta-aquariids|perseids|orionids|leonids|geminids|ursids',
    'skychart.': 'moon|sun',
    'skychart.dir_': 'n|ne|e|se|s|so|o|no',
    'skychart.search_kind_': 'dso|moon|planet|star|sun',
    'skychart.sky-': 'Adhafera|Albireo|Aldébaran|Algenubi|Algieba|Alioth|Alkaid|Almach|Alphard|Alphecca|Altaïr|Antarès|Arcturus|BOUVIER|Bételgeuse|CASSIOPÉE|CYGNE|Capella|Caph|Castor|Chort|Cih|Deneb|Denebola|Dubhe|Eltanin|Fawaris|GRANDE OURSE|Gienah|Hamal|Hubble|ISS|Izar|Jupiter|Kochab|LION|LYRE|M101|M104 Sombrero|M11 Canard|M13 Hercule|M15|M2|M20 Trifide|M22|M27 Dumbbell|M3|M31 Andromède|M35|M36|M37|M38|M42 Orion|M44 Praesepe|M45 Pléiades|M5|M51 Tourbillon|M57 Anneau|M6 Papillon|M63 Tournesol|M64 Œil noir|M67|M7 Ptolémée|M8 Lagune|M81 Bode|M82 Cigare|M92|Mars|Megrez|Merak|Mercure|Mirfak|Mizar|Muphrid|Nekkar|Neptune|PETITE OURSE|Phecda|Pherkad|Polaris|Pollux|Procyon|Rasalhague|Rigel|Ruchbah|Régulus|Sadr|Saturne|Schedar|Segin|Seginus|Sheliak|Sirius|Spica|Sulafat|Tiangong|Unukalhai|Uranus|Véga|Vénus|Zosma',
    'switcher.scope-': 'monitor|workspace',
    'vision.do.': 'choose|take|edit|new|delete|close|colour|slider|change|save|cancel',
    'vision.name.': 'void|midnight|indigo|nebula|astral|magenta|crystal|cyan|starlight|gold|deepgold|moonstone|rose|teal|aurora|accent',
    'vision.use.': 'void|midnight|indigo|nebula|astral|magenta|crystal|cyan|starlight|gold|deepgold|moonstone|rose|teal|aurora|accent',
    'welcome.': 'language|languageSub|screens|screensSub|colours|coloursSub|wallpaper|wallpaperSub',
}
bad = ['only in one language: ' + k for k in sorted(set(fr) ^ set(en))]
bad += ['%s: not the same places for numbers and names in both languages' % k for k in fr if k in en and sorted(set(re.findall(r'%\d', fr[k]))) != sorted(set(re.findall(r'%\d', en[k])))]
bad += ['gone, but still asked for at run time: ' + p + s for p, l in MADE.items() for s in l.split('|') if p + s not in en]
spaces = {k.split('.')[0] for k in en}
for f in sorted(glob.glob('**/*.qml', recursive=True) + glob.glob('**/*.js', recursive=True)):
    if os.path.basename(f).startswith('dev-'): continue
    t = open(f, errors='ignore').read()
    for m in re.finditer(r'"([a-z]\w*\.[\w.\-]*)"(\s*\+)?', t):
        if m[2] and any(k.startswith(m[1]) for k in en) and m[1] not in en and m[1] not in MADE: bad.append('%s:%d: "%s" + … is put together at run time and not listed in MADE' % (f, t.count('\n', 0, m.start()) + 1, m[1]))
        if m[1].split('.')[0] not in spaces or m[1] in en or re.search(r'\.(json|png|js|qml|sh|py|css|svg|frag)$', m[1]) or t[:m.start()].split('\n')[-1].lstrip().startswith('//'): continue
        if m[2] and any(k.startswith(m[1]) for k in en): continue
        bad.append('%s:%d: there is no "%s"' % (f, t.count('\n', 0, m.start()) + 1, m[1]))
print('\n'.join(bad) if bad else 'all good: %d words' % len(en)); sys.exit(1 if bad else 0)
