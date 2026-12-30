#!/usr/bin/env python3
# Resolve XDG icon NAMES to absolute file paths using the GTK icon theme (honours the active
# theme + its Inherits chain incl. hicolor). Quickshell's image://icon provider doesn't fall
# back to hicolor here, so icons that live only in hicolor (many app/tray icons) render as a
# magenta placeholder; resolving to a real file and loading it via file:// fixes that.
#
# Usage: icon-resolve.py <name|/abs/path|file://…> …   →  one "<input>\t<path-or-empty>" line each,
# none for a name with a tab or a line break: its answer would stand under another name.
import sys, os

theme = None
try:
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import Gtk
    theme = Gtk.IconTheme.get_default()
except Exception:
    theme = None

for name in sys.argv[1:]:
    path = ""
    if "\t" in name or "\n" in name:
        continue
    if name.startswith("file://"):
        path = name[7:]
    elif name.startswith("/"):
        path = name
    elif theme is not None:
        try:
            info = theme.lookup_icon(name, 64, 0)
            if info:
                path = info.get_filename() or ""
        except Exception:
            path = ""
    if not os.path.exists(path):          # a theme also names links that lead nowhere
        path = ""
    sys.stdout.write(f"{name}\t{path}\n")
