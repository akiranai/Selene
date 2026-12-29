#!/usr/bin/env python3
"""pointer-theme.py OUT [low=#rrggbb] [high=#rrggbb] [night=#rrggbb] [deep=#rrggbb] [size=24]
pointer-theme.py OUT look=golden [body=#rrggbb] [line=#rrggbb] [second=#rrggbb] [size=24]
Draws Selene's mouse pointers and packs them as a theme into the folder OUT: SVG for Hyprland (hyprcursor), and pictures
for older programs that bring their own pointer (xcursor; without rsvg-convert and xcursorgen these are left out).
build-cursor-theme.sh calls it with the colours of the palette.

  low, high     the light along the edge, from one end to the other (the two colours of the northern light)
  night, deep   the inside, and the shadow (midnight and void of the palette)
  look=golden   the other look: pictures by others (assets/cursors), in a colour, one for its outline and one for small parts
  size          the size in use; the pictures for older programs then exist in just this size, too

Everything is drawn on 32 units, 24 of them are the size of the pointer. There are two kinds: dark things with a line of
light along their edge (arrow, pen), and lines of light with a dark edge (text, sizes, crosses). So each one stands out on
black and on white. Hyprland draws all pictures when it loads the theme, and the whole desktop waits for that: a blur
costs 0.15 ms each time, so the turning ring, which has 96 pictures, does without. Standard library only."""
import colorsys, json, math, os, re, shutil, subprocess, sys, zipfile
from concurrent.futures import ThreadPoolExecutor

