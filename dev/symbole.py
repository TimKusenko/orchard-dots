#!/usr/bin/env python3
"""Zeichnet Logo, Schriftzug und Programm-Symbole: docs/logo/, orchard/bilder/, menue/symbole/. Alles selbst gezeichnet."""
import math
import os
import re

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
# Jedes Symbol: Grundform (Superellipse, „weiche Ecke“) mit Verlauf, Glanz oben, Tiefe unten,
# feinem Lichtrand; darauf das Zeichen in Ebenen, jede mit eigenem Verlauf und weichem Schatten.
# Nur Mittel, die Qt und GTK gleich zeichnen (Verläufe, Deckkraft, Transform) – keine Filter, Masken, Clips.
W = "#ffffff"


def z(v):
    return f"{v:.2f}".rstrip("0").rstrip(".")


def superellipse(x, y, s, n=5.0, k=48):
    """Geschlossener, glatter Pfad durch k Punkte der Superellipse |u|^n + |v|^n = 1 (Catmull-Rom → Bézier)."""
    r = s / 2
    pt = []
    for i in range(k):
        t = 2 * math.pi * i / k
        c, si = math.cos(t), math.sin(t)
        pt.append((x + r + r * math.copysign(abs(c) ** (2 / n), c), y + r + r * math.copysign(abs(si) ** (2 / n), si)))
    d = f"M{z(pt[0][0])} {z(pt[0][1])}"
    for i in range(k):
        p0, p1, p2, p3 = pt[i - 1], pt[i], pt[(i + 1) % k], pt[(i + 2) % k]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f"C{z(c1[0])} {z(c1[1])} {z(c2[0])} {z(c2[1])} {z(p2[0])} {z(p2[1])}"
    return d + "Z"


FORM = superellipse(8, 8, 112)
RAND = superellipse(9, 9, 110)


class Bau:
    """Sammelt die Verläufe eines Symbols."""

    def __init__(self):
        self.defs, self.n = [], 0

    def _stops(self, stops):
        return "".join(f'<stop offset="{s[0]}" stop-color="{s[1]}"' + (f' stop-opacity="{s[2]}"' if len(s) > 2 else "") + "/>" for s in stops)

    def lin(self, *stops, x1=0, y1=0, x2=0, y2=1):
        self.n += 1
        self.defs.append(f'<linearGradient id="v{self.n}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{self._stops(stops)}</linearGradient>')
        return f"url(#v{self.n})"

    def rad(self, *stops, cx=.5, cy=.5, r=.5):
        self.n += 1
        self.defs.append(f'<radialGradient id="v{self.n}" cx="{cx}" cy="{cy}" r="{r}">{self._stops(stops)}</radialGradient>')
        return f"url(#v{self.n})"

    def weiss(self, ton):
        return self.lin((0, W), (1, ton))


def _o(art, o):
    return f' {art}-opacity="{z(o)}"' if o != 1 else ""


def pfad(d, f, o=1):
    return f'<path d="{d}" fill="{f}"{_o("fill", o)}/>'


def strich(d, f, b=8, o=1):
    return f'<path d="{d}" fill="none" stroke="{f}" stroke-width="{z(b)}" stroke-linecap="round" stroke-linejoin="round"{_o("stroke", o)}/>'


def kasten(x, y, b, h, r, f, o=1, dreh=""):
    t = f' transform="{dreh}"' if dreh else ""
    return f'<rect x="{z(x)}" y="{z(y)}" width="{z(b)}" height="{z(h)}" rx="{z(r)}" fill="{f}"{_o("fill", o)}{t}/>'


def punkt(x, y, r, f, o=1):
    return f'<circle cx="{z(x)}" cy="{z(y)}" r="{z(r)}" fill="{f}"{_o("fill", o)}/>'


def oval(x, y, rx, ry, f, dreh="", o=1):
    t = f' transform="{dreh}"' if dreh else ""
    return f'<ellipse cx="{z(x)}" cy="{z(y)}" rx="{z(rx)}" ry="{z(ry)}" fill="{f}"{_o("fill", o)}{t}/>'


