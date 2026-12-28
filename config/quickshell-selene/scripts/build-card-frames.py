#!/usr/bin/env python3
"""Draws the carved card frames of the window switcher (night blue and gold) on the crystal cards' canvas."""
import subprocess, sys, pathlib
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets/painted"
STY = {
 "night": dict(hi="#3b4a8c", mid="#1d2656", lo="#10163a", line="#d9b56a", carve="#f4dca0", edge="#e2c078", rib="#2b3670", rib2="#151c48"),
}
def frame(w, h, c):
    pad = int(w * .26); W, H = w + 2*pad, h + 2*pad
    X = lambda t: pad + w*t
    Y = lambda t: pad + h*t
    def hexa(i):      # i = inset in px, bevels at 16 / 84 %
        s = i * .55
        return f"M{X(.5)},{Y(0)+i*1.15} L{X(1)-i},{Y(.16)+s} L{X(1)-i},{Y(.84)-s} L{X(.5)},{Y(1)-i*1.15} L{X(0)+i},{Y(.84)-s} L{X(0)+i},{Y(.16)+s} Z"
    l, r = X(.095), X(.905); u = w                       # opening
    ys = Y(.16) + u*.20                                    # springing line of the arch
    yb = Y(.80)
    arch = (f"M{l},{yb} L{l},{ys} "
            f"C{l},{ys-u*.115} {X(.20)},{ys-u*.165} {X(.292)},{ys-u*.108} "      # left lobe
            f"C{X(.285)},{ys-u*.225} {X(.40)},{ys-u*.300} {X(.5)},{ys-u*.352} "      # middle lobe, pointed
            f"C{X(.60)},{ys-u*.300} {X(.715)},{ys-u*.225} {X(.708)},{ys-u*.108} "
            f"C{X(.80)},{ys-u*.165} {r},{ys-u*.115} {r},{ys} L{r},{yb} Q{X(.5)},{yb+u*.15} {l},{yb} Z")
    def star(cx, cy, a, b): return f"M{cx},{cy-b} Q{cx},{cy} {cx+a},{cy} Q{cx},{cy} {cx},{cy+b} Q{cx},{cy} {cx-a},{cy} Q{cx},{cy} {cx},{cy-b} Z"
    def dia(cx, cy, a, b): return f"M{cx},{cy-b} L{cx+a},{cy} L{cx},{cy+b} L{cx-a},{cy} Z"
    sw = w/450
    ry = yb + u*.035                                       # ribbon
    rib = (f"M{X(.05)},{ry-u*.045} Q{X(.5)},{ry+u*.115} {X(.95)},{ry-u*.045} L{X(.95)},{ry+u*.085} Q{X(.5)},{ry+u*.245} {X(.05)},{ry+u*.085} Z")
    tail = lambda s: f"M{X(.5+s*.45)},{ry-u*.045} L{X(.5+s*.53)},{ry-u*.085} L{X(.5+s*.505)},{ry-u*.01} L{X(.5+s*.53)},{ry+u*.05} L{X(.5+s*.45)},{ry+u*.085} Z"
    leaf = lambda s: (f"M{X(.5+s*.05)},{Y(.055)+u*.03} Q{X(.5+s*.20)},{Y(.068)+u*.02} {X(.5+s*.36)},{Y(.16)-u*.045}")
    gy = Y(1) - u*.175
    return W, H, f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs>
<linearGradient id="g" x1="0" y1="0" x2=".35" y2="1"><stop offset="0" stop-color="{c['hi']}"/><stop offset=".5" stop-color="{c['mid']}"/><stop offset="1" stop-color="{c['lo']}"/></linearGradient>
<linearGradient id="b" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="{c['rib2']}"/><stop offset=".22" stop-color="{c['rib']}"/><stop offset=".78" stop-color="{c['rib']}"/><stop offset="1" stop-color="{c['rib2']}"/></linearGradient>
<filter id="s" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="{7*sw}"/></filter>
<clipPath id="o"><path d="{arch}"/></clipPath></defs>
<path d="{hexa(2*sw)} {arch}" fill="url(#g)" fill-rule="evenodd"/>
<g clip-path="url(#o)"><path d="{arch}" fill="none" stroke="#05061a" stroke-opacity=".75" stroke-width="{20*sw}" filter="url(#s)"/></g>
<path d="{hexa(9*sw)}" fill="none" stroke="{c['carve']}" stroke-opacity=".75" stroke-width="{2.2*sw}"/>
<path d="{hexa(13*sw)}" fill="none" stroke="{c['line']}" stroke-opacity=".7" stroke-width="{2*sw}"/>
<path d="{arch}" fill="none" stroke="{c['edge']}" stroke-opacity=".9" stroke-width="{5*sw}"/>
<path d="{arch}" fill="none" stroke="{c['carve']}" stroke-width="{1.8*sw}"/>
<g fill="none" stroke="{c['line']}" stroke-width="{2.6*sw}" stroke-linecap="round" stroke-opacity=".85"><path d="{leaf(1)}"/><path d="{leaf(-1)}"/></g>
<path d="{dia(X(.5), Y(.068)+u*.0, u*.05, u*.07)}" fill="none" stroke="{c['line']}" stroke-width="{2.6*sw}"/>
<path d="{star(X(.5), Y(.068), u*.034, u*.052)}" fill="{c['edge']}"/>
<path d="{tail(1)} {tail(-1)}" fill="{c['rib2']}" stroke="{c['line']}" stroke-width="{1.6*sw}"/>
<path d="{rib}" fill="#05061a" fill-opacity=".4" transform="translate(0 {7*sw})" filter="url(#s)"/>
<path d="{rib}" fill="url(#b)" stroke="{c['line']}" stroke-width="{2.2*sw}"/>
<g fill="{c['line']}" fill-opacity=".8"><path d="{star(X(.17), ry+u*.075, u*.028, u*.028)}"/><path d="{star(X(.83), ry+u*.075, u*.028, u*.028)}"/></g>
<path d="{dia(X(.5), gy, u*.045, u*.06)}" fill="none" stroke="{c['line']}" stroke-width="{2.4*sw}"/><path d="{dia(X(.5), gy, u*.018, u*.026)}" fill="{c['edge']}"/>
</svg>'''
for name, c in STY.items():
    for suf, w, h in (("", 312, 750), ("-focused", 450, 990)):
        W, H, svg = frame(w, h, c); p = pathlib.Path("/tmp/selene-frame.svg"); p.write_text(svg)
        subprocess.run(["rsvg-convert", "-w", str(W), "-h", str(H), "-o", str(OUT / f"frame{suf}.png"), str(p)], check=True); p.unlink()
        print(name + suf, W, H)