# ── colours ─────────────────────────────────────────────────────────────────
def parts(c): return [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
def hexa(p): return "#" + "".join(f"{round(min(1, max(0, v)) * 255):02x}" for v in p)
def mix(a, b, k): return hexa(x * (1 - k) + y * k for x, y in zip(parts(a), parts(b)))
def light_of(c):      # how bright it is to the eye, 0..1
    return sum(f * (v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4) for f, v in zip((.2126, .7152, .0722), parts(c)))
def turned(c, turn, strong, bright, least=0.):      # another hue (degrees), more or less colour, brighter, but at least so bright
    h, s, v = colorsys.rgb_to_hsv(*parts(c))
    return hexa(colorsys.hsv_to_rgb((h + turn / 360) % 1, min(1, s * strong), max(least, min(1, v * bright))))
def seen(c, ground, least):      # the same colour, as much lighter as it needs to stand out from the ground
    for k in range(51):
        lighter = mix(c, "#ffffff", k / 50)
        if (light_of(lighter) + .05) / (light_of(ground) + .05) >= least: return lighter
    return "#ffffff"

def colours(low="#2fb4c8", high="#5a4bd8", night="#0c1230", deep="#060818"):
    while light_of(night) > .03: night = mix(night, "#000000", .2)      # a palette by day: the inside stays dark
    while light_of(deep) > .012: deep = mix(deep, "#000000", .2)
    teal, violet = turned(low, -5.4, .92, 1.07, .84), turned(high, 8.6, .94, 1.18, .84)
    (h0, s0, _), (h1, s1, _) = (colorsys.rgb_to_hsv(*parts(c)) for c in (teal, violet))
    blue = hexa(colorsys.hsv_to_rgb((h0 + .58 * ((h1 - h0 + .5) % 1 - .5)) % 1, s0 + .7 * (s1 - s0), 1))      # between the two, the short way round
    return dict(night=night, deep=deep, mint=turned(low, -17.8, .456, 9, .9), pale=turned(low, -18, .205, 9, .9), teal=seen(teal, night, 4),
                blue=seen(blue, night, 4), violet=seen(violet, night, 3.4), full=turned(high, 6.4, 1.1, .96), rose="#ff8aa9")
K = colours()

# ── lines and shapes, as SVG paths ──────────────────────────────────────────
M = (16., 16.)      # the middle
def rad(a): return a * math.pi / 180
def n(p): return f"{p[0]:.2f} {p[1]:.2f}"
def on(c, r, a): return (c[0] + r * math.sin(rad(a)), c[1] - r * math.cos(rad(a)))      # on a circle; 0 = up, clockwise
def poly(*ps): return "M" + "L".join(n(p) for p in ps) + "Z"
def ring(c, r): return f"M{c[0] - r:.2f} {c[1]:.2f}a{r:.2f} {r:.2f} 0 1 0 {2 * r:.2f} 0a{r:.2f} {r:.2f} 0 1 0 {-2 * r:.2f} 0Z"
def arc(c, r, a, b): return f"M{n(on(c, r, a))}A{r:.2f} {r:.2f} 0 {int(b - a > 180)} 1 {n(on(c, r, b))}"
def rod(a, b, r):      # a round bar from a to b
    l = math.hypot(b[0] - a[0], b[1] - a[1]) or 1; x, y = (b[1] - a[1]) / l * r, -(b[0] - a[0]) / l * r; turn = f"A{r:.2f} {r:.2f} 0 0 1 "
    return f"M{a[0] - x:.2f} {a[1] - y:.2f}{turn}{a[0] + x:.2f} {a[1] + y:.2f}L{b[0] + x:.2f} {b[1] + y:.2f}{turn}{b[0] - x:.2f} {b[1] - y:.2f}Z"

# ── ink: a run of colours from a to b, a painted path, a whole picture ──────
def run(name, a, b, stops):
    return f'<linearGradient id="{name}" gradientUnits="userSpaceOnUse" x1="{a[0]:.2f}" y1="{a[1]:.2f}" x2="{b[0]:.2f}" y2="{b[1]:.2f}">' \
        + "".join(f'<stop offset="{o:.3f}" {c}/>' for o, c in stops) + "</linearGradient>"
def light(name, a, b, *stops): return run(name, a, b, [(o, f'stop-color="{c}"') for o, c in stops])
def northern(name, a, b, white=0.): return light(name, a, b, (0, mix(K["mint"], "#ffffff", white)), (.3, K["teal"]), (.65, K["blue"]), (1, K["violet"]))
def warning(name, a, b): return light(name, a, b, (0, "#ffd3dc"), (.35, K["rose"]), (1, K["violet"]))
def glow(name, c, r, stops):
    return f'<radialGradient id="{name}" gradientUnits="userSpaceOnUse" cx="{c[0]:.2f}" cy="{c[1]:.2f}" r="{r:.2f}">' \
        + "".join(f'<stop offset="{o:.3f}" stop-color="{k}" stop-opacity="{v}"/>' for o, k, v in stops) + "</radialGradient>"
def path(d, fill="none", stroke="none", w=0., more=""):
    return f'<path d="{d}" fill="{fill}"' + (f' stroke="{stroke}" stroke-width="{w:.2f}"' if w else "") + (" " + more if more else "") + "/>"
SOFT = "".join(f'<filter id="{i}" filterUnits="userSpaceOnUse" x="0" y="0" width="32" height="32" color-interpolation-filters="sRGB">'
               f'<feGaussianBlur stdDeviation="{s}"/></filter>' for i, s in (("s", 1.05), ("g", 1.4), ("h", .7)))      # shadow, glow, narrow glow
def svg(*drawn):      # each: (definitions, body)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="32" height="32"><defs>{SOFT}{"".join(d for d, _ in drawn)}</defs>' \
        f'<g stroke-linejoin="round" stroke-linecap="round">{"".join(b for _, b in drawn)}</g></svg>'

# ── the two kinds ───────────────────────────────────────────────────────────
def thing(d, a, b, lit=0.):
    """dark, with light along its edge from a to b. lit 0..1: the light runs into it"""
    defs, fill = northern("ea", a, b, lit), K["night"]
    if lit:
        q = .0001 + lit * 1.1; fill = "url(#fa)"
        defs += light("fa", a, b, (0, mix(K["night"], K["pale"], min(1, q * 2))), (min(1, max(.001, q * .4)), mix(K["night"], K["teal"], min(1, q * 1.6))),
                      (min(1, max(.002, q * .8)), mix(K["night"], K["blue"], min(1, q))), (1, mix(K["night"], K["full"], lit)))
    return defs, f'<g filter="url(#s)" opacity="0.42">' + path(d, K["deep"], K["deep"], 3.2, 'transform="translate(.3 1)"') + "</g>" \
        + f'<g filter="url(#g)" opacity="{.42 + .3 * lit:.2f}">{path(d, "none", "url(#ea)", 3.4)}</g>' \
        + path(d, K["night"], K["night"], 3.3) + path(d, "none", "url(#ea)", 2.3) + path(d, fill)

def lines(d, a, b, w=1.7, solid="", edge=northern, veil="", near=False):
    """lines of light with a dark edge. solid: filled pieces of the same light; veil: a pane, half dark; near: a narrow glow, for small signs close to the rim"""
    e = "url(#eb)"; body = path(veil, K["night"], more='fill-opacity=".38"') if veil else ""
    for blur, ink, wider, strong, move in (("s", K["deep"], 1.3, .34, ' transform="translate(.3 1)"'), ("h" if near else "g", e, 1.7, .5, "")):
        body += f'<g filter="url(#{blur})" opacity="{strong}"{move}>' + (path(d, "none", ink, w + wider) if d else "") + (path(solid, ink, ink, 1.6) if solid else "") + "</g>"
    body += (path(d, "none", K["night"], w + 1.6) if d else "") + (path(solid, K["night"], K["night"], 2.1) if solid else "")
    return edge("eb", a, b), body + (path(d, "none", e, w) if d else "") + (path(solid, e, e, .5) if solid else "")

# ── the arrow, and small signs beside it ────────────────────────────────────
TIP, LEAN = (5.6, 5.), 27.
def arrow(lit=0., tip=TIP, lean=LEAN):
    s, c = math.sin(rad(lean)), math.cos(rad(lean)); at = lambda d, side=0.: (tip[0] + d * s + side * c, tip[1] + d * c - side * s)
    x, y = 20.6 * math.cos(rad(20)), 20.6 * math.sin(rad(20)); return thing(poly(tip, at(x, -y), at(14.6), at(x, y)), tip, at(21), lit)
B = (24.9, 25.6)      # where the small sign stands
def small(d, r=3.6, w=1.6, **more): return arrow(), lines(d, (B[0] - r, B[1] - r), (B[0] + r, B[1] + r), w=w, near=True, **more)

def turning(c, r, t, w):
    """a ring of northern light that goes round (t 0..1) and fades behind its head. Two half rings, each with a run of colours of its own:
    a mask, which would be the simple way, takes four times as long to draw"""
    a, tones, flat = 360 * t, ((0, "mint"), (.35, "teal"), (.7, "blue"), (1, "violet")), 'stroke-linecap="butt"'
    def tone(p): (p0, k0), (p1, k1) = next((x, y) for x, y in zip(tones, tones[1:]) if p <= y[0] + 1e-9); return mix(K[k0], K[k1], (p - p0) / (p1 - p0))
    # v: how far behind the head, 0..360 degrees; along(v): where that lies on the straight line from the head to the other side
    fade = lambda v: max(0, 1 - v / 320) ** 1.2; along = lambda v: (1 - math.cos(rad(v))) / 2
    solid = lambda v: f'stop-color="{mix(K["night"], tone(along(v)), fade(v))}"'; clear = lambda v: f'stop-color="{tone(along(v))}" stop-opacity="{fade(v):.3f}"'
    halves = (range(0, 181, 30), arc(c, r, a - 181, a)), ((320, 300, 270, 240, 210, 180), arc(c, r, a - 360, a - 180))
    defs = "".join(run(f"{kind}{i}", on(c, r, a), on(c, r, a + 180), [(along(v), ink(v)) for v in vs]) for kind, ink in (("w", solid), ("v", clear)) for i, (vs, _) in enumerate(halves))
    halo = "".join(path(d, "none", f"url(#v{i})", w + wider, f'{flat} stroke-opacity="{k}"') for wider, k in ((3.2, .12), (1.5, .24)) for i, (_, d) in enumerate(halves))
    head, under, far = on(c, r, a), (c[0] + .2, c[1] + .7), r + w / 2 + 3
    defs += glow("x", under, far, [(max(0, r - w / 2 - 3) / far, K["deep"], 0), ((r - w / 2) / far, K["deep"], .3), ((r + w / 2 + .6) / far, K["deep"], .3), (.88, K["deep"], .07), (1, K["deep"], 0)])
    defs += glow("y", head, w * 1.9, [(0, K["mint"], .6), (.35, K["mint"], .42), (.7, K["mint"], .1), (1, K["mint"], 0)])
    return defs, path(ring(under, far), "url(#x)") + path(ring(c, r), "none", K["night"], w + 2.1) + halo \
        + "".join(path(halves[i][1], "none", f"url(#w{i})", w, flat) for i in (1, 0)) + path(ring(head, w * 1.9), "url(#y)") + path(ring(head, w / 2), K["pale"])

# ── sizes: the arrow's own head, small, at both ends ────────────────────────
def head(p, a, long=6.2, half=3.7, notch=4.6):      # its tip at p, pointing to a
    s, c = math.sin(rad(a)), math.cos(rad(a)); at = lambda d, side=0.: (p[0] - d * s + side * c, p[1] + d * c + side * s)
    return poly(p, at(long, half), at(notch), at(long, -half))
def both(a, far=10.6, bar=0.):      # bar: two heads beside a bar of this length instead of a line between them
    p, q = on(M, far, a), on(M, far, a + 180); d = [on(M, bar, a + 90), on(M, bar, a - 90)] if bar else [on(M, far - 5, a), on(M, far - 5, a + 180)]
    return lines(f"M{n(d[0])}L{n(d[1])}", *((q, p) if a in (90, 45) else (p, q)), w=1.6, solid=head(p, a) + head(q, a + 180))
def single(a): p, q = on(M, 10.6, a), on(M, 10.6, a + 180); return lines(f"M{n(on(M, 4, a))}L{n(q)}", p, q, w=1.8, solid=head(p, a, 7.4, 4.8, 5.6))

# ── taking hold of something, t 0..1: four arcs round a point close to a ring ──
def grip(t): return lines("".join(arc(M, 7.4 - 2.7 * t, a - 29 - 12.5 * t, a + 29 + 12.5 * t) for a in (45, 135, 225, 315)), (9, 9), (23, 23), w=1.7 + .3 * t, solid=ring(M, .9 + 1.02 * t))

# ── every pointer: name, pictures [(t, ms)], the point that counts, drawing, other names ──
def question(c, k): x, y = c; return f"M{x - 2.3 * k:.2f} {y - 2.0 * k:.2f}A{2.3 * k:.2f} {2.3 * k:.2f} 0 1 1 {x + .9 * k:.2f} {y + .1 * k:.2f}Q{x:.2f} {y + .6 * k:.2f} {x:.2f} {y + 1.7 * k:.2f}"
STAYS = 900000      # ms: a movement that is shown once ends in a picture that stays
def once(k, ms): return [((i + 1) / k, ms if i < k - 1 else STAYS) for i in range(k)]
def round_(k, ms): return [(i / k, ms) for i in range(k)]
def ease(t): return 1 - (1 - min(1, max(0, t))) ** 3

def shapes():
    still, tip, middle, lens, pen = [("x", 0)], (TIP[0] - .55, TIP[1] - .8), M, (13.6, 13.6), (6.4, 25.6); x, y = B
    zoom = lambda sign: [lines(ring(lens, 7.2) + "M19.2 19.2L25.4 25.4" + sign, (7, 7), (26, 26), w=1.8, veil=ring(lens, 7.2))]
    cross = "".join(f"M{n(on(M, 3.4, a))}L{n(on(M, 10.8, a))}" for a in (0, 90, 180, 270))
    return [
        ("default", still, tip, lambda t: [arrow()], "left_ptr arrow top_left_arrow left_arrow wayland-cursor"),
        ("pointer", once(12, 28), tip, lambda t: [arrow(ease(t))], "hand hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106"),
        ("text", still, middle, lambda t: [lines("M16 7.4V24.6", (16, 7), (16, 25))], "xterm ibeam"),
        ("vertical-text", still, middle, lambda t: [lines("M7.4 16H24.6", (7, 16), (25, 16))], "048008013003cff3c00c801001200000"),
        ("wait", round_(48, 42), middle, lambda t: [turning(M, 7.6, t, 2.)], "watch clock 0426c94ea35c87780ff01dc239897213"),
        ("progress", round_(48, 42), tip, lambda t: [arrow(), turning(B, 3.5, t, 1.6)], "left_ptr_watch half-busy 00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599 9116a3ea924ed2162ecab71ba103b17f"),
        ("help", still, tip, lambda t: small(question((x, y - .9), 1.12), solid=ring((x, y + 4.0), .55)), "left_ptr_help question_arrow whats_this gumby dnd-ask 5c6cd98b3f3ebcb1f9c7f1c204630408 d9ce0ab605698f320427677b458ad60b"),
        ("context-menu", still, tip, lambda t: small(f"M{x - 3.4} {y - 3.1}H{x + 3.4}M{x - 3.4} {y}H{x + 3.4}M{x - 3.4} {y + 3.1}H{x + 1.2}"), "08ffe1e65f80fcfdf9fff11263e74c48"),
        ("copy", still, tip, lambda t: small(f"M{x - 3.5} {y}H{x + 3.5}M{x} {y - 3.5}V{y + 3.5}"), "dnd-copy 08ffe1cb5fe6fc01f906f1c063814ccf 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8"),
        ("alias", still, tip, lambda t: small(f"M{x - 3.2} {y + 3.2}L{x + 3} {y - 3}M{x - 1.7} {y - 3.2}H{x + 3.2}V{y + 1.7}"), "link dnd-link 0876e1c15ff2fc01f906f1c363074c0f 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8"),
        ("no-drop", still, tip, lambda t: small(ring(B, 3.5) + f"M{x - 2.3} {y - 2.3}L{x + 2.3} {y + 2.3}", edge=warning), "dnd-no-drop dnd-none 03b6e0fcb3499374a867d041f52298f0"),
        ("not-allowed", still, middle, lambda t: [lines(ring(M, 7.6) + "M10.8 10.8L21.2 21.2", (9, 9), (23, 23), w=2., edge=warning)], "forbidden circle crossed_circle 03b6e0fcb3499374a867c041f52298f0"),
        ("grab", still, middle, lambda t: [grip(0)], "openhand 5aca4d189052212118709018842178c0"),
        ("grabbing", once(7, 24), middle, lambda t: [grip(ease(t))], "closedhand dnd-move pointer-move 208530c400c041818281048008011002 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f fcf21c00b30f7e3f83fe0dfd12e71cff"),
        ("all-scroll", still, middle, lambda t: [lines("", (8, 8), (24, 24), solid="".join(head(on(M, 11.2, a), a, 5.4, 3.5, 4.1) for a in (0, 90, 180, 270)) + ring(M, 1.2))], "fleur move size_all all-resize"),
        ("ew-resize", still, middle, lambda t: [both(270)], "size_hor size-hor e-resize w-resize h_double_arrow sb_h_double_arrow left_side right_side left_tee right_tee 028006030e0e7ebffc7f7070c0600140"),
        ("ns-resize", still, middle, lambda t: [both(0)], "size_ver size-ver n-resize s-resize v_double_arrow sb_v_double_arrow double_arrow top_side bottom_side top_tee bottom_tee based_arrow_up based_arrow_down 00008160000006810000408080010102"),
        ("nesw-resize", still, middle, lambda t: [both(45)], "size_bdiag size-bdiag ne-resize sw-resize fd_double_arrow top_right_corner bottom_left_corner ur_angle ll_angle 50585d75b494802d0151028115016902 fcf1c3c7cd4491d801f1e1c78f100000"),
        ("nwse-resize", still, middle, lambda t: [both(315)], "size_fdiag size-fdiag nw-resize se-resize bd_double_arrow top_left_corner bottom_right_corner ul_angle lr_angle 38c5dff7c7b8962045400281044508d2 c7088f0f3e6c8088236ef8e1e3e70000"),
        ("col-resize", still, middle, lambda t: [both(270, 11.2, 7.6)], "split_h 043a9f68147c53184671403ffa811cc5 14fef782d02440884392942c11205230"),
        ("row-resize", still, middle, lambda t: [both(0, 11.2, 7.6)], "split_v 2870a09082c103050810ffdffffe0204 c07385c7190e701020ff7ffffd08103c"),
        ("crosshair", still, middle, lambda t: [lines(cross, (7.9, 7.9), (24.1, 24.1), w=1.35, solid=ring(M, .35))], "cross cross_reverse diamond_cross tcross target"),
        ("cell", still, middle, lambda t: [lines("M16 9.4V22.6M9.4 16H22.6", (10, 10), (22, 22), w=2.2)], "plus dotbox dot_box_mask draped_box icon dot"),
        ("zoom-in", still, lens, lambda t: zoom("M10.5 13.6H16.7M13.6 10.5V16.7"), "zoom_in f41c0e382c94c0958e07017e42b00462"),
        ("zoom-out", still, lens, lambda t: zoom("M10.5 13.6H16.7"), "zoom_out f41c0e382c97c0938e07017e42800402"),
        ("pencil", still, (pen[0] - .7, pen[1] + .7), lambda t: [thing(poly(pen, (8.5, 18.4), (20.0, 6.9), (25.1, 12.0), (13.6, 23.5)), pen, (24, 8)), (light("et", pen, (12, 20), (0, K["mint"]), (1, K["teal"])), path(poly(pen, (7.25, 22.05), (9.95, 24.75)), "url(#et)", "url(#et)", .6))], "draft"),
        ("color-picker", still, (pen[0] - .7, pen[1] + .7), lambda t: [thing(rod((7.4, 24.6), (17.6, 14.4), 1.2) + rod((14.6, 11.4), (20.6, 17.4), .9) + rod((19.4, 12.6), (23.2, 8.8), 2.5), pen, (25, 7))], ""),
        ("x-cursor", still, middle, lambda t: [lines("M9.8 9.8L22.2 22.2M22.2 9.8L9.8 22.2", (9, 9), (23, 23), w=2.2)], "X_cursor pirate kill"),
        ("center_ptr", still, (16, 4.4), lambda t: [arrow(0, (16., 5.4), 0.)], ""),
        ("right_ptr", still, (32 - tip[0], tip[1]), lambda t: [arrow(0, (32 - TIP[0], TIP[1]), -LEAN)], "right_arrow draft_large draft_small"),
        ("up-arrow", still, (16, 5), lambda t: [single(0)], "sb_up_arrow"), ("down-arrow", still, (16, 27), lambda t: [single(180)], "sb_down_arrow"),
        ("left-arrow", still, (5, 16), lambda t: [single(270)], "sb_left_arrow"), ("right-arrow", still, (27, 16), lambda t: [single(90)], "sb_right_arrow")]

# ── the golden look: the same list, with the pictures of assets/cursors (see AUTHORS and LICENSE there) ──
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/cursors")
def golden(body="#e2b96a", line="#0c1230", second="#141d44"):
    folder = ART + "/scalable"; own = {d for d in os.listdir(folder) if os.path.isdir(f"{folder}/{d}") and not os.path.islink(f"{folder}/{d}")}
    leads, names = dict(l.split() for l in open(ART + "/aliases.txt") if l.strip()), {d: [] for d in own}
    def find(name):
        while name not in own and name in leads: name = leads[name]
        return name if name in own else None
    for first, _, _, _, also in shapes():      # a name it does not know, or knows only as the plain arrow, gets the picture of its kind
        kind = [first, *also.split()]; usual = next(filter(None, map(find, kind)))
        for name in kind:
            to = find(name); to = to if to and (to != "default" or first == "default") else usual
            if to != name: names[to].append(name)
    ours = {"#bfe3ff": body, "#0c1230": line, "#141d44": second}      # the colours they are kept in
    def picture(shape, f): return re.sub("|".join(ours), lambda m: ours[m[0].lower()], open(f"{folder}/{shape}/{f}").read(), flags=re.I)
    for d in sorted(own):
        frames = json.load(open(f"{folder}/{d}/metadata.json"))
        yield d, [(f["filename"], f.get("delay", 0)) for f in frames], (frames[0]["hotspot_x"], frames[0]["hotspot_y"]), lambda f, d=d: picture(d, f), " ".join(names[d])

# ── the theme ───────────────────────────────────────────────────────────────
SIZES = (24, 32, 48, 64)      # for older programs
def pack(out, size, pointers, says, beside=()):
    out = out.rstrip("/"); new, gone = out + ".new", out + ".gone"; shutil.rmtree(new, ignore_errors=True)
    for d in ("hyprcursors", "cursors", "pictures"): os.makedirs(f"{new}/{d}")
    for f in beside: shutil.copy(f, new)
    open(new + "/manifest.hl", "w").write(f"name = Selene\ndescription = {says}\nversion = 2.0.0\ncursors_directory = hyprcursors\n")
    open(new + "/index.theme", "w").write(f"[Icon Theme]\nName=Selene\nComment={says}\n")
    older, jobs, lists = shutil.which("rsvg-convert") and shutil.which("xcursorgen"), [], {}
    for name, times, (x, y), draw, also in pointers:
        meta = f"resize_algorithm = none\nhotspot_x = {x / 32:.4f}\nhotspot_y = {y / 32:.4f}\nnominal_size = 0.75\n"; lists[name] = []
        # an older program would start a movement again and again that is meant to be seen once: it gets the last picture. What goes round in many pictures has half of them there
        turns = len(times) > 1 and times[-1][1] < STAYS; each = 2 if len(times) > 24 else 1; wanted = [i for i in range(len(times)) if (i % each == 0 if turns else i == len(times) - 1)]
        with zipfile.ZipFile(f"{new}/hyprcursors/{name}.hlc", "w", zipfile.ZIP_DEFLATED) as z:
            for i, (t, ms) in enumerate(times):
                f, drawn = f"{name}-{i:02d}.svg", draw(t); drawing = drawn if isinstance(drawn, str) else svg(*drawn); z.writestr(f, drawing); meta += f"define_size = 0, {f}" + (f", {ms}" if ms else "") + "\n"
                if not older or i not in wanted: continue
                open(f"{new}/pictures/{f}", "w").write(drawing)
                for s in sorted({*SIZES, size}):
                    px = round(s * 32 / 24); png = f"{new}/pictures/{f[:-4]}-{s}.png"; jobs.append((f"{new}/pictures/{f}", str(px), png))
                    lists[name].append(f"{s} {round(x * px / 32)} {round(y * px / 32)} {png}" + (f" {ms * each}" if turns else ""))
            z.writestr("meta.hl", meta + "".join(f"define_override = {a}\n" for a in also.split()))
        if older:
            for a in also.split(): os.symlink(name, f"{new}/cursors/{a}")
    def picture(j): subprocess.run(["rsvg-convert", "-w", j[1], "-h", j[1], j[0], "-o", j[2]], check=True)
    def one_file(name): f = f"{new}/pictures/{name}.cfg"; open(f, "w").write("\n".join(lists[name]) + "\n"); subprocess.run(["xcursorgen", f, f"{new}/cursors/{name}"], check=True)
    if older:
        with ThreadPoolExecutor(os.cpu_count() or 8) as pool: list(pool.map(picture, jobs)); list(pool.map(one_file, lists))
    shutil.rmtree(new + "/pictures"); shutil.rmtree(gone, ignore_errors=True)
    if os.path.lexists(out): os.rename(out, gone)      # all at once: a program that starts just now finds the old one or the new one
    os.rename(new, out); shutil.rmtree(gone, ignore_errors=True)
    return f"{len(lists)} pointers" + (f", {len(jobs)} pictures for older programs" if older else ", none for older programs (these need librsvg and xorg-xcursorgen)")

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1].startswith("-"): sys.exit(__doc__)
    more = dict(a.split("=", 1) for a in sys.argv[2:]); size = int(more.pop("size", 24))
    if more.pop("look", "") == "golden": print(pack(sys.argv[1], size, golden(**more), "Golden, after volantes-cursors (see AUTHORS)", (ART + "/AUTHORS", ART + "/LICENSE")))
    else: K.update(colours(**more)); print(pack(sys.argv[1], size, shapes(), "Night with a line of northern light, drawn by Selene"))
