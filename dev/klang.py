#!/usr/bin/env python3
"""Erzeugt die Klänge der Oberfläche (orchard/klang/*.wav). Alles gerechnet, nichts aufgenommen."""
import math
import os
import struct
import wave

RATE = 48000
ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "orchard", "klang")


def ton(dauer, teile, abfall, anstieg=0.002):
    """teile: (Beginn s, Frequenz Hz, Stärke, Endfrequenz)"""
    werte = []
    for i in range(int(dauer * RATE)):
        t, s = i / RATE, 0.0
        for start, f0, staerke, f1 in teile:
            d = t - start
            if d < 0:
                continue
            huelle = min(1.0, d / anstieg) * math.exp(-d * abfall)
            f = f1 + (f0 - f1) * math.exp(-d * 60)
            s += staerke * huelle * (math.sin(2 * math.pi * f * d) + 0.18 * math.sin(4 * math.pi * f * d))
        werte.append(s * min(1.0, (dauer - t) / 0.01))
    return werte


KLAENGE = {
    "klick": ton(0.05, [(0, 2100, 0.5, 1300)], 130, 0.0008),
    "an": ton(0.16, [(0, 880, 0.35, 880), (0.045, 1320, 0.4, 1320)], 34),
    "aus": ton(0.16, [(0, 1320, 0.35, 1320), (0.045, 880, 0.4, 880)], 34),
    "regler": ton(0.06, [(0, 1250, 0.45, 1100)], 90),
    "mitteilung": ton(0.7, [(0, 1046.5, 0.32, 1046.5), (0.1, 1568, 0.3, 1568)], 8),
    "fehler": ton(0.32, [(0, 330, 0.45, 300), (0.11, 262, 0.45, 240)], 17),
    "entsperrt": ton(0.5, [(0, 784, 0.26, 784), (0.07, 988, 0.26, 988), (0.14, 1318.5, 0.3, 1318.5)], 11),
}

os.makedirs(ZIEL, exist_ok=True)
for name, werte in KLAENGE.items():
    with wave.open(os.path.join(ZIEL, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 30000)) for v in werte))
