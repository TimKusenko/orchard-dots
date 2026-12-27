#!/usr/bin/env python3
"""Zeichnet die Symbole der Einstellungsseiten: orchard/bilder/einstellungen/<seite>.svg. Alles selbst gezeichnet.

Jedes Symbol ist nur das weiße Zeichen auf durchsichtigem Grund, 24er-Raster. Die farbige Fläche
dahinter malt die Oberfläche (SeitenSymbol.qml): je Seite eine eigene Farbe oder überall der Akzent.
Nur Striche, Kreise und Rechtecke, die Qt ohne Filter zeichnet.
"""
import os

WURZEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ZIEL = os.path.join(WURZEL, "orchard", "bilder", "einstellungen")
W = "#ffffff"


def s(d):
    """Strich (Umriss)."""
    return f'<path d="{d}"/>'


def v(d, o=1):
    """Fläche."""
    return f'<path d="{d}" fill="{W}" stroke="none"' + (f' fill-opacity="{o}"' if o != 1 else "") + "/>"


def k(x, y, b, h, r, voll=False, o=1):
    f = f' fill="{W}" stroke="none"' if voll else ""
    return f'<rect x="{x}" y="{y}" width="{b}" height="{h}" rx="{r}"{f}' + (f' fill-opacity="{o}"' if o != 1 else "") + "/>"


def p(x, y, r, voll=True):
    return f'<circle cx="{x}" cy="{y}" r="{r}"' + (f' fill="{W}" stroke="none"' if voll else "") + "/>"