def gruppe(inhalt, dreh):
    return f'<g transform="{dreh}">{inhalt}</g>'


def zahnrad(cx, cy, r, n=8):
    p = []
    for i in range(n):
        for a, q in ((-.30, r), (-.17, r * 1.27), (.17, r * 1.27), (.30, r)):
            t = 2 * math.pi * i / n + a * 2 * math.pi / n * 1.35
            p.append(f"{cx + q * math.sin(t):.1f} {cy - q * math.cos(t):.1f}")
    return "M" + "L".join(p) + "Z"


def schatten(koerper, tief):
    """Weicher Schatten: zwei versetzte, blasse Kopien der Umrisse in der dunklen Farbe des Grundes."""
    s = re.sub(r'(fill|stroke)="(?!none)[^"]*"', rf'\1="{tief}"', koerper)
    s = re.sub(r' (fill|stroke)-opacity="[^"]*"', "", s)
    return f'<g transform="translate(0 4.5)" opacity=".14">{s}</g><g transform="translate(0 1.6)" opacity=".2">{s}</g>'


# Jedes Zeichen ist eine Liste von Ebenen: (Körper mit Schatten, Einzelheiten ohne Schatten).
def z_orchard(b):
    ring = RING.replace('r="36"', 'r="25"').replace('cx="58" cy="76"', 'cx="60" cy="72"').replace('"16"', '"11.5"') % "#f6f6f8"
    return [(ring + '<path d="M65.5 47C65.5 33 77 25 95 25C95 42 84 50 65.5 47Z" fill="#63d28c"/>', "")]


def z_dateien(b):
    hinten = pfad("M26 41a9 9 0 0 1 9-9h16.5a9 9 0 0 1 6.6 2.9L64 41h30a9 9 0 0 1 9 9v6H26z", b.lin((0, "#e4f2ff"), (1, "#a8d1ff")))
    d = "rotate(-5 64 58)"
    blatt = kasten(36, 41, 56, 34, 4, W, dreh=d)
    zeile = kasten(42, 47, 30, 3, 1.5, "#9cc6f5", dreh=d)
    vorne = pfad("M24 60a9 9 0 0 1 9-9h62a9 9 0 0 1 9 9l-2.6 27.5A10 10 0 0 1 91.4 96H36.6a10 10 0 0 1-9.9-8.5z", b.weiss("#d6e9ff"))
    licht = strich("M33 52.6h62", W, 1.4, .9)
    griff = kasten(53, 79, 22, 5, 2.5, "#1868e0", .32)
    return [(hinten, ""), (blatt, zeile), (vorne, licht + griff)]


def z_musik(b):
    w = b.weiss("#ffd9e2")
    koerper = (pfad("M49 42.5l46-11v13.5l-46 11z", w) + kasten(48, 44, 7.5, 43, 3.75, w) + kasten(87.5, 33, 7.5, 43, 3.75, w)
               + oval(42.5, 86, 13.5, 10.5, w, "rotate(-22 42.5 86)") + oval(82, 76, 13.5, 10.5, w, "rotate(-22 82 76)"))
    glanz = oval(37.5, 82.5, 4.5, 2.4, W, "rotate(-22 37.5 82.5)", .75) + oval(77, 72.5, 4.5, 2.4, W, "rotate(-22 77 72.5)", .75)
    return [(koerper, glanz)]


