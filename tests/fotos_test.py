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


if __name__ == "__main__":
    unittest.main(verbosity=1)