SYMBOLE = {
    # Optik
    "aussehen": s("M12 3.2a8.8 8.8 0 1 0 0 17.6c1.2 0 1.9-.8 1.9-1.7 0-.5-.2-.9-.5-1.2a1.7 1.7 0 0 1 1.2-2.9h1.6a4.6 4.6 0 0 0 4.6-4.6c0-4-4-7.2-8.8-7.2Z")
    + p(7.6, 11.6, 1.35) + p(9.6, 7.6, 1.35) + p(14.4, 7.6, 1.35) + p(17, 11.2, 1.35),
    "schrift": s("M3.5 18.5 8.3 5.5h.9l4.8 13M5.3 14h7") + p(17.6, 15.3, 2.7, False) + s("M20.3 12.2v6.3"),
    "glas": k(3.5, 3.5, 11.5, 11.5, 3.2) + k(9, 9, 11.5, 11.5, 3.2, True, .45) + k(9, 9, 11.5, 11.5, 3.2),
    "bild": k(3, 5, 18, 14, 3) + s("M3.6 16.6l4.9-4.9 4 4 2.4-2.4 5.4 5.3") + p(15.6, 9.4, 1.7),
    "bewegung": p(16, 12, 3.6) + s("M3.5 8.8h6.2M2.8 12h6.4M3.5 15.2h6.2"),
    "symbole": p(7.5, 7.5, 3.3, False) + k(13.2, 4.2, 6.6, 6.6, 1.6) + s("M7.5 13.6l3.6 6.2H3.9Z") + s("M16.5 13.4v6.6M13.2 16.7h6.6"),
    # Oberfläche
    "leiste": k(3, 4.5, 18, 15, 3) + v("M3 9V7.5a3 3 0 0 1 3-3h12a3 3 0 0 1 3 3V9Z"),
    "uebersicht": k(3.5, 3.5, 7.5, 9.2, 2) + k(13, 3.5, 7.5, 5.6, 2) + k(13, 11.1, 7.5, 9.4, 2) + k(3.5, 14.7, 7.5, 5.8, 2),
    "raender": k(4, 4.5, 16, 15, 3) + k(5.6, 8, 1.8, 8, .9, True) + k(16.6, 8, 1.8, 8, .9, True),
    "schnellzugriff": k(3, 4.5, 18, 6.6, 3.3) + p(17.7, 7.8, 1.9) + k(3, 12.9, 18, 6.6, 3.3) + p(6.3, 16.2, 1.9, False),
    "dock": k(3, 4, 18, 16, 3) + k(6.4, 15, 11.2, 2.8, 1.4, True),
    "suche": p(10.5, 10.5, 6.2, False) + s("M15.2 15.2l5.3 5.3"),
    "widgets": k(3.5, 3.5, 7.5, 7.5, 2) + k(13, 3.5, 7.5, 7.5, 3.75) + k(3.5, 13, 7.5, 7.5, 2) + k(13, 13, 7.5, 7.5, 2, True),
    "mitteilungen": s("M6 16.4V11a6 6 0 0 1 12 0v5.4l1.6 1.6H4.4Z") + s("M10 20.6a2.1 2.1 0 0 0 4 0"),
    # Programme
    "assistent": v("M11 2.6c.7 4.5 3 6.8 7.5 7.5-4.5.7-6.8 3-7.5 7.5-.7-4.5-3-6.8-7.5-7.5 4.5-.7 6.8-3 7.5-7.5Z")
    + v("M18.6 15.2c.3 1.8 1.3 2.8 3 3.1-1.7.3-2.7 1.3-3 3.1-.3-1.8-1.3-2.8-3-3.1 1.7-.3 2.7-1.3 3-3.1Z"),
    "programme": "".join(p(x, y, 1.75) for y in (6, 12, 18) for x in (6, 12, 18)),
    "dateien": s("M3 7.5A2.5 2.5 0 0 1 5.5 5h3.6l2 2.2h7.4A2.5 2.5 0 0 1 21 9.7v7.8a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 17.5Z") + s("M3 10.2h18"),
    "passwoerter": p(8.2, 12, 4.4, False) + s("M12.6 12h8.4M18.4 12v3.2M15.6 12v2.4") + p(8.2, 12, 1.3),
    "musik": s("M9 17.4V5.6l10.2-2.1v11.9") + p(6.8, 17.4, 2.4) + p(17, 15.4, 2.4),
    "vorschau": s("M14 3.5H7.5A2 2 0 0 0 5.5 5.5v13a2 2 0 0 0 2 2h9a2 2 0 0 0 2-2V8Z") + s("M14 3.5V8h4.5") + p(11.6, 13.4, 2.6, False) + s("M13.5 15.3l2.3 2.3"),
    "aufnahme": s("M4 8.5V6a2 2 0 0 1 2-2h2.5M15.5 4H18a2 2 0 0 1 2 2v2.5M20 15.5V18a2 2 0 0 1-2 2h-2.5M8.5 20H6a2 2 0 0 1-2-2v-2.5") + p(12, 12, 2.8),
    "video": k(3, 5.5, 18, 13, 3) + v("M10.2 9.2v5.6l4.6-2.8Z"),
    "kamera": s("M3.5 8.6a2 2 0 0 1 2-2h2.3l1.5-2.1h5.4l1.5 2.1h2.3a2 2 0 0 1 2 2v8.9a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2Z") + p(12, 12.8, 3.4, False),
    "kalender": k(3.5, 5, 17, 15.5, 3) + s("M3.5 9.6h17M8 3v3.6M16 3v3.6") + p(12, 14.6, 1.9),
    "alltag": k(4.5, 3.5, 15, 17, 3.5) + s("M7.5 11h2.4l1.3-2.6 2 5.2 1.4-3.2 1 1h1.9M8 16.4h8"),
    "uhr": p(12, 13, 7.8, False) + s("M12 9.2V13l2.6 1.7M5.2 4.6 3 6.6M18.8 4.6 21 6.6"),
    "terminal": k(3, 4.5, 18, 15, 3) + s("M7 9.6l3.1 2.6L7 14.8M12.6 15.2h4.6"),
    "geschaeft": s("M4 9.2l1.6-4.6h12.8L20 9.2") + s("M4 9.2a2.67 2.67 0 0 0 5.33 0 2.67 2.67 0 0 0 5.34 0 2.67 2.67 0 0 0 5.33 0")
    + s("M5.6 12.4v7.1h12.8v-7.1M10.1 19.5v-4.3h3.8v4.3"),
    "infrastruktur": k(4, 4, 16, 6.6, 2) + k(4, 13.4, 16, 6.6, 2) + p(7.6, 7.3, 1.1) + p(7.6, 16.7, 1.1) + s("M11 7.3h5.6M11 16.7h5.6"),
    # Verbindungen
    "wlan": s("M3.8 9.4a11.6 11.6 0 0 1 16.4 0M6.7 12.5a7.5 7.5 0 0 1 10.6 0M9.6 15.6a3.4 3.4 0 0 1 4.8 0") + p(12, 18.7, 1.5),
    "bluetooth": s("M7 7.6l10 8.8-5 4.4V3.2l5 4.4-10 8.8"),
    "vpn": k(5.5, 10.6, 13, 9.4, 2.4) + s("M8.4 10.6V8.2a3.6 3.6 0 0 1 7.2 0v2.4") + s("M9.4 15.3h5.2M12 12.7v5.2"),
    # System
    "aktualisierung": s("M12 3.6v9.6M8 9.4l4 4 4-4") + s("M4.5 14.6v2.4A2.5 2.5 0 0 0 7 19.5h10a2.5 2.5 0 0 0 2.5-2.5v-2.4"),
    "fenster": k(3, 4, 12, 10, 2.5) + k(9, 10, 12, 10, 2.5, True) + k(9, 10, 12, 10, 2.5),
    "bildschirm": k(3, 4, 18, 12.4, 2.6) + s("M8.8 20h6.4M12 16.4V20"),
    "klang": s("M4 9.4h3.3l4.3-4v13.2l-4.3-4H4Z") + s("M15.1 9a4.2 4.2 0 0 1 0 6M17.9 6.4a8 8 0 0 1 0 11.2"),
    "sperre": k(5, 10.4, 14, 10, 2.6) + s("M8 10.4V8a4 4 0 0 1 8 0v2.4") + p(12, 15.4, 1.5),
    "anmeldung": k(3.5, 3.5, 17, 17, 4.5) + p(12, 10, 2.9, False) + s("M7.2 17.6a5.4 4.4 0 0 1 9.6 0"),
    "tasten": k(2.5, 6, 19, 12, 2.6) + "".join(p(x, y, .95) for y in (9.6, 12.4) for x in (6.2, 9.4, 12.6, 15.8)) + p(18.6, 9.6, .95) + s("M8.2 15.4h7.6"),
    "maus": k(6.8, 3, 10.4, 18, 5.2) + s("M12 6.8v3.4"),
    "datumzeit": p(12, 12, 8.6, False) + s("M12 7.4V12l3.1 2"),
    "benutzer": p(12, 8.4, 3.9, False) + s("M4.8 20.2a7.2 6.6 0 0 1 14.4 0"),
    "standardapps": k(3.5, 3.5, 17, 17, 4.5) + s("M8 12.3l2.9 2.9 5.2-5.6"),
    "speicher": k(3, 7, 18, 10, 2.6) + p(16.6, 12, 1.15) + s("M6.6 12h5.4"),
    "datenschutz": s("M12 3.2l7 2.9v5.6c0 4.4-3 8-7 9.3-4-1.3-7-4.9-7-9.3V6.1Z") + s("M9.1 12.1l2.1 2.1 3.8-3.9"),
    "system": s("M14.6 4.4a4.6 4.6 0 0 0-4.3 6.2l-5.8 5.8a1.95 1.95 0 0 0 2.8 2.8l5.8-5.8a4.6 4.6 0 0 0 6.2-4.3l-2.7 2.7-2.6-.6-.6-2.6Z"),
    "ueber": k(4.8, 5, 14.4, 10.2, 1.8) + s("M2.8 18.6h18.4"),
}


def main():
    os.makedirs(ZIEL, exist_ok=True)
    for alt in os.listdir(ZIEL):
        if alt.endswith(".svg") and alt[:-4] not in SYMBOLE:
            os.remove(os.path.join(ZIEL, alt))
    for name, inhalt in sorted(SYMBOLE.items()):
        with open(os.path.join(ZIEL, name + ".svg"), "w") as f:
            f.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">\n'
                    f'<g fill="none" stroke="{W}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{inhalt}</g>\n'
                    "</svg>\n")


if __name__ == "__main__":
    main()
