# The golden pointer

One of Selene's two pointers (Volantes art via Catppuccin, see AUTHORS); Aurora, the
other one, is drawn by the script itself. `scripts/pointer-theme.py` (look=golden) puts
the colours of the palette into these SVGs and packs them; `scripts/build-cursor-theme.sh`
puts the result into ~/.local/share/icons/Selene-cursors.

Canonical placeholder hexes in the SVGs (case-insensitive):
  #bfe3ff  BODY      → gold token
  #0c1230  OUTLINE   → midnight token
  #141d44  SECONDARY → indigo token
(#000000 blur shadows stay black.)

`scalable/<shape>/` = svg frame(s) + metadata.json (hotspot in the 32-unit
canvas, nominal 24, per-frame delay). `aliases.txt` = other names of a shape
(name target); names it lacks come from the list in pointer-theme.py. The meta.hl
files and the links in `scalable/` are not read any more.
