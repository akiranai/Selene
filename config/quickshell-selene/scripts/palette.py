#!/usr/bin/env python3
"""palette.py - load the active Selene palette for the asset builders.

Reads ~/.config/selene/selene.json `.paletteTokens` (the 15 Selene theme tokens),
falling back to the built-in defaults (mirrors Theme.qml's _ovr defaults and
apply-palette.sh's tok()). Builders import this so every drawn colour derives
from the live palette instead of hardcoded RGB.

Usage in a builder:
    from palette import load_palette
    pal = load_palette()
    GOLD = pal.gold                 # (r, g, b)
    body = pal.shade("indigo", 26)  # indigo darkened 26% toward black
    glow = pal.rgba("cyan", 90)     # cyan at alpha 90

Default output (no paletteTokens set) reproduces the shipped look.
"""
import json
import os

# Built-in defaults - keep in sync with Theme.qml _ovr() defaults.
DEFAULTS = {
    "void":      "#060818", "midnight": "#0c1230", "indigo":   "#141d44",
    "nebula":    "#3a2f6e", "astral":   "#5a4a9c", "magenta":  "#9d5bd2",
    "crystal":   "#5b8fe6", "cyan":     "#8fd0ff", "starlight":"#bfe3ff",
    "gold":      "#e2b96a", "deepgold": "#b8923f", "moonstone":"#f5ede4",
    "rose":      "#d4899a", "teal":     "#6abfbf", "aurora":   "#7fdcb0",
}


def _hex_to_rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _mix(a, b, pct):
    """blend two (r,g,b) - pct is percent of b (0..100)."""
    return tuple(round((a[i] * (100 - pct) + b[i] * pct) / 100) for i in range(3))


class Palette:
    """name -> (r,g,b), plus tint/shade/mix/rgba derivations."""
    WHITE = (255, 255, 255)
    BLACK = (0, 0, 0)

    def __init__(self, tokens):
        self._t = {k: _hex_to_rgb(v) for k, v in tokens.items()}
        for name, rgb in self._t.items():       # attribute access: pal.gold
            setattr(self, name, rgb)

    def rgb(self, name):
        return self._t[name]

    def tint(self, name, pct):
        """lighten a token pct% toward white."""
        return _mix(self._t[name], self.WHITE, pct)

    def shade(self, name, pct):
        """darken a token pct% toward black."""
        return _mix(self._t[name], self.BLACK, pct)

    def mix(self, a, b, pct):
        """blend token a toward token b by pct% (each may be a name or (r,g,b))."""
        ca = self._t[a] if isinstance(a, str) else a
        cb = self._t[b] if isinstance(b, str) else b
        return _mix(ca, cb, pct)

    def rgba(self, name, a):
        """(r,g,b,a) for a token (or pass a derived tuple as name)."""
        c = self._t[name] if isinstance(name, str) else name
        return (c[0], c[1], c[2], a)


def load_palette(path=None):
    """active palette from selene.json paletteTokens, over the built-in defaults."""
    if path is None:
        path = os.environ.get("SELENE_PALETTE_JSON") or os.path.expanduser("~/.config/selene/selene.json")
    tokens = dict(DEFAULTS)
    try:
        with open(path) as f:
            data = json.load(f)
        for k, v in (data.get("paletteTokens") or {}).items():
            if k in tokens and isinstance(v, str) and v.startswith("#") and len(v) >= 7:
                tokens[k] = v
    except (OSError, ValueError):
        pass
    return Palette(tokens)
