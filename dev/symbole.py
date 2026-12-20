#!/usr/bin/env python3
"""Zeichnet Logo, Schriftzug und Programm-Symbole: docs/logo/, orchard/bilder/, menue/symbole/. Alles selbst gezeichnet."""
import math
import os

WURZEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
GRUEN = "#57c27e"
BLATT = "M66 40C66 20 82 8 108 8C108 32 92 44 66 40Z"
RING = '<circle cx="58" cy="76" r="36" fill="none" stroke="%s" stroke-width="16"/>'


def schreibe(pfad, box, inhalt, masse=""):
    ziel = os.path.join(WURZEL, pfad)
    os.makedirs(os.path.dirname(ziel), exist_ok=True)
    with open(ziel, "w") as f:
        f.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="%s"%s>\n%s\n</svg>\n' % (box, masse, inhalt))


# ── Schriftzug: nur Kreise und Stämme, runde Enden ──
def schriftzug(r=36, w=15, luecke=28):
    y, x, p = 76, 22, []

    def kreis(cx):
        return f"M{cx - r:.1f} {y}a{r} {r} 0 1 1 {2 * r} 0a{r} {r} 0 1 1 {-2 * r} 0"

    for b in "orchard":
        if b in "oad":
            p.append(kreis(x + r))
            if b != "o":
                p.append(f"M{x + 2 * r:.1f} {y - r * (2 if b == 'd' else 1)}V{y + r}")
            x += 2 * r
        elif b == "r":
            p.append(f"M{x:.1f} {y + r}V{y - r}M{x:.1f} {y}a{r} {r} 0 0 1 {r * .86:.1f} {-r * .97:.1f}")
            x += r * .8
        elif b == "c":
            d = r * math.cos(math.radians(45))
            p.append(f"M{x + r + d:.1f} {y - d:.1f}A{r} {r} 0 1 0 {x + r + d:.1f} {y + d:.1f}")
            x += r + d
        else:
            h = r * .86
            p.append(f"M{x:.1f} {y + r}V{y - 2 * r}M{x:.1f} {y - r + h:.1f}a{h:.1f} {h:.1f} 0 0 1 {2 * h:.1f} 0V{y + r}")
            x += 2 * h
        x += luecke
    return "".join(p), x - luecke + 14


pfad, breite = schriftzug()
for name, farbe in (("hell", "#f6f6f8"), ("dunkel", "#17181c")):
    schreibe(f"docs/logo/logo-{name}.svg", "8 0 120 128", RING % farbe + f'<path d="{BLATT}" fill="{GRUEN}"/>')
    schreibe(f"docs/logo/schriftzug-{name}.svg", f"0 -6 {breite:.0f} 136",
             f'<path d="{pfad}" fill="none" stroke="{farbe}" stroke-width="15" stroke-linecap="round" stroke-linejoin="round"/><path d="{BLATT}" fill="{GRUEN}"/>')

# ── Programm-Symbole ──
W = "#ffffff"


def strich(d, b=8, f=W, o=1):
    return f'<path d="{d}" fill="none" stroke="{f}" stroke-width="{b}" stroke-linecap="round" stroke-linejoin="round" stroke-opacity="{o}"/>'


def form(d, f=W, o=1):
    return f'<path d="{d}" fill="{f}" fill-opacity="{o}"/>'


def kasten(x, y, b, h, r, f=W, o=1):
    return f'<rect x="{x}" y="{y}" width="{b}" height="{h}" rx="{r}" fill="{f}" fill-opacity="{o}"/>'


def punkt(x, y, r, f=W, o=1):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" fill-opacity="{o}"/>'


def zahnrad(cx, cy, r, n=8):
    p = []
    for i in range(n):
        for a, q in ((-.30, r), (-.17, r * 1.27), (.17, r * 1.27), (.30, r)):
            t = 2 * math.pi * i / n + a * 2 * math.pi / n * 1.35
            p.append(f"{cx + q * math.sin(t):.1f} {cy - q * math.cos(t):.1f}")
    return "M" + "L".join(p) + "Z"


