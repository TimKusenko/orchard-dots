#!/usr/bin/env python3
"""Erzeugt die Klänge für Wecker und Timer: orchard/klang/wecker/*.wav. Alles selbst berechnet, keine Aufnahmen."""
import math
import os
import struct
import wave

RATE = 22050
ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "orchard", "klang", "wecker")


def ton(f, dauer, teile=((1, 1),), abkling=3.0, einsatz=0.004):
    n = int(RATE * dauer)
    aus = []
    for i in range(n):
        t = i / RATE
        h = min(1, t / einsatz) * math.exp(-abkling * t)
        aus.append(h * sum(a * math.sin(2 * math.pi * f * k * t) for k, a in teile))
    return aus


def misch(laenge, stuecke):
    spur = [0.0] * int(RATE * laenge)
    for start, s in stuecke:
        o = int(RATE * start)
        for i, v in enumerate(s):
            if o + i < len(spur):
                spur[o + i] += v
    m = max(abs(v) for v in spur) or 1
    return [v / m * 0.8 for v in spur]


def schreibe(name, spur):
    os.makedirs(ZIEL, exist_ok=True)
    with wave.open(os.path.join(ZIEL, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(v * 32767)) for v in spur))


holz = ((1, 1), (4, 0.25), (10, 0.06))  # Marimba-artig
noten = [523.25, 659.25, 783.99, 1046.5]
schreibe("sanft", misch(2.4, [(i * 0.22, ton(f, 1.2, holz, 4.5)) for i, f in enumerate(noten)] + [(1.0, ton(783.99, 1.2, holz, 4.5))]))
glocke = ((1, 1), (2.76, 0.45), (5.4, 0.22), (8.93, 0.1))
schreibe("glocke", misch(2.6, [(0, ton(880, 2.4, glocke, 1.6)), (0.9, ton(659.25, 1.7, glocke, 1.8))]))
schreibe("puls", misch(1.6, [(i * 0.16, ton(1318.5, 0.12, ((1, 1), (2, 0.2)), 18)) for i in range(4)]))
