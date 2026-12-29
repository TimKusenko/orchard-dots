"""Prüft bin/orchard-fotos ohne gdk-pixbuf: EXIF-Datum, Liste mit Zwischenspeicher, Namen, Farbtabelle."""
import json
import os
import struct
import subprocess
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader

sys.dont_write_bytecode = True  # kein __pycache__ in bin/

HELFER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bin", "orchard-fotos")
F = SourceFileLoader("orchard_fotos", HELFER).load_module()


def jpeg_mit_datum(p, datum):
    exif = b"Exif\x00\x00II*\x00" + b"\x00" * 20 + datum.encode() + b"\x00"
    with open(p, "wb") as f:
        f.write(b"\xff\xd8" + b"\xff\xe1" + struct.pack(">H", len(exif) + 2) + exif + b"\xff\xda\x00\x02\xff\xd9")


class Fotos(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.o = os.path.join(self.tmp.name, "Bilder")
        os.makedirs(os.path.join(self.o, "Urlaub"))
        os.makedirs(os.path.join(self.o, ".versteckt"))
        jpeg_mit_datum(os.path.join(self.o, "a.jpg"), "2024:07:01 10:00:00")
        jpeg_mit_datum(os.path.join(self.o, "Urlaub", "b.JPG"), "2023:01:02 03:04:05")
        open(os.path.join(self.o, "c.png"), "wb").close()
        open(os.path.join(self.o, "text.txt"), "w").close()
        open(os.path.join(self.o, ".versteckt", "d.jpg"), "wb").close()
        self.env = dict(os.environ, ORCHARD_LANG="de", XDG_CACHE_HOME=os.path.join(self.tmp.name, "cache"))

    def tearDown(self):
        self.tmp.cleanup()

    def liste(self, **a):
        r = subprocess.run([sys.executable, HELFER, "liste", "-"], input=json.dumps(dict(ordner=self.o, **a)), capture_output=True, text=True, env=self.env)
        z = [json.loads(x) for x in r.stdout.splitlines()]
        return r.returncode, [e for o in z if "teil" in o for e in o["teil"]], z[-1]

    def test_exif(self):
        p = os.path.join(self.o, "a.jpg")
        self.assertEqual(F.exif_datum(p), int(__import__("datetime").datetime(2024, 7, 1, 10).timestamp()))
        self.assertIsNone(F.exif_datum(os.path.join(self.o, "c.png")))

    def test_liste(self):
        code, l, ende = self.liste()
        self.assertEqual(code, 0)
        namen = sorted(os.path.relpath(e["p"], self.o) for e in l)
        self.assertEqual(namen, ["Urlaub/b.JPG", "a.jpg", "c.png"])
        self.assertEqual(ende["anzahl"], 3)
        self.assertTrue(os.path.exists(os.path.join(self.tmp.name, "cache", "orchard", "fotos.json")))
        # zweiter Lauf aus dem Zwischenspeicher, gleiches Ergebnis
        _, l2, _ = self.liste()
        self.assertEqual(sorted((e["p"], e["d"]) for e in l), sorted((e["p"], e["d"]) for e in l2))

    def test_flach(self):
        _, l, _ = self.liste(flach=True)
        self.assertEqual(sorted(os.path.basename(e["p"]) for e in l), ["a.jpg", "c.png"])

    def test_vorschau_pfad_nach_freedesktop(self):
        p, uri = F.vorschau_pfad("/tmp/ein bild.jpg")
        self.assertEqual(uri, "file:///tmp/ein%20bild.jpg")
        self.assertTrue(p.endswith("/thumbnails/large/" + __import__("hashlib").md5(uri.encode()).hexdigest() + ".png"))

    def test_kopie_nie_ueber_original(self):
        p = os.path.join(self.o, "a.jpg")
        z = F.freier_name(p, "bearbeitet", ".jpg")
        self.assertEqual(os.path.basename(z), "a (bearbeitet).jpg")
        open(z, "w").close()
        self.assertEqual(os.path.basename(F.freier_name(p, "bearbeitet", ".jpg")), "a (bearbeitet 2).jpg")

    def test_farbtabelle(self):
        self.assertEqual(F.tabelle(0, 0), bytes(range(256)))
        hell = F.tabelle(0.2, 0)
        self.assertGreater(hell[100], 100)
        self.assertEqual(hell[255], 255)
        k = F.tabelle(0, 0.5)
        self.assertLess(k[60], 60)
        self.assertGreater(k[200], 200)

    def test_k11_drehwinkel_nur_vierteldrehungen(self):
        bild = os.path.join(self.o, "a.jpg")
        for winkel in [45, -45, 91, "x", 720]:
            r = subprocess.run([sys.executable, HELFER, "bearbeite", "-"], input=json.dumps({"pfad": bild, "drehen": winkel}), capture_output=True, text=True, env=self.env)
            self.assertEqual(r.returncode, 1, winkel)
            self.assertNotIn("Traceback", r.stderr, winkel)
            self.assertIn("Vierteln", json.loads(r.stdout)["fehler"], winkel)
        self.assertEqual(sorted(os.listdir(self.o)), [".versteckt", "Urlaub", "a.jpg", "c.png", "text.txt"])

    def test_regler_begrenzt(self):
        self.assertEqual(F.regler({"saettigung": 5}, "saettigung", 1), 1)
        self.assertEqual(F.regler({"hell": -3}, "hell", 0.5), -0.5)
        self.assertEqual(F.regler({"hell": "x"}, "hell", 0.5), 0)
        self.assertEqual(F.regler({"hell": float("nan")}, "hell", 0.5), 0)
        self.assertEqual(F.regler({}, "kontrast", 0.5), 0)

    def test_falscher_auftrag(self):
        r = subprocess.run([sys.executable, HELFER, "bearbeite", "-"], input="[1]", capture_output=True, text=True, env=self.env)
        self.assertEqual(r.returncode, 1)
        self.assertIn("fehler", json.loads(r.stdout))


    def test_dhash_und_aehnliche(self):
        grau = [[x * 10 for x in range(9)] for _ in range(8)]  # nach rechts heller: lauter Nullen
        self.assertEqual(F.dhash_aus(grau), 0)
        grau2 = [[90 - x * 10 for x in range(9)] for _ in range(8)]
        self.assertEqual(F.dhash_aus(grau2), (1 << 64) - 1)
        werte = [0b1011 << 40, (0b1011 << 40) ^ 0b111, (1 << 64) - 1, 0]
        paare = F.aehnliche(werte, 4)
        self.assertIn((0, 1), paare)  # 3 Bits Unterschied
        self.assertNotIn((0, 2), paare)
        self.assertIn((0, 3), paare)  # 3 gesetzte Bits gegen 0: auch nah
        self.assertNotIn((1, 3), paare)  # 6 Bits: zu weit
        self.assertIn((0, 1), F.aehnliche([werte[1], 0], 8))

    def test_gruppiere_bestes_zuerst(self):
        a, b, c, d = "/x/a.jpg", "/x/b.jpg", "/x/c.jpg", "/x/d.jpg"
        g = F.gruppiere([a, b, c, d], {a: "s1", b: "s1"}, {c: 0b1111, d: 0b1110}, {a: (100, 5, 0), b: (400, 5, 0), c: (9, 1, 0), d: (10, 1, 0)})
        self.assertEqual(g, [{"art": "gleich", "bilder": [b, a]}, {"art": "aehnlich", "bilder": [d, c]}])

    def test_duplikate_ohne_pixbuf_nur_gleiche(self):
        import shutil
        shutil.copy(os.path.join(self.o, "a.jpg"), os.path.join(self.o, "Urlaub", "a-kopie.jpg"))
        F.fingerabdruck = lambda p: (_ for _ in ()).throw(F.Fehler("gdk-pixbuf fehlt", "missing"))
        os.environ["XDG_CACHE_HOME"] = os.path.join(self.tmp.name, "cache")
        aus = []
        alt = F.sag
        F.sag = lambda **o: aus.append(o)
        try:
            F.duplikate({"ordner": self.o})
        finally:
            F.sag = alt
        g = aus[-1]["gruppen"]
        self.assertEqual(len(g), 1)
        self.assertEqual(g[0]["art"], "gleich")
        self.assertEqual(sorted(os.path.basename(p) for p in g[0]["bilder"]), ["a-kopie.jpg", "a.jpg"])
        self.assertTrue(any("stand" in o for o in aus))

    def test_angaben_aus_exif(self):
        # TIFF (II): IFD0 mit Make, Model und Zeiger auf EXIF-IFD mit Blende und ISO
        def eintrag(tag, art, n, wert):
            return struct.pack("<HHI", tag, art, n) + wert
        make, model = b"Canon\x00", b"Canon EOS R6\x00"
        ifd0_ort, n0 = 8, 3
        daten_ort = ifd0_ort + 2 + 12 * n0 + 4
        exif_ort = daten_ort + len(make) + len(model)
        ifd0 = struct.pack("<H", n0) + eintrag(0x010F, 2, len(make), struct.pack("<I", daten_ort)) + eintrag(0x0110, 2, len(model), struct.pack("<I", daten_ort + len(make))) + eintrag(0x8769, 4, 1, struct.pack("<I", exif_ort)) + b"\x00" * 4
        rat_ort = exif_ort + 2 + 12 * 2 + 4
        exif = struct.pack("<H", 2) + eintrag(0x829D, 5, 1, struct.pack("<I", rat_ort)) + eintrag(0x8827, 3, 1, struct.pack("<HH", 400, 0)) + b"\x00" * 4
        t = b"II*\x00" + struct.pack("<I", ifd0_ort) + ifd0 + make + model + exif + struct.pack("<II", 18, 10)
        x = F.tiff_angaben(t)
        self.assertEqual((x["make"], x["model"], x["iso"]), ("Canon", "Canon EOS R6", 400))
        self.assertAlmostEqual(x["blende"], 1.8)
        self.assertEqual(F.aufnahme_text(x), "ƒ/1,8  ·  ISO 400")
        self.assertEqual(F.tiff_angaben(b"kaputt"), {})

    def test_info_png_mass(self):
        p = os.path.join(self.o, "klein.png")
        with open(p, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 640, 480) + b"\x08\x02\x00\x00\x00")
        o = F.angaben(p)
        self.assertEqual((o["breite"], o["hoehe"], o["format"]), (640, 480, "PNG"))

    def ruf(self, befehl, **a):
        r = subprocess.run([sys.executable, HELFER, befehl, "-"], input=json.dumps(a), capture_output=True, text=True, env=self.env)
        self.assertNotIn("Traceback", r.stderr)
        return r.returncode, json.loads(r.stdout.splitlines()[-1])

    def test_fo10_umbenennen(self):
        a = os.path.join(self.o, "a.jpg")
        code, o = self.ruf("umbenennen", pfad=a, name="  Strand am Abend  ")
        self.assertEqual(code, 0)
        self.assertEqual(o["pfad"], os.path.join(self.o, "Strand am Abend.jpg"))
        self.assertTrue(os.path.isfile(o["pfad"]) and not os.path.exists(a))
        # Endung mitgetippt: bleibt einmal dran
        code, o = self.ruf("umbenennen", pfad=o["pfad"], name="Strand.JPG")
        self.assertEqual(os.path.basename(o["pfad"]), "Strand.jpg")

    def test_fo10_umbenennen_nie_ueber_anderes_bild(self):
        a, c = os.path.join(self.o, "a.jpg"), os.path.join(self.o, "c.png")
        open(os.path.join(self.o, "c.jpg"), "wb").close()
        code, o = self.ruf("umbenennen", pfad=a, name="c")
        self.assertEqual(code, 1)
        self.assertIn("schon", o["fehler"])
        self.assertTrue(os.path.isfile(a))
        for schlecht in ["", "../x", "a/b", ".versteckt", "..", "x" * 300]:
            code, o = self.ruf("umbenennen", pfad=c, name=schlecht)
            self.assertEqual(code, 1, schlecht)
            self.assertIn("fehler", o)
        self.assertTrue(os.path.isfile(c))
        code, o = self.ruf("umbenennen", pfad=os.path.join(self.o, "weg.jpg"), name="x")
        self.assertEqual(code, 1)


if __name__ == "__main__":
    unittest.main(verbosity=1)
