"""Prüft bin/orchard-notizen in Temp-Ordnern: Liste, Suche, Anlegen, Umbenennen, Konfliktkopie, Grenzen."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-notizen")
APP = os.path.join(HIER, "..", "orchard", "apps", "notizen")


def rufe(befehl, auftrag):
    r = subprocess.run([sys.executable, HELFER, befehl, "-"], input=json.dumps(auftrag), capture_output=True, text=True, env=dict(os.environ, ORCHARD_LANG="de"))
    return r.returncode, [json.loads(z) for z in r.stdout.splitlines() if z.strip()]


class Notizen(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.w = os.path.join(self.tmp.name, "Notizen")
        os.makedirs(os.path.join(self.w, "Arbeit"))
        os.makedirs(os.path.join(self.w, ".obsidian"))
        self.schreib("Einkauf.md", "# Einkauf\n\n- [ ] Milch\n- [x] Brot\n")
        self.schreib("Arbeit/Plan.md", "Ein Plan mit Kaffee\n")
        self.schreib(".obsidian/app.json", "{}")
        self.schreib(".obsidian/geheim.md", "nicht zeigen")
        self.a = {"ordner": self.w}

    def tearDown(self):
        self.tmp.cleanup()

    def schreib(self, rel, text):
        with open(os.path.join(self.w, rel), "w", encoding="utf-8") as f:
            f.write(text)

    def test_liste(self):
        code, z = rufe("liste", self.a)
        self.assertEqual(code, 0)
        alle = [e for o in z if "teil" in o for e in o["teil"]]
        self.assertEqual(sorted(e["pfad"] for e in alle), ["Arbeit/Plan.md", "Einkauf.md"])
        ein = next(e for e in alle if e["pfad"] == "Einkauf.md")
        self.assertEqual((ein["offen"], ein["fertig"]), (1, 1))
        self.assertEqual(z[-1]["anzahl"], 2)

    def test_schlagwoerter(self):
        self.schreib("Tags.md", "---\ntags: [Reise, 'Ideen']\n---\nText mit #Urlaub und #urlaub, aber nicht #1 oder `#code` oder [x](a/#anker).\n")
        self.schreib("Liste.md", "---\ntags:\n  - projekt/orchard\n---\n# Titel ist kein Schlagwort\n")
        _, z = rufe("liste", self.a)
        alle = {e["pfad"]: e["tags"] for o in z if "teil" in o for e in o["teil"]}
        self.assertEqual(alle["Tags.md"], ["reise", "ideen", "urlaub"])
        self.assertEqual(alle["Liste.md"], ["projekt/orchard"])
        self.assertEqual(alle["Einkauf.md"], [])

    def test_vorschau_ohne_titelzeile(self):
        self.schreib("Ideen.md", "Ideen\nmehr Schlaf\n")
        _, z = rufe("liste", self.a)
        alle = {e["pfad"]: e["anfang"] for o in z if "teil" in o for e in o["teil"]}
        self.assertEqual(alle["Ideen.md"], "mehr Schlaf")
        self.assertEqual(alle["Arbeit/Plan.md"], "Ein Plan mit Kaffee")
        self.schreib("Plan.md", "Plan für die Woche\n")
        _, z = rufe("liste", self.a)
        alle = {e["pfad"]: e["anfang"] for o in z if "teil" in o for e in o["teil"]}
        self.assertEqual(alle["Plan.md"], "Plan für die Woche")

    def test_dupliziere_ueberschreibt_nie(self):
        _, z1 = rufe("dupliziere", dict(self.a, pfad="Einkauf.md"))
        _, z2 = rufe("dupliziere", dict(self.a, pfad="Einkauf.md"))
        self.assertEqual((z1[0]["pfad"], z2[0]["pfad"]), ("Einkauf Kopie.md", "Einkauf Kopie 2.md"))
        with open(os.path.join(self.w, "Einkauf Kopie.md"), encoding="utf-8") as f:
            self.assertIn("- [x] Brot", f.read())

    def test_verschiebe(self):
        self.schreib("Arbeit/Einkauf.md", "anders")
        code, z = rufe("verschiebe", dict(self.a, pfad="Einkauf.md", nach="Arbeit"))
        self.assertEqual((code, z[0]["pfad"]), (0, "Arbeit/Einkauf 2.md"))
        with open(os.path.join(self.w, "Arbeit/Einkauf.md"), encoding="utf-8") as f:
            self.assertEqual(f.read(), "anders")  # nichts überschrieben
        code, z = rufe("verschiebe", dict(self.a, pfad="Arbeit/Plan.md", nach=""))
        self.assertEqual(z[0]["pfad"], "Plan.md")
        code, z = rufe("verschiebe", dict(self.a, pfad="Plan.md", nach="../.."))
        self.assertEqual(code, 1)
        self.assertIn("fehler", z[0])
        code, z = rufe("verschiebe", dict(self.a, pfad="Plan.md", nach="Gibtsnicht"))
        self.assertEqual(code, 1)

    def test_neuer_ordner(self):
        code, z = rufe("neuer_ordner", dict(self.a, name="Reisen"))
        self.assertEqual((code, z[0]["ordner"]), (0, "Reisen"))
        self.assertTrue(os.path.isdir(os.path.join(self.w, "Reisen")))
        code, z = rufe("neuer_ordner", dict(self.a, name="Reisen"))
        self.assertEqual(code, 1)
        code, z = rufe("neuer_ordner", dict(self.a, name="../draussen"))
        self.assertFalse(os.path.exists(os.path.join(self.tmp.name, "draussen")))

    def test_fehlender_ordner(self):
        code, z = rufe("liste", {"ordner": os.path.join(self.tmp.name, "gibtsnicht")})
        self.assertEqual(code, 0)
        self.assertTrue(z[-1].get("fehlt"))

    def test_suche(self):
        _, z = rufe("suche", dict(self.a, text="kaffee plan"))
        self.assertEqual([t["pfad"] for t in z[0]["treffer"]], ["Arbeit/Plan.md"])

    def test_neu_ueberschreibt_nie(self):
        _, z1 = rufe("neu", dict(self.a, titel="Idee"))
        _, z2 = rufe("neu", dict(self.a, titel="Idee"))
        self.assertEqual(z1[0]["pfad"], "Idee.md")
        self.assertEqual(z2[0]["pfad"], "Idee 2.md")

    def test_benennen(self):
        code, z = rufe("benenne", dict(self.a, pfad="Einkauf.md", titel="Plan B"))
        self.assertEqual(code, 0)
        self.assertTrue(os.path.exists(os.path.join(self.w, "Plan B.md")))
        self.assertFalse(os.path.exists(os.path.join(self.w, "Einkauf.md")))
        # Ziel vorhanden: freier Name statt Überschreiben
        self.schreib("Ziel.md", "bleibt")
        _, z = rufe("benenne", dict(self.a, pfad="Plan B.md", titel="Ziel"))
        self.assertNotEqual(z[0].get("pfad"), "Ziel.md")
        with open(os.path.join(self.w, "Ziel.md"), encoding="utf-8") as f:
            self.assertEqual(f.read(), "bleibt")

    def test_konfliktkopie(self):
        _, z = rufe("sichere", dict(self.a, pfad="Einkauf.md", text="meine Fassung"))
        self.assertIn("Konflikt", z[0]["pfad"])
        with open(os.path.join(self.w, z[0]["pfad"]), encoding="utf-8") as f:
            self.assertEqual(f.read(), "meine Fassung")

    def test_nichts_ausserhalb(self):
        for befehl, extra in [("benenne", {"pfad": "../x.md", "titel": "y"}), ("neu", {"unter": "../draussen"}), ("sichere", {"pfad": "../../etc/passwd", "text": ""})]:
            code, z = rufe(befehl, dict(self.a, **extra))
            self.assertEqual(code, 1, befehl)
            self.assertIn("fehler", z[0])
        self.assertFalse(os.path.exists(os.path.join(self.tmp.name, "draussen")))

    def test_relativer_ordner(self):
        code, z = rufe("liste", {"ordner": "Notizen"})
        self.assertEqual(code, 1)
        self.assertIn("voller Pfad", z[0]["fehler"])



class KonfliktBeimWechsel(unittest.TestCase):
    """W6: Wer mitten in einem Konflikt die Notiz wechselt, eine neue anlegt, umbenennt oder schließt,
    verliert seinen Text nicht – sofort() legt ihn als Kopie daneben."""

    def quelle(self, name):
        with open(os.path.join(APP, name), encoding="utf-8") as f:
            return f.read()

    def test_sofort_sichert_bei_konflikt(self):
        q = self.quelle("Notizen.qml")
        sofort = q[q.index("function sofort()"):q.index("function merkeStand()")]
        self.assertIn("datei.konflikt", sofort)
        self.assertIn("datei.sichereKopie(flaeche.text", sofort)
        # Jeder Weg weg von der offenen Notiz geht über sofort() (verlasse() ruft es zuerst)
        def rumpf(f):
            r = q[q.index("function %s(" % f):]
            return r[: r.index("\n    }\n")]
        self.assertLess(rumpf("verlasse").index("sofort()"), rumpf("verlasse").index("still.rufe"))
        for f in ["oeffne", "schliesse", "neu", "umbenenneDatei", "dupliziere", "verschiebe", "kopiereText"]:
            self.assertTrue("sofort()" in rumpf(f) or "verlasse()" in rumpf(f), f)
        with open(os.path.join(HIER, "..", "orchard", "notizen.qml"), encoding="utf-8") as f:
            self.assertIn("notizen.sofort()", f.read())

    def test_kopie_ueberschreibt_nichts(self):
        q = self.quelle("Datei.qml")
        k = q[q.index("function sichereKopie"):q.index("function aufPlatte")]
        self.assertIn('kopie.text() !== ""', k)
        self.assertLess(k.index("continue"), k.index("setText"))

    @unittest.skipUnless(shutil.which("node"), "node fehlt")
    def test_konflikt_name(self):
        js = self.quelle("Zeilen.js")
        js = js[js.index("function konfliktName"):]
        prog = js + """
const d = new Date(2026, 11, 21, 9, 5, 7);
console.log(JSON.stringify([konfliktName("/n/Plan.md", d, "Konflikt", 1), konfliktName("/n/Plan.md", d, "Konflikt", 2), konfliktName("/n.x/ohne", d, "conflict", 1)]));
"""
        r = subprocess.run(["node", "-e", prog], capture_output=True, text=True)
        self.assertEqual(json.loads(r.stdout), ["/n/Plan (Konflikt 2026-12-21 09-05-07).md", "/n/Plan (Konflikt 2026-12-21 09-05-07 2).md", "/n.x/ohne (conflict 2026-12-21 09-05-07).md"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
