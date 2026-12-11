#!/usr/bin/env python3
"""build-sounds.py - Selene's UI chimes (assets/sounds/). Pure stdlib (wave + math):
tiny celestial bell tones, deliberately quiet (peak ≈ −18 dBFS) so they sit under
the music rather than over it. Gated at runtime by Config.uiSounds (opt-in).

  summon.wav   rising bell pair E5→B5 (disc opens)
  eclipse.wav  falling bell pair B5→E5 (disc closes)
  toast.wav    single bell tick (notification arrives)
  unlock.wav   two-note flourish (PAM success)
  tick.wav     tiny blip (volume adjust - fired rate-limited while dragging)

User overrides: drop same-named WAVs in ~/.config/selene/sounds/ - they win over
these bundled ones (see Sounds.qml).

Run once: python3 scripts/build-sounds.py
"""
import math
import struct
import wave
from pathlib import Path

SR = 48000
PEAK = 0.125                      # ≈ −18 dBFS
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
OUT.mkdir(parents=True, exist_ok=True)


def render(name, dur, voice):
    """voice(t 0..dur) → sample −1..1 (pre-envelope); writes 16-bit mono."""
    n = int(SR * dur)
    frames = bytearray()
    for i in range(n):
        t = i / SR
        # 4 ms linear attack to avoid clicks; the voice supplies its own decay
        att = min(1.0, t / 0.004)
        s = max(-1.0, min(1.0, voice(t) * att * PEAK))
        frames += struct.pack("<h", int(s * 32767))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(frames))
    print(f"{name}.wav: {dur*1000:.0f} ms")


def bell(t, f, decay):
    """small struck-crystal voice: fundamental + 2.76× partial, exp decay."""
    e = math.exp(-t / decay)
    return e * (math.sin(2 * math.pi * f * t)
                + 0.35 * math.sin(2 * math.pi * f * 2.76 * t) * math.exp(-t / (decay * 0.4)))


def summon(t):
    # rising bell pair (E5 → B5) - same struck-crystal family as toast/unlock,
    # replacing the old sine glide that read as a "swoosh" against the bells
    a = bell(t, 659.3, 0.09)
    b = bell(t - 0.09, 987.8, 0.14) if t > 0.09 else 0.0
    return a * 0.8 + b


def eclipse(t):
    # falling bell pair (B5 → E5), slightly shorter - the disc settling shut
    a = bell(t, 987.8, 0.07)
    b = bell(t - 0.08, 659.3, 0.12) if t > 0.08 else 0.0
    return a * 0.8 + b


def toast(t):
    return bell(t, 1318.5, 0.07)          # E6 tick


def unlock(t):
    # E5 then B5, the second note blooming as the first fades
    a = bell(t, 659.3, 0.10)
    b = bell(t - 0.14, 987.8, 0.16) if t > 0.14 else 0.0
    return a * 0.8 + b


def tick(t):
    # short woody blip - quieter than the bells since it fires repeatedly
    return 0.6 * bell(t, 880, 0.025)


render("summon", 0.50, summon)
render("eclipse", 0.45, eclipse)
render("toast", 0.26, toast)
render("unlock", 0.50, unlock)
render("tick", 0.08, tick)