def z_notizen(b):
    hinten = kasten(33, 30, 62, 70, 11, W, .5, "rotate(7 64 65)")
    vorne = kasten(30, 26, 64, 74, 11, b.weiss("#fff3d1"))
    band = pfad("M30 37a11 11 0 0 1 11-11h42a11 11 0 0 1 11 11v6H30z", b.lin((0, "#ffd45a"), (1, "#f6b322")))
    zeilen = "".join(kasten(40, y, w, 4.5, 2.25, "#e2a83a", o) for y, w, o in ((55, 44, .6), (67, 44, .42), (79, 26, .42)))
    stift = gruppe(kasten(70, 75.5, 38, 9, 2, b.lin((0, "#ffad5c"), (1, "#f0661c"))) + kasten(104, 75.5, 6, 9, 2, "#ff8fae")
                   + pfad("M70 75.5l-10 4.5 10 4.5z", "#ffe2bf") + pfad("M63.4 78.5l-3.4 1.5 3.4 1.5z", "#4a3a30"), "rotate(-42 86 80)")
    return [(hinten, ""), (vorne, band + zeilen), (stift, "")]


def z_fotos(b):
    hinten = kasten(30, 30, 64, 56, 8, W, .5, "rotate(-9 62 58)")
    d = "rotate(5 66 67)"
    vorne = kasten(32, 38, 68, 60, 9, b.weiss("#efe9fb"), dreh=d)
    bild = gruppe(kasten(38, 44, 56, 38, 5, b.lin((0, "#8fd1ff"), (1, "#ffd9b8")))
                  + punkt(80, 54, 5.5, "#ffb13b")
                  + pfad("M38 72l13-11 9 7 12-13 22 19v3a5 5 0 0 1-5 5H43a5 5 0 0 1-5-5z", b.lin((0, "#9677f5"), (1, "#5a3fd2"))), d)
    return [(hinten, ""), (vorne, bild)]


def z_rechner(b):
    anzeige = kasten(29, 25, 70, 23, 8, "#07090c", .5) + kasten(53, 31, 18, 3, 1.5, W, .45) + kasten(61, 38, 31, 5, 2.5, W, .95)
    grau, orange = b.lin((0, "#aeb4c0"), (1, "#7d8492")), b.lin((0, "#ffc062"), (1, "#f5820e"))
    tasten = "".join(kasten(29 + 18.3 * s, 55 + 17 * r, 15, 14, 5, orange if s == 3 else grau) for r in range(3) for s in range(4))
    zeichen = strich("M91.4 59v6M88.4 62h6", W, 2.2) + strich("M88.4 79h6", W, 2.2) + strich("M88.4 94.5h6M88.4 97.5h6", W, 2.2)
    return [("", anzeige), (tasten, zeichen)]


def z_monitor(b):
    gitter = "".join(strich(f"M27 {y}h74", W, 1.2, .08) for y in (42, 60, 78, 96))
    linie = "M27 72h11l8-18 10 32 12-47 10 31 8-9h15"
    flaeche = pfad(linie + "V96H27z", b.lin((0, "#4cf09a", .42), (1, "#4cf09a", 0)))
    zug = strich(linie, b.lin((0, "#9cf9c6"), (1, "#28c96f"), x2=1, y2=0), 6.5)
    licht = punkt(101, 61, 12, b.rad((0, "#7cf7b4", .6), (1, "#7cf7b4", 0))) + punkt(101, 61, 4.6, W)
    return [("", gitter + flaeche), (zug, licht)]


def z_laden(b):
    w = b.weiss("#dfe4ff")
    schale = pfad("M27 69h17a5 5 0 0 1 5 5 7 7 0 0 0 7 7h16a7 7 0 0 0 7-7 5 5 0 0 1 5-5h17v18a13 13 0 0 1-13 13H40a13 13 0 0 1-13-13z", w)
    pfeil = kasten(58.5, 25, 11, 37, 5.5, w) + strich("M47 51l17 17 17-17", w, 11)
    return [(schale, ""), (pfeil, "")]


