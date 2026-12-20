#!/usr/bin/env python3
"""Zeichnet die runden Flächen des GRUB-Aussehens neu (nur nötig, wenn sich Farbe oder Rundung ändern).

GRUB setzt eine Fläche aus neun Teilen zusammen: vier Ecken, vier Kanten, Mitte.
Aufruf: python3 start/grub/formen.py
"""
import math
import os
import struct
import zlib

HIER = os.path.dirname(os.path.abspath(__file__))
FLAECHEN = {
    # name: (Rundung, Farbe, Deckkraft)
    "flaeche": (20, (0x17, 0x18, 0x1C), 0.66),
    "auswahl": (12, (0xFF, 0xFF, 0xFF), 0.20),
    "ohne": (12, (0xFF, 0xFF, 0xFF), 0),
    "leiste": (3, (0xFF, 0xFF, 0xFF), 0.45),
}


def png(pfad, breite, hoehe, punkt):
    roh = b"".join(b"\0" + b"".join(bytes(punkt(x, y)) for x in range(breite)) for y in range(hoehe))

    def stueck(art, daten):
        return struct.pack(">I", len(daten)) + art + daten + struct.pack(">I", zlib.crc32(art + daten))

    with open(pfad, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(stueck(b"IHDR", struct.pack(">IIBBBBB", breite, hoehe, 8, 6, 0, 0, 0)))
        f.write(stueck(b"IDAT", zlib.compress(roh, 9)))
        f.write(stueck(b"IEND", b""))


for name, (r, farbe, deckung) in FLAECHEN.items():
    voll = round(255 * deckung)
    for teil in ("nw", "n", "ne", "w", "c", "e", "sw", "s", "se"):
        b = r if teil in ("nw", "w", "sw", "ne", "e", "se") else 8
        h = r if teil in ("nw", "n", "ne", "sw", "s", "se") else 8

        def punkt(x, y, teil=teil):
            if len(teil) == 1:
                return (*farbe, voll)
            mx = r if teil[1] == "w" else 0
            my = r if teil[0] == "n" else 0
            abstand = math.hypot(x + 0.5 - mx, y + 0.5 - my)
            return (*farbe, round(voll * min(1, max(0, r + 0.5 - abstand))))

        png(os.path.join(HIER, f"{name}_{teil}.png"), b, h, punkt)
