#!/usr/bin/env python3
"""Rastert die Landflächen (Natural Earth 110m, gemeinfrei) zu einer Punktkarte für die Weltzeit der Uhr.

Aufruf: python3 dev/weltkarte.py <ne_110m_land.geojson>
Schreibt orchard/apps/uhr/weltkarte.js: je Zeile (Breite 84° N … 60° S) ein Text aus 0/1, Spalten 180° W … 180° O.
"""
import json
import sys
from pathlib import Path

SCHRITT = 2.0  # Grad je Punkt
NORD, SUED = 84, -60


def innen(x, y, ring):
    drin = False
    j = len(ring) - 1
    for i in range(len(ring)):
        xi, yi = ring[i][:2]
        xj, yj = ring[j][:2]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            drin = not drin
        j = i
    return drin


def main():
    daten = json.loads(Path(sys.argv[1]).read_text())
    polygone = []
    for f in daten["features"]:
        g = f["geometry"]
        teile = g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]
        polygone.extend(teile)
    zeilen = []
    y = NORD - SCHRITT / 2
    while y > SUED:
        z = ""
        x = -180 + SCHRITT / 2
        while x < 180:
            land = any(innen(x, y, p[0]) and not any(innen(x, y, loch) for loch in p[1:]) for p in polygone)
            z += "1" if land else "0"
            x += SCHRITT
        zeilen.append(z)
        y -= SCHRITT
    ziel = Path(__file__).resolve().parent.parent / "orchard/apps/uhr/weltkarte.js"
    ziel.write_text(".pragma library\n// Erzeugt von dev/weltkarte.py aus Natural Earth 110m (gemeinfrei). Nicht von Hand ändern.\n"
                    f"var schritt = {SCHRITT};\nvar nord = {NORD};\nvar zeilen = [\n" + ",\n".join(f'    "{z}"' for z in zeilen) + "\n];\n")
    print(ziel, len(zeilen), "Zeilen")


if __name__ == "__main__":
    main()