def z_programme(b):
    farben = (("#ff8f85", "#ef4450"), ("#ffc670", "#f28a1c"), ("#ffe57f", "#efbc17"), ("#8ff0a6", "#2dbd60"), ("#82e9e1", "#17a79e"),
              ("#8fc5ff", "#2f7bf0"), ("#aba6ff", "#5a4ee6"), ("#e1a6ff", "#a14ce0"), ("#ffa6d0", "#e4478e"))
    k = "".join(kasten(30 + 24 * (i % 3), 30 + 24 * (i // 3), 20, 20, 6.5, b.lin((0, o), (1, u))) for i, (o, u) in enumerate(farben))
    return [(k, "")]


def z_geschaeft(b):
    zack = "".join(f"l-8 {6 if i % 2 else -6}" for i in range(7))
    beleg = pfad(f"M40 25h44a6 6 0 0 1 6 6v68{zack}V31a6 6 0 0 1 6-6z", b.weiss("#fff1dc"))
    zeilen = "".join(kasten(42, y, w, 5, 2.5, "#d27c22", o) for y, w, o in ((37, 34, .6), (49, 24, .38), (61, 28, .38)))
    muenze = punkt(86, 84, 19, b.lin((0, "#ffe58f"), (1, "#f19c1c")))
    praegung = ('<circle cx="86" cy="84" r="14.5" fill="none" stroke="#fff6cf" stroke-opacity=".75" stroke-width="1.6"/>'
                + strich("M91.1 77.9A8 8 0 1 0 91.1 90.1", "#a4570b", 3.2) + strich("M76.5 81.6h10M76.5 86.6h10", "#a4570b", 2.6))
    return [(beleg, zeilen), (muenze, praegung)]


def z_infrastruktur(b):
    ebenen = []
    for i, led in enumerate(("#34d17a", "#34d17a", "#ffb21f")):
        y = 29 + 24 * i
        schlitze = "".join(kasten(73 + 5.5 * k, y + 6, 2.4, 9, 1.2, "#0a8274", .38) for k in range(4))
        ebenen.append((kasten(27, y, 74, 21, 7.5, b.weiss("#d8f4ef")), punkt(39, y + 10.5, 3.6, led) + punkt(38.2, y + 9.6, 1.2, W, .8) + schlitze))
    return ebenen


def z_assistent(b):
    schein = punkt(62, 66, 44, b.rad((0, W, .3), (.6, W, .07), (1, W, 0)))
    gross = pfad("M58 31c3.7 20.5 12.2 29 32.5 32.5-20.3 3.7-28.8 12.2-32.5 32.5-3.7-20.3-12.2-28.8-32.5-32.5 20.3-3.5 28.8-12 32.5-32.5z", b.weiss("#ded2ff"))
    klein = pfad("M92 25c1.6 8.4 5 11.8 13.4 13.4-8.4 1.6-11.8 5-13.4 13.4-1.6-8.4-5-11.8-13.4-13.4 8.4-1.6 11.8-5 13.4-13.4z", b.weiss("#e6ddff"))
    return [("", schein), (gross + klein, punkt(94, 92, 4, W, .85))]


def z_einstellungen(b):
    w = b.weiss("#c3c9d3")
    rad = pfad(zahnrad(64, 64, 27, 10), w) + punkt(64, 64, 27, w)
    innen = punkt(64, 64, 19, b.lin((0, "#5c6474"), (1, "#7b8494"))) + punkt(64, 64, 13, b.weiss("#bcc3cf")) + punkt(64, 64, 5, "#5c6474")
    return [(rad, innen)]


def z_terminal(b):
    schirm = kasten(22, 26, 84, 76, 14, "#000000", .22)
    zeichen = strich("M37 47l18 17-18 17", b.weiss("#dfe3ea"), 9.5)
    # Waagrechte Striche haben keine Höhe: ein Verlauf über ihre Ausmaße bliebe unsichtbar.
    zeiger = strich("M66 82h24", "#58dc8c", 9.5)
    return [("", schirm), (zeichen + zeiger, "")]

def z_mail(b):
    # Umschlag: hinten ein Blatt, vorne der Umschlag mit geschlossener Lasche.
    blatt = kasten(38, 30, 52, 44, 5, W, .55, "rotate(-6 64 52)")
    koerper = kasten(24, 42, 80, 56, 10, b.weiss("#dcecff"))
    falz = pfad("M26 92L56 66a12 12 0 0 1 16 0l30 26z", b.lin((0, "#cfe3ff"), (1, "#b3d2fb")), .9)
    lasche = strich("M30 50l29.5 23a7.5 7.5 0 0 0 9 0L98 50", b.lin((0, "#3d8bf2"), (1, "#1c63d6")), 6.5)
    return [(blatt, ""), (koerper, falz + lasche)]



def z_vorschau(b):
    hinten = kasten(36, 24, 52, 68, 7, W, .45, "rotate(-8 62 58)")
    blatt = pfad("M34 30a8 8 0 0 1 8-8h30l18 18v54a8 8 0 0 1-8 8H42a8 8 0 0 1-8-8z", b.weiss("#e2ecff"))
    ecke = pfad("M72 22v12a6 6 0 0 0 6 6h12z", "#9fbdf2")
    zeilen = "".join(kasten(44, y, w, 4.5, 2.25, "#3d7be0", o) for y, w, o in ((48, 34, .55), (59, 26, .4), (70, 30, .4)))
    lupe = '<circle cx="78" cy="80" r="15" fill="none" stroke="%s" stroke-width="7"/>' % b.lin((0, "#ffffff"), (1, "#d9e4f5")) + strich("M89 91l12 12", b.lin((0, "#ffffff"), (1, "#c9d6ec")), 9)
    glas = punkt(78, 80, 11.5, "#7fb0ff", .35) + oval(74, 75.5, 4.5, 2.6, W, "rotate(-35 74 75.5)", .8)
    return [(hinten, ""), (blatt, ecke + zeilen), (lupe, glas)]


def z_aufnahme(b):
    w = b.weiss("#d9dde6")
    rahmen = "".join(strich(d, w, 7) for d in ("M27 44V35a8 8 0 0 1 8-8h9", "M84 27h9a8 8 0 0 1 8 8v9", "M101 84v9a8 8 0 0 1-8 8h-9", "M44 101h-9a8 8 0 0 1-8-8v-9"))
    punkte = "".join(kasten(x, y, bb, hh, 2, W, .45) for x, y, bb, hh in ((56, 25, 16, 4), (56, 99, 16, 4), (25, 56, 4, 16), (99, 56, 4, 16)))
    knopf = punkt(64, 64, 19, b.lin((0, "#ff8a80"), (1, "#e5303a")))
    glanz = oval(58.5, 56.5, 7, 3.6, W, "rotate(-30 58.5 56.5)", .55)
    return [(rahmen, punkte), (knopf, glanz)]


def z_passwoerter(b):
    # Ein goldener Schlüssel, schräg, darunter eine leise Passwortzeile aus Punkten.
    gold = b.lin((0, "#ffe9a3"), (1, "#f0a91c"))
    bart = pfad("M60 59h40a4.5 4.5 0 0 1 0 9h-6v9a4 4 0 0 1-8 0v-9h-5v6a4 4 0 0 1-8 0v-6H60z", gold)
    ring = punkt(46, 63.5, 21, gold)
    schluessel = gruppe(ring + bart, "translate(2 -9) rotate(-32 64 64)")
    loch = gruppe(punkt(46, 63.5, 7.5, "#0e5a66", .55) + punkt(44, 61, 3, W, .5), "translate(2 -9) rotate(-32 64 64)")
    zeile = kasten(30, 90, 68, 16, 8, "#000000", .22) + "".join(punkt(41 + 11.5 * i, 98, 3.2, W, .9) for i in range(5))
    return [("", zeile), (schluessel, loch)]


def z_video(b):
    # Bildschirm mit Filmlöchern links und rechts, darauf ein runder Abspielknopf
    w = b.weiss("#ffd9e0")
    rahmen = kasten(24, 32, 80, 64, 13, w)
    loecher = "".join(kasten(x, y, 7, 7, 2.4, "#c0283f", .38) for x in (30, 91) for y in (40, 54, 68, 82))
    bild = kasten(42, 38, 44, 52, 6, b.lin((0, "#2a1730"), (1, "#5a1f3a")))
    knopf = punkt(64, 64, 15, b.lin((0, "#ff8a6b"), (1, "#ef2f55"))) + pfad("M59.5 56.5v15l12.5-7.5z", W)
    return [(rahmen, loecher + bild), ("", knopf)]


def z_kamera(b):
    w = b.weiss("#d6dbe3")
    gehaeuse = pfad("M24 50a12 12 0 0 1 12-12h10l6-9h24l6 9h10a12 12 0 0 1 12 12v32a12 12 0 0 1-12 12H36a12 12 0 0 1-12-12z", w)
    linse = (punkt(64, 65, 20, b.lin((0, "#3b4250"), (1, "#141821"))) + punkt(64, 65, 13, b.lin((0, "#4f8fff"), (1, "#1c3d8f")))
             + punkt(58.5, 59.5, 4.2, W, .75) + punkt(91, 49, 3.6, "#ffb21f"))
    return [(gehaeuse, ""), ("", linse)]


def z_kalender(b):
    blatt = kasten(26, 28, 76, 74, 14, b.weiss("#f1f1f4"))
    band = pfad("M26 42a14 14 0 0 1 14-14h48a14 14 0 0 1 14 14v6H26z", b.lin((0, "#ff6b62"), (1, "#e5372c")))
    ringe = "".join(kasten(x, 22, 6, 14, 3, b.lin((0, "#ffffff"), (1, "#c9ccd4"))) for x in (44, 78))
    punkte = "".join(punkt(38 + 10.4 * (i % 6), 59 + 11 * (i // 6), 2.6, "#9aa0ac", .7) for i in range(18) if i != 9)
    heute = punkt(38 + 10.4 * 3, 59 + 11, 6.2, "#e5372c") + punkt(38 + 10.4 * 3, 59 + 11, 2.4, W)
    return [(blatt, band + punkte + heute), ("", ringe)]


def z_uhr(b):
    rand = punkt(64, 64, 40, b.weiss("#d9dce3"))
    blatt = punkt(64, 64, 34, b.lin((0, "#2a2e37"), (1, "#14161b")))
    striche = "".join(strich(f"M{z(64 + 28 * math.sin(math.radians(a)))} {z(64 - 28 * math.cos(math.radians(a)))}L{z(64 + (24 if a % 90 == 0 else 26) * math.sin(math.radians(a)))} {z(64 - (24 if a % 90 == 0 else 26) * math.cos(math.radians(a)))}", W, 2.6 if a % 90 == 0 else 1.6, .9 if a % 90 == 0 else .5) for a in range(0, 360, 30))
    zeiger = strich("M64 64L64 44", W, 4.4) + strich("M64 64L80 72", W, 4.4) + strich("M64 70L64 34", "#ff9f0a", 2) + punkt(64, 64, 4.2, "#ff9f0a") + punkt(64, 64, 1.6, "#14161b")
    return [(rand, ""), ("", blatt + striche + zeiger)]


def z_alltag(b):
    # Ein Blatt für den Tag: oben die Sonne, darunter ein Pulsschlag und zwei abgehakte Zeilen.
    blatt = kasten(26, 24, 76, 80, 16, b.weiss("#e6f6f0"))
    sonne = punkt(84, 42, 8.5, b.lin((0, "#ffd166"), (1, "#ff9f1c"))) + "".join(
        strich(f"M{z(84 + 12.5 * math.cos(math.radians(a)))} {z(42 + 12.5 * math.sin(math.radians(a)))}L{z(84 + 15.5 * math.cos(math.radians(a)))} {z(42 + 15.5 * math.sin(math.radians(a)))}", "#ffb02e", 2.4)
        for a in range(0, 360, 45))
    puls = strich("M36 60h12l5-11 8 22 6-15 4 4h17", "#13a07f", 4.6)
    zeilen = "".join(strich(f"M37 {y}l3.2 3.2 6-6.4", "#13a07f", 3.4) + kasten(53, y - 2.6, w, 5.2, 2.6, "#9fb9b0", .7) for y, w in ((79, 38), (91, 28)))
    return [(blatt, sonne + puls + zeilen)]


# name: (Verlauf oben, Verlauf unten, Schattenfarbe, Zeichen)
SYMBOLE = {
    "orchard": ("#3b3f48", "#141519", "#000000", z_orchard),
    "orchard-dateien": ("#66c3ff", "#1866e0", "#0b3a8c", z_dateien),
    "orchard-einstellungen": ("#adb5c2", "#495060", "#262b35", z_einstellungen),
    "orchard-programme": ("#4a505d", "#1b1e25", "#000000", z_programme),
    "orchard-assistent": ("#a27fff", "#3a2ab3", "#1d1266", z_assistent),
    "orchard-infrastruktur": ("#48dfc8", "#0a8072", "#03443c", z_infrastruktur),
    "orchard-geschaeft": ("#ffd06f", "#d97618", "#7a3c05", z_geschaeft),
    "orchard-terminal": ("#4a505e", "#14161b", "#000000", z_terminal),
    "orchard-fotos": ("#ffa56f", "#7a4de0", "#3a1d80", z_fotos),
    "orchard-musik": ("#ff7893", "#d81c48", "#7a0a24", z_musik),
    "orchard-notizen": ("#ffe381", "#f2a414", "#8a5200", z_notizen),
    "orchard-rechner": ("#5c6370", "#1b1e25", "#000000", z_rechner),
    "orchard-monitor": ("#323d4c", "#0f1318", "#000000", z_monitor),
    "orchard-laden": ("#66b0ff", "#4a39e0", "#1f1680", z_laden),
    "orchard-vorschau": ("#7cc4ff", "#2f62d6", "#0f2f80", z_vorschau),
    "orchard-aufnahme": ("#5a606d", "#1b1e25", "#000000", z_aufnahme),
    "orchard-passwoerter": ("#3fc3c8", "#0c5d78", "#03303f", z_passwoerter),
    "orchard-mail": ("#5cc8ff", "#1a6fe8", "#0b3a8c", z_mail),
    "orchard-video": ("#ff6b6b", "#b3123f", "#5c0620", z_video),
    "orchard-kamera": ("#8a93a3", "#2c313b", "#0d0f13", z_kamera),
    "orchard-kalender": ("#ffffff", "#e9eaee", "#7a7f8c", z_kalender),
    "orchard-uhr": ("#3a3f4a", "#101216", "#000000", z_uhr),
    "orchard-alltag": ("#5fdcb4", "#0e8f78", "#03463a", z_alltag),
}


def symbol(oben, unten, tief, zeichen):
    b = Bau()
    teile = [pfad(FORM, b.lin((0, oben), (1, unten))),
             pfad(FORM, b.rad((0, W, .34), (.55, W, .06), (1, W, 0), cx=.5, cy=0, r=.8)),
             pfad(FORM, b.lin((0, "#000", 0), (.62, "#000", 0), (1, "#000", .16))),
             f'<path d="{RAND}" fill="none" stroke="{b.lin((0, W, .6), (.4, W, .1), (1, W, .18))}" stroke-width="1.6"/>']
    for koerper, einzel in zeichen(b):
        if koerper:
            teile += [schatten(koerper, tief), koerper]
        if einzel:
            teile.append(einzel)
    return "<defs>" + "".join(b.defs) + "</defs>\n" + "\n".join(teile)


for name, (oben, unten, tief, zeichen) in SYMBOLE.items():
    schreibe(f"menue/symbole/{name}.svg", "0 0 128 128", symbol(oben, unten, tief, zeichen))
