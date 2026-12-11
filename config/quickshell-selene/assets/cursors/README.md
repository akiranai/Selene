# Selene-cursors templates

Source for the Selene cursor theme (Volantes art via Catppuccin, see AUTHORS).
`scripts/build-cursor-theme.sh` recolors these SVGs from the live palette tokens
and rebuilds + installs the theme to ~/.local/share/icons/Selene-cursors.

Canonical placeholder hexes in the SVGs (case-insensitive):
  #bfe3ff  BODY      → gold token
  #0c1230  OUTLINE   → midnight token
  #141d44  SECONDARY → indigo token
(#000000 blur shadows stay black.)

`scalable/<shape>/` = svg frame(s) + metadata.json (hotspot in the 32-unit
canvas, nominal 24, per-frame delay) + meta.hl (hyprcursor metadata, zipped
into the .hlc). `aliases.txt` = xcursor alias symlinks (name target).
