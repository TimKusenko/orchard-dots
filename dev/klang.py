#!/usr/bin/env python3
"""Erzeugt die Klänge der Oberfläche (orchard/klang/<art>/*.wav). Alles gerechnet, nichts aufgenommen.

Jeder Ton ist ein angeschlagener Körper: mehrere Teiltöne, die verschieden schnell verklingen, dazu ein
leiser, kurzer Nachhall. Höhen sind gedämpft, der Anfang ist weich, kein Klang beginnt oder endet mit Knacken."""
import math
import os
import struct
import wave

RATE = 44100
ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "orchard", "klang")

# (Vielfaches der Tonhöhe, Stärke, Abklingen gegenüber dem Grundton)
ARTEN = {
    "holz": dict(teile=((1, 1, 1), (3.93, .20, 3.2), (9.2, .05, 7)), anstieg=.0022, hall=.10, lage=1.0, kuerze=1.15),
    "glas": dict(teile=((1, 1, 1), (2.0, .22, 1.5), (2.76, .16, 2.1), (5.4, .06, 3.6)), anstieg=.0030, hall=.20, lage=1.5, kuerze=.8),
    "weich": dict(teile=((1, 1, 1), (2.0, .10, 1.8)), anstieg=.0085, hall=.16, lage=.75, kuerze=.95),
}
# Je Klang: (Beginn s, Ton Hz, Stärke, Abklingen 1/s)
C5, D5, E5, G5, A5, C6, E6 = 523.25, 587.33, 659.25, 783.99, 880, 1046.5, 1318.5
KLAENGE = {
    "klick": [(0, A5, .34, 105)],
    "an": [(0, G5, .30, 48), (.050, C6, .34, 40)],
    "aus": [(0, C6, .28, 52), (.050, G5, .30, 44)],
    "regler": [(0, E5, .22, 120)],
    "mitteilung": [(0, E5, .34, 11), (.095, A5, .34, 9), (.19, C6, .16, 9)],
    "fehler": [(0, D5 / 2, .50, 17), (.13, 246.94, .50, 14)],
    "entsperrt": [(0, C5, .26, 14), (.060, E5, .26, 13), (.120, G5, .28, 10), (.18, C6, .20, 9)],
    "sperren": [(0, G5, .26, 18), (.075, C5, .32, 13)],
    "laden": [(0, C5, .28, 12), (.085, G5, .32, 9)],
    "foto": [(0, E6, .22, 130), (.055, A5, .30, 80)],
}


def klang(noten, art):
    a = ARTEN[art]
    dauer = max(s + 5.2 / (d * a["kuerze"]) for s, _, _, d in noten) + (.16 if a["hall"] else 0)
    n = int(dauer * RATE)
    w = [0.0] * n
    for start, hz, staerke, abfall in noten:
        s0 = int(start * RATE)
        for mal, st, schnell in a["teile"]:
            f = hz * a["lage"] * mal
            if f > 9000:
                continue
            k, d = 2 * math.pi * f / RATE, abfall * a["kuerze"] * schnell / RATE
            for i in range(n - s0):
                h = math.exp(-d * i)
                if h < 1e-4:
                    break
                an = min(1.0, i / (a["anstieg"] * RATE))
                w[s0 + i] += staerke * st * h * (.5 - .5 * math.cos(math.pi * an)) * math.sin(k * i)
    # Nachhall: ein paar frühe, gedämpfte Wiederholungen
    trocken = w[:]
    for ms, g in ((23, .9), (37, .7), (53, .5), (79, .32), (113, .18)):
        v, tief = int(ms * RATE / 1000), 0.0
        for i in range(n - v):
            tief += .35 * (trocken[i] - tief)
            w[i + v] += a["hall"] * g * tief
    aus = int(.012 * RATE)
    for i in range(aus):
        w[n - 1 - i] *= i / aus
    return w


for art in ARTEN:
    os.makedirs(os.path.join(ZIEL, art), exist_ok=True)
    for name, noten in KLAENGE.items():
        werte = klang(noten, art)
        with wave.open(os.path.join(ZIEL, art, name + ".wav"), "wb") as d:
            d.setnchannels(1)
            d.setsampwidth(2)
            d.setframerate(RATE)
            d.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 30000)) for v in werte))
