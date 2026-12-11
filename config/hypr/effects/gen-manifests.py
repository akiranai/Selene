#!/usr/bin/env python3
"""Regenerate every Selene effect package's effect.json and copy the shared helper
(_shared/selene-fx.glsl) into each package (hyprimate helpers must live in the package).

Every effect is geometric: the window is cut into an instanced mesh of pieces (tiles,
ribbons, slats, shards or a deformable grid) that a vertex shader moves, turns and
scatters, optionally followed by a full-target glow pass. bounds = extra drawing margin
[left, top, right, bottom] as fractions of the window, kept small enough that a fullscreen
3440x1440 window stays under hyprimate's 16.7 MP / 8192 px target limits.

All packages share one parameter set, so the single effect_parameters object pushed by
Effects.qml fits whichever effect is selected. Defaults are Theme.qml's stock palette."""
import json, os, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
SHARED = os.path.join(HERE, "_shared", "selene-fx.glsl")


def hexrgb(h):
    h = h.lstrip('#'); return [round(int(h[i:i + 2], 16) / 255, 3) for i in (0, 2, 4)]


PALETTE = {"uGold": "#e2b96a", "uStarlight": "#bfe3ff", "uAstral": "#5a4a9c", "uVoid": "#060818",
           "uCyan": "#8fd0ff", "uAurora": "#7fdcb0", "uMagenta": "#9d5bd2"}

# name: (bounds, instances, vertices per instance, glow pass?, extra helper?)
EFFECTS = {
    "stardust":      ([0.10, 0.35, 0.10, 0.05], 14000, 6, False, False),
    "comet":         ([0.25, 0.25, 0.25, 0.25],  9000, 6, True,  True),
    "aurora":        ([0.08, 0.70, 0.08, 0.05],  9000, 6, False, False),
    "moonrise":      ([0.08, 0.08, 0.08, 0.45],  6000, 6, True,  True),
    "dawn":          ([0.05, 0.20, 0.05, 0.05],  4000, 6, True,  True),
    "constellation": ([0.05, 0.05, 0.05, 0.05], 12000, 3, True,  True),
    "void":          ([0.06, 0.06, 0.06, 0.06],  9000, 6, True,  True),
}

for name, (bounds, instances, count, glow, extra) in EFFECTS.items():
    d = os.path.join(HERE, name)
    shutil.copyfile(SHARED, os.path.join(d, "selene-fx.glsl"))
    params = {"radius": {"type": "float", "default": 10, "min": 0, "max": 64}}
    for k, v in PALETTE.items():
        params[k] = {"type": "vec3", "default": hexrgb(v), "min": 0, "max": 1}
    passes = [{"name": "pieces", "phase": "render", "vertex": f"{name}.vert", "fragment": f"{name}.frag",
               "mesh": "pieces", "outputs": ["output"], "blend": "premultiplied", "clear": True}]
    if glow:
        passes.append({"name": "glow", "phase": "render", "fragment": f"{name}-glow.frag",
                       "outputs": ["output"], "blend": "premultiplied", "clear": False})
    # blur_mask: the pieces pass is replayed on Hyprland's blur-matte callback (hypr_blur_mask)
    # so the window's frosted backdrop follows the pieces (Selene hyprimate patch 0008)
    m = {"version": 1, "events": ["open", "close"], "bounds": bounds, "blur_mask": True,
         "helpers": ["selene-fx.glsl"] + ([f"{name}.glsl"] if extra else []),
         "parameters": params,
         "meshes": {"pieces": {"primitive": "triangles", "count": count, "instances": instances}},
         "passes": passes}
    with open(os.path.join(d, "effect.json"), "w") as f:
        json.dump(m, f, indent=2); f.write("\n")
print("ok", len(EFFECTS))
