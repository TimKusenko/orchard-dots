"""Prüft bin/orchard-vorschau mit selbst gebauten PDFs (poppler und pypdf nötig, sonst übersprungen)."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader

sys.dont_write_bytecode = True  # kein __pycache__ in bin/

HELFER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bin", "orchard-vorschau")
V = SourceFileLoader("orchard_vorschau", HELFER).load_module()
try:
    import pypdf  # noqa: F401
    HAT_PYPDF = True
except ImportError:
    HAT_PYPDF = False
HAT_POPPLER = all(shutil.which(w) for w in ("pdfinfo", "pdftoppm", "pdftotext"))


def baue_pdf(pfad, seiten=3, formular=False, gedreht=()):
    """Kleine, gültige PDF: jede Seite trägt „Seite n Hallo Welt“; Seite 1 wahlweise mit Textfeld und Haken."""
    objekte = []

    def neu(inhalt):
        objekte.append(inhalt)
        return len(objekte)

    katalog = neu(None)
    baum = neu(None)
    schrift = neu(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
    kinder, felder = [], []
    for n in range(1, seiten + 1):
        text = f"BT /F1 24 Tf 72 700 Td (Seite {n} Hallo Welt) Tj ET".encode()
        inhalt = neu(b"<< /Length %d >>\nstream\n%s\nendstream" % (len(text), text))
        annots = b""
        if formular and n == 1:
            an = b"<< /N << /Yes %d 0 R /Off %d 0 R >> >>"
            ja = neu(b"<< /Type /XObject /Subtype /Form /BBox [0 0 20 20] /Length 0 >>\nstream\n\nendstream")
            aus = neu(b"<< /Type /XObject /Subtype /Form /BBox [0 0 20 20] /Length 0 >>\nstream\n\nendstream")
            name = neu(b"<< /Type /Annot /Subtype /Widget /FT /Tx /T (name) /Rect [72 600 272 624] /F 4 /DA (/Helv 12 Tf 0 g) /V () >>")
            haken = neu(b"<< /Type /Annot /Subtype /Widget /FT /Btn /T (ok) /Rect [72 560 92 580] /F 4 /V /Off /AS /Off /AP " + (an % (ja, aus)) + b" >>")
            felder += [name, haken]
            annots = b" /Annots [%d 0 R %d 0 R]" % (name, haken)
        dreh = b" /Rotate 90" if n in gedreht else b""
        kinder.append(neu(b"<< /Type /Page /Parent %d 0 R /MediaBox [0 0 612 792] /Contents %d 0 R /Resources << /Font << /F1 %d 0 R >> >>%s%s >>" % (baum, inhalt, schrift, annots, dreh)))
    form = b""
    if felder:
        form = b" /AcroForm << /Fields [%s] /DR << /Font << /Helv %d 0 R >> >> /DA (/Helv 0 Tf 0 g) >>" % (b" ".join(b"%d 0 R" % f for f in felder), schrift)
    objekte[katalog - 1] = b"<< /Type /Catalog /Pages %d 0 R%s >>" % (baum, form)
    objekte[baum - 1] = b"<< /Type /Pages /Kids [%s] /Count %d >>" % (b" ".join(b"%d 0 R" % k for k in kinder), len(kinder))
    aus = bytearray(b"%PDF-1.7\n")
    lagen = []
    for i, o in enumerate(objekte, 1):
        lagen.append(len(aus))
        aus += b"%d 0 obj\n%s\nendobj\n" % (i, o)
    xref = len(aus)
    aus += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objekte) + 1)
    for l in lagen:
        aus += b"%010d 00000 n \n" % l
    aus += b"trailer\n<< /Size %d /Root %d 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objekte) + 1, katalog, xref)
    with open(pfad, "wb") as f:
        f.write(aus)


class Umrechnen(unittest.TestCase):
    """Gezeigte Lage (0…1) ↔ PDF-Koordinaten, auch bei gedrehten Seiten."""

    def lage(self, dreh):
        class S(dict):
            pass

        class Box:
            left, bottom, right, top = 0, 0, 600, 800

        s = S({"/Rotate": dreh})
        s.cropbox = Box()
        return V.Lage(s)

    def test_hin_und_zurueck(self):
        for d in (0, 90, 180, 270):
            l = self.lage(d)
            for u, v in ((0, 0), (0.25, 0.75), (1, 1), (0.5, 0.1)):
                x, y = l.pdf(u, v)
                z = l.zeige(x, y)
                self.assertAlmostEqual(z[0], u, places=6, msg=d)
                self.assertAlmostEqual(z[1], v, places=6, msg=d)

    def test_ecken(self):
        self.assertEqual(self.lage(0).pdf(0, 0), (0, 800))  # oben links
        self.assertEqual(self.lage(90).pdf(1, 0), (0, 800))  # gezeigt oben rechts = Original oben links
        self.assertEqual(self.lage(90).zeigeB, 800)


class Bilder(unittest.TestCase):
    def test_formate_und_namen(self):
        self.assertEqual(V.BILDFORMATE["jpeg"], ("jpeg", ".jpg"))
        with tempfile.TemporaryDirectory() as t:
            p = os.path.join(t, "a.pdf")
            open(p, "w").close()
            self.assertEqual(os.path.basename(V.freier_name(p, "bearbeitet", ".pdf")), "a (bearbeitet).pdf")

    def test_farbe(self):
        self.assertEqual(V.farbe("#ff0000"), [1.0, 0.0, 0.0])
        self.assertEqual(V.farbe("quatsch"), [1.0, 0.83, 0.0])


@unittest.skipUnless(HAT_POPPLER, "poppler fehlt")
class Zeigen(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.pdf = os.path.join(self.tmp.name, "Brief.pdf")
        baue_pdf(self.pdf, 3, formular=True, gedreht=(2,))
        self.env = dict(os.environ, ORCHARD_LANG="de", XDG_CACHE_HOME=os.path.join(self.tmp.name, "cache"))

    def tearDown(self):
        self.tmp.cleanup()

    def ruf(self, befehl, auftrag=None, eingabe=None):
        r = subprocess.run([sys.executable, HELFER, befehl, "-"], input=eingabe if eingabe is not None else json.dumps(auftrag or {}),
                           capture_output=True, text=True, env=self.env, timeout=60)
        return r.returncode, [json.loads(z) for z in r.stdout.splitlines() if z.strip()]

    def test_info(self):
        code, z = self.ruf("info", {"pfad": self.pdf})
        self.assertEqual(code, 0, z)
        self.assertEqual(len(z[0]["seiten"]), 3)
        self.assertEqual(z[0]["seiten"][0], [612, 792])
        self.assertEqual(z[0]["seiten"][1], [792, 612])  # gedreht: wie gezeigt
        self.assertTrue(z[0]["formular"])

    def test_keine_pdf(self):
        p = os.path.join(self.tmp.name, "x.txt")
        with open(p, "w") as f:
            f.write("hallo")
        code, z = self.ruf("info", {"pfad": p})
        self.assertEqual(code, 1)
        self.assertEqual(z[0]["fehler"], "Das ist keine PDF-Datei.")

    def test_arbeiter_rendert_und_merkt(self):
        bitten = "".join(json.dumps({"pfad": self.pdf, "seite": s, "breite": 200}) + "\n" for s in (1, 2, 2))
        code, z = self.ruf("arbeiter", eingabe=bitten + "kaputt\n")
        self.assertEqual(code, 0)
        self.assertEqual(sorted(o["seite"] for o in z), [1, 2])  # doppelte Bitte nur einmal
        for o in z:
            self.assertTrue(os.path.isfile(o["bild"]))
            with open(o["bild"], "rb") as f:
                self.assertEqual(f.read(8), b"\x89PNG\r\n\x1a\n")
        self.assertTrue(z[0]["bild"].startswith(os.path.join(self.tmp.name, "cache", "orchard", "vorschau")))

    def test_suche_und_woerter(self):
        code, z = self.ruf("suche", {"pfad": self.pdf, "text": "hallo  WELT"})
        self.assertEqual(code, 0, z)
        self.assertEqual([t["seite"] for t in z[0]["treffer"]], [1, 2, 3])
        r = z[0]["treffer"][0]["r"]
        self.assertEqual(len(r), 1)  # zwei Wörter, eine Zeile, ein Rechteck
        x, y, b, h = r[0]
        self.assertTrue(0 < x < 1 and 0 < y < 0.3 and 0 < b < 1 and 0 < h < 0.1, r)
        code, z = self.ruf("woerter", {"pfad": self.pdf, "seite": 3})
        self.assertEqual([w[0] for w in z[0]["woerter"]], ["Seite", "3", "Hallo", "Welt"])
        # Gedrehte Seite 2: Lage auf der gezeigten Seite, also innerhalb 0…1
        code, z = self.ruf("woerter", {"pfad": self.pdf, "seite": 2})
        for w in z[0]["woerter"]:
            self.assertTrue(0 <= w[1] and w[1] + w[3] <= 1.001 and 0 <= w[2] and w[2] + w[4] <= 1.001, w)
        code, z = self.ruf("suche", {"pfad": self.pdf, "text": "gibtsnicht"})
        self.assertEqual(z[0]["treffer"], [])

    def test_text(self):
        code, z = self.ruf("text", {"pfad": self.pdf, "seite": 2})
        self.assertIn("Seite 2 Hallo Welt", z[0]["text"])

    def test_angaben_und_ausschnitt(self):
        code, z = self.ruf("info", {"pfad": self.pdf})
        self.assertEqual(z[0]["angaben"]["groesse"], os.path.getsize(self.pdf))
        self.assertEqual(z[0]["angaben"]["version"], "1.7")
        code, z = self.ruf("suche", {"pfad": self.pdf, "text": "hallo"})
        t = z[0]["treffer"][1]
        self.assertEqual((t["vor"], t["fund"], t["nach"]), ("Seite 2", "Hallo", "Welt"))
        self.assertEqual(V.ausschnitt([["x" * 30], ["y" * 30]], True)[0], "…")
        self.assertEqual(len(V.ausschnitt([["x" * 30], ["y" * 30]], False)), 48)

    def test_bilder_export(self):
        code, z = self.ruf("export", {"pfad": self.pdf, "format": "png", "dpi": 40, "seiten": [{"s": 2}, {"s": 0}]})
        if not HAT_PYPDF:
            self.assertEqual(code, 1)
            return
        self.assertEqual(code, 0, z)
        namen = [os.path.basename(d) for d in z[0]["dateien"]]
        self.assertEqual(namen, ["Brief – Seite 1.png", "Brief – Seite 2.png"])
        with open(z[0]["dateien"][0], "rb") as f:
            self.assertEqual(f.read(8), b"\x89PNG\r\n\x1a\n")
        # Nochmal: nichts wird ersetzt, ein freier Name entsteht
        code, z = self.ruf("export", {"pfad": self.pdf, "format": "jpeg", "dpi": 40, "seiten": [{"s": 1}]})
        self.assertEqual([os.path.basename(d) for d in z[0]["dateien"]], ["Brief.jpg"])
        code, z = self.ruf("export", {"pfad": self.pdf, "format": "jpeg", "dpi": 40, "seiten": [{"s": 1}]})
        self.assertEqual([os.path.basename(d) for d in z[0]["dateien"]], ["Brief (Kopie).jpg"])
        code, z = self.ruf("export", {"pfad": self.pdf, "format": "gif", "seiten": [{"s": 1}]})
        self.assertEqual(z[0]["fehler"], "Dieses Format gibt es nicht.")


@unittest.skipUnless(HAT_POPPLER and HAT_PYPDF, "poppler oder pypdf fehlt")
class Aendern(Zeigen):
    def test_felder(self):
        code, z = self.ruf("felder", {"pfad": self.pdf})
        self.assertEqual(code, 0, z)
        f = {e["name"]: e for e in z[0]["felder"]}
        self.assertEqual(f["name"]["art"], "text")
        self.assertEqual(f["ok"]["art"], "haken")
        self.assertEqual(f["ok"]["an"], "/Yes")
        x, y, b, h = f["name"]["r"]
        self.assertAlmostEqual(x, 72 / 612, places=3)
        self.assertAlmostEqual(y, (792 - 624) / 792, places=3)

    def test_sichern_als_kopie_mit_allem(self):
        auftrag = {
            "pfad": self.pdf,
            "seiten": [{"q": self.pdf, "s": 0, "drehen": 0}, {"q": self.pdf, "s": 1, "drehen": 0}, {"q": self.pdf, "s": 2, "drehen": 0}],
            "felder": {"name": "Tim Test", "ok": "/Yes"},
            "anmerkungen": [
                {"q": self.pdf, "s": 0, "art": "markierung", "rechtecke": [[0.1, 0.1, 0.3, 0.03]], "farbe": "#ffd400"},
                {"q": self.pdf, "s": 0, "art": "notiz", "x": 0.5, "y": 0.5, "text": "Wichtig"},
                {"q": self.pdf, "s": 0, "art": "text", "x": 0.1, "y": 0.6, "b": 0.4, "h": 0.05, "text": "Hallo", "schrift": 14, "farbe": "#d0312a"},
                {"q": self.pdf, "s": 1, "art": "rechteck", "x": 0.1, "y": 0.1, "b": 0.2, "h": 0.2, "breite": 3},
                {"q": self.pdf, "s": 1, "art": "ellipse", "x": 0.4, "y": 0.1, "b": 0.2, "h": 0.2},
                {"q": self.pdf, "s": 1, "art": "pfeil", "x1": 0.1, "y1": 0.9, "x2": 0.5, "y2": 0.8},
                {"q": self.pdf, "s": 2, "art": "stift", "zuege": [[[0.1, 0.1], [0.2, 0.2], [0.3, 0.1]]]},
                {"q": self.pdf, "s": 2, "art": "unterschrift", "x": 0.5, "y": 0.8, "b": 0.3, "h": 0.1, "zuege": [[[0, 0.5], [0.5, 0], [1, 1]]], "farbe": "#1a3a8a"},
            ],
        }
        code, z = self.ruf("sichern", auftrag)
        self.assertEqual(code, 0, z)
        ziel = z[0]["pfad"]
        self.assertEqual(os.path.basename(ziel), "Brief (bearbeitet).pdf")
        with open(self.pdf, "rb") as f:
            self.assertNotIn(b"Highlight", f.read())  # Original unberührt
        r = pypdf.PdfReader(ziel)
        arten = [str(a.get_object()["/Subtype"]) for s in r.pages for a in (s.get("/Annots") or [])]
        for a in ("/Highlight", "/Text", "/FreeText", "/Square", "/Circle", "/Line", "/Ink"):
            self.assertIn(a, arten)
        self.assertEqual(r.get_fields()["name"].get("/V"), "Tim Test")
        self.assertEqual(r.get_fields()["ok"].get("/V"), "/Yes")
        self.assertIn(b"RG", r.pages[2].get_contents().get_data())  # Unterschrift im Inhalt
        # Lässt sich wieder zeigen
        code, z = self.ruf("info", {"pfad": ziel})
        self.assertEqual(len(z[0]["seiten"]), 3)
        # Zweites Mal: neuer freier Name
        code, z = self.ruf("sichern", dict(auftrag, anmerkungen=[]))
        self.assertEqual(os.path.basename(z[0]["pfad"]), "Brief (bearbeitet 2).pdf")

    def test_umstellen_drehen_loeschen_zusammenfuegen(self):
        andere = os.path.join(self.tmp.name, "Anhang.pdf")
        baue_pdf(andere, 2)
        auftrag = {"pfad": self.pdf, "ueberschreiben": True, "felder": {"name": "Bleibt"},
                   "seiten": [{"q": self.pdf, "s": 2}, {"q": andere, "s": 1, "drehen": 90}, {"q": self.pdf, "s": 0, "drehen": -90}]}
        code, z = self.ruf("sichern", auftrag)
        self.assertEqual(code, 0, z)
        self.assertEqual(z[0]["pfad"], self.pdf)
        self.assertEqual(z[0]["seiten"], 3)
        r = pypdf.PdfReader(self.pdf)
        texte = [s.extract_text().strip() for s in r.pages]
        self.assertEqual(texte, ["Seite 3 Hallo Welt", "Seite 2 Hallo Welt", "Seite 1 Hallo Welt"])
        self.assertEqual([s.rotation % 360 for s in r.pages], [0, 90, 270])
        self.assertEqual(os.listdir(self.tmp.name).count("Brief.pdf"), 1)
        self.assertEqual([n for n in os.listdir(self.tmp.name) if n.startswith(".orchard-teil")], [])

    def test_auszug_als_pdf(self):
        code, z = self.ruf("export", {"pfad": self.pdf, "format": "pdf", "seiten": [{"s": 2}, {"s": 1, "drehen": 90}],
                                      "anmerkungen": [{"q": self.pdf, "s": 2, "art": "notiz", "x": 0.5, "y": 0.5, "text": "Merken"}]})
        self.assertEqual(code, 0, z)
        self.assertEqual(os.path.basename(z[0]["pfad"]), "Brief (Auszug).pdf")
        r = pypdf.PdfReader(z[0]["pfad"])
        self.assertEqual([s.extract_text().strip() for s in r.pages], ["Seite 3 Hallo Welt", "Seite 2 Hallo Welt"])
        self.assertIn("/Text", [str(a.get_object()["/Subtype"]) for a in (r.pages[0].get("/Annots") or [])])
        self.assertEqual(len(pypdf.PdfReader(self.pdf).pages), 3)  # Original unberührt

    def test_inhalt(self):
        code, z = self.ruf("inhalt", {"pfad": self.pdf})
        self.assertEqual((code, z[0]["inhalt"]), (0, []))
        w = pypdf.PdfWriter(clone_from=pypdf.PdfReader(self.pdf))
        k = w.add_outline_item(title="Kapitel  Eins", page_number=0)
        w.add_outline_item(title="Teil A", page_number=2, parent=k)
        w.add_outline_item(title="Kapitel Zwei", page_number=1)
        mit = os.path.join(self.tmp.name, "Mit Inhalt.pdf")
        with open(mit, "wb") as f:
            w.write(f)
        code, z = self.ruf("inhalt", {"pfad": mit})
        self.assertEqual(z[0]["inhalt"], [{"titel": "Kapitel Eins", "seite": 1, "tiefe": 0}, {"titel": "Teil A", "seite": 3, "tiefe": 1},
                                          {"titel": "Kapitel Zwei", "seite": 2, "tiefe": 0}])

    def test_ungueltiges(self):
        code, z = self.ruf("sichern", {"pfad": self.pdf, "seiten": []})
        self.assertEqual(code, 1)
        self.assertIn("mindestens eine Seite", z[0]["fehler"])
        code, z = self.ruf("sichern", {"pfad": self.pdf, "seiten": [{"s": 0, "drehen": 45}]})
        self.assertEqual(code, 1)
        code, z = self.ruf("sichern", {"pfad": self.pdf, "seiten": [{"s": 7}]})
        self.assertEqual(z[0]["fehler"], "Eine Seite gibt es nicht.")
        ziel = os.path.join(self.tmp.name, "Brief.pdf")
        code, z = self.ruf("sichern", {"pfad": self.pdf, "seiten": [{"s": 0}], "ziel": ziel})
        self.assertEqual(z[0]["fehler"], "Eine Datei mit diesem Namen gibt es schon.")


class Aufruf(unittest.TestCase):
    def test_hilfe_und_falscher_aufruf(self):
        r = subprocess.run([sys.executable, HELFER, "--help"], capture_output=True, text=True, env=dict(os.environ, ORCHARD_LANG="de"))
        self.assertTrue(r.stdout.startswith("Aufruf:"))
        r = subprocess.run([sys.executable, HELFER, "quatsch", "-"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 64)
        r = subprocess.run([sys.executable, HELFER, "info", "-"], input="[1]", capture_output=True, text=True, env=dict(os.environ, ORCHARD_LANG="de"))
        self.assertEqual(json.loads(r.stdout)["fehler"], "Der Auftrag ist nicht lesbar.")


if __name__ == "__main__":
    unittest.main(verbosity=1)