SYMBOLE = {
    "orchard": ("#34373f", "#15161a", RING.replace('r="36"', 'r="25"').replace('cx="58" cy="76"', 'cx="60" cy="72"').replace('"16"', '"11.5"') % "#f6f6f8"
                + '<path d="M65.500 47C65.500 33 77 25 95 25C95 42 84 50 65.500 47Z" fill="#63d28c"/>'),
    "orchard-dateien": ("#63bcff", "#1f6fe5", form("M28 42a9 9 0 0 1 9-9h16a9 9 0 0 1 6.500 2.800l5.500 6.200h26a9 9 0 0 1 9 9v8H28z", W, .62) + kasten(28, 50, 72, 45, 10) + kasten(54, 80, 20, 5, 2.5, "#1f6fe5", .45)),
    "orchard-einstellungen": ("#a3acba", "#4d5564", form(zahnrad(64, 64, 27)) + punkt(64, 64, 25) + punkt(64, 64, 12.5, "#626b7a")),
    "orchard-programme": ("#ffb25e", "#ee5a4a", "".join(kasten(32 + 23.5 * (i % 3), 32 + 23.5 * (i // 3), 17, 17, 6, W, 1 if i != 4 else .62) for i in range(9))),
    "orchard-assistent": ("#b48cff", "#5a3fd8", form("M58 32c3.600 20 12 28.400 32 32-20 3.600-28.400 12-32 32-3.600-20-12-28.400-32-32 20-3.600 28.400-12 32-32z") + form("M91 27c1.500 7.800 4.700 11 12.500 12.500C95.700 41 92.500 44.200 91 52c-1.500-7.800-4.700-11-12.500-12.500C86.300 38 89.500 34.800 91 27z", W, .75)),
    "orchard-infrastruktur": ("#3cd6c0", "#0a8577", "".join(kasten(30, 33 + 23 * i, 68, 18, 7, W, (1, .8, .6)[i]) + punkt(41, 42 + 23 * i, 3.6, "#0a8577") + kasten(72, 40 + 23 * i, 17, 4, 2, "#0a8577", .55) for i in range(3))),
    "orchard-geschaeft": ("#f6c667", "#bf7420", form("M37 30h54v66l-9-6.500-9 6.500-9-6.500-9 6.500-9-6.500-9 6.500z") + kasten(47, 43, 34, 6, 3, "#bf7420", .75) + kasten(47, 56, 22, 6, 3, "#bf7420", .4) + kasten(62, 70, 19, 6, 3, "#bf7420", .75)),
    "orchard-terminal": ("#454a57", "#17181d", strich("M36 45l19 19-19 19", 9.5) + strich("M65 84h27", 9.5, "#63d28c")),
    "orchard-fotos": ("#ff9d6c", "#7a4fe0", kasten(28, 33, 72, 62, 13) + punkt(47, 51, 7, "#ffa24d") + '<path d="M34 84l17-19 11 12 15-20 17 23v2a7 7 0 0 1-7 7H41a7 7 0 0 1-7-5z" fill="#7a4fe0"/>' + form("M34 84l17-19 11 12 4 6-9 6H41a7 7 0 0 1-7-5z", "#a98bf0")),
    "orchard-musik": ("#ff7a90", "#e0274f", strich("M52 84V41l38-9v43", 8) + form("M48 43.500l46-11v13l-46 11z") + punkt(43.5, 85, 12) + punkt(81.5, 76, 12)),
    "orchard-notizen": ("#ffe07a", "#f2b01e", kasten(31, 28, 66, 72, 12) + kasten(43, 43, 42, 6, 3, "#b98206", .75) + kasten(43, 57, 42, 6, 3, "#b98206", .38) + kasten(43, 71, 25, 6, 3, "#b98206", .38)),
    "orchard-rechner": ("#6b7280", "#272b33", kasten(34, 28, 60, 20, 8, W, .92) + "".join(punkt(43 + 21 * (i % 3), 62 + 15.5 * (i // 3), 6.2, "#ffa033" if i % 3 == 2 else W, 1 if i % 3 == 2 else .88) for i in range(9) if i < 9)),
    "orchard-monitor": ("#5be08f", "#128a52", strich("M26 66h16l9-25 15 48 11-35 6 12h19", 8.5)),
    "orchard-laden": ("#5aa9ff", "#4a3fe0", form("M36 48h56l5 42a9 9 0 0 1-9 10H40a9 9 0 0 1-9-10z") + strich("M49 56V43a15 15 0 0 1 30 0v13", 7.5, W, .8) + strich("M64 64v21m-9.500-9l9.500 9.500 9.500-9.500", 6.5, "#4a3fe0")),
}
for name, (oben, unten, zeichen) in SYMBOLE.items():
    schreibe(f"menue/symbole/{name}.svg", "0 0 128 128", "\n".join((
        f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{oben}"/><stop offset="1" stop-color="{unten}"/></linearGradient>'
        '<linearGradient id="k" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".55"/><stop offset=".45" stop-color="#fff" stop-opacity=".08"/><stop offset="1" stop-color="#fff" stop-opacity=".16"/></linearGradient></defs>',
        '<rect x="8" y="8" width="112" height="112" rx="31" fill="url(#g)"/>',
        '<rect x="9" y="9" width="110" height="110" rx="30" fill="none" stroke="url(#k)" stroke-width="2"/>', zeichen)))
