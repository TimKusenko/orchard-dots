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

    def lies(self, rel):
        with open(os.path.join(self.w, rel), encoding="utf-8", newline="") as f:
            return f.read()

    def test_unterordner_auch_leer(self):
        code, z = rufe("neuer_ordner", dict(self.a, name="Kunden", unter="Arbeit"))
        self.assertEqual((code, z[-1]["ordner"]), (0, "Arbeit/Kunden"))
        code, z = rufe("neuer_ordner", dict(self.a, name="x", unter="../"))
        self.assertNotEqual(code, 0)
        os.makedirs(os.path.join(self.w, "Arbeit", "Anhänge"))
        _, z = rufe("liste", self.a)
        self.assertEqual(z[-1]["ordner"], ["Arbeit", "Arbeit/Kunden"])  # Anhang- und versteckte Ordner fehlen

    def test_umbenennen_zieht_verweise_mit(self):
        self.schreib("Idee.md", "Siehe [[Einkauf]], [[einkauf|die Liste]] und [[Einkauf#Milch]].\nNicht: [[Einkaufen]] und Einkauf\r\n")
        self.schreib("Arbeit/Plan.md", "Ein Plan mit Kaffee\n")
        code, z = rufe("benenne", dict(self.a, pfad="Einkauf.md", titel="Wocheneinkauf", verweise=True))
        self.assertEqual((code, z[-1]["pfad"], z[-1]["verweise"]), (0, "Wocheneinkauf.md", 1))
        self.assertEqual(self.lies("Idee.md"), "Siehe [[Wocheneinkauf]], [[Wocheneinkauf|die Liste]] und [[Wocheneinkauf#Milch]].\nNicht: [[Einkaufen]] und Einkauf\r\n")
        self.assertEqual(self.lies("Arbeit/Plan.md"), "Ein Plan mit Kaffee\n")
        # ohne verweise bleibt alles, wie es ist
        code, z = rufe("benenne", dict(self.a, pfad="Wocheneinkauf.md", titel="Einkauf"))
        self.assertEqual(z[-1]["verweise"], 0)
        self.assertIn("[[Wocheneinkauf]]", self.lies("Idee.md"))

    def test_verlauf_zieht_beim_umbenennen_mit(self):
        os.makedirs(os.path.join(self.w, ".verlauf", "Einkauf.md"))
        self.schreib(".verlauf/Einkauf.md/1.md", "alt")
        rufe("benenne", dict(self.a, pfad="Einkauf.md", titel="Markt"))
        self.assertEqual(self.lies(".verlauf/Markt.md/1.md"), "alt")
        rufe("verschiebe", dict(self.a, pfad="Markt.md", nach="Arbeit"))
        self.assertEqual(self.lies(".verlauf/Arbeit/Markt.md/1.md"), "alt")

    def test_erstes_bild_fuer_galerie(self):
        self.schreib("Reise.md", "# Reise\n\n![Strand](Anh%C3%A4nge/strand.jpg)\n![x](https://a.b/c.png)\n")
        self.schreib("Netz.md", "![x](https://a.b/c.png)\n![[foto.webp|200]]\n")
        _, z = rufe("liste", self.a)
        n = {e["titel"]: e for t in z if "teil" in t for e in t["teil"]}
        self.assertEqual((n["Reise"]["bild"], n["Netz"]["bild"], n["Einkauf"]["bild"]), ("Anh%C3%A4nge/strand.jpg", "foto.webp", ""))

    def test_suche_titel_zuerst_und_lesbare_stelle(self):
        self.schreib("Kaffee.md", "Bohnen\n")
        self.schreib("Notiz.md", "## Wichtig\nMehr **Kaffee** kaufen, Kaffee!\n")
        _, z = rufe("suche", dict(self.a, text="kaffee"))
        t = z[-1]["treffer"]
        self.assertEqual(t[0]["pfad"], "Kaffee.md")
        self.assertEqual([x["pfad"] for x in t[1:]], ["Notiz.md", "Arbeit/Plan.md"])  # zwei Treffer vor einem
        self.assertEqual(t[1]["stelle"], "Mehr Kaffee kaufen, Kaffee!")

    def test_tagesnotiz_holen_oder_anlegen(self):
        code, z = rufe("tagesnotiz", dict(self.a, unter="Tagebuch", titel="2026-12-27", inhalt="# Sonntag\n\n"))
        self.assertEqual((code, z[-1]["pfad"], z[-1]["neu"]), (0, "Tagebuch/2026-12-27.md", True))
        self.schreib("Tagebuch/2026-12-27.md", "# Sonntag\n\nschon geschrieben\n")
        code, z = rufe("tagesnotiz", dict(self.a, unter="Tagebuch", titel="2026-12-27", inhalt="# neu\n"))
        self.assertEqual((code, z[-1]["neu"]), (0, False))
        self.assertEqual(self.lies("Tagebuch/2026-12-27.md"), "# Sonntag\n\nschon geschrieben\n")  # nie überschrieben

    def test_export_html(self):
        os.makedirs(os.path.join(self.w, "Anhänge"))
        with open(os.path.join(self.w, "Anhänge", "a.png"), "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\nxx")
        self.schreib("Bericht.md", "---\ntags: [x]\n---\n# Bericht <b>\n\nText **fett**, *schräg*, `a<b`, <u>unter</u>, <span style=\"color:#e5484d\">rot</span> und <script>x</script>.\n\n- eins\n  - zwei\n- [x] erledigt\n1. erst\n\n> Zitat\n\n```py\nprint(\"<hi>\")\n```\n\n| A | B |\n| - | - |\n| 1 | [[Plan\\|P]] |\n\n<details>\n<summary>Mehr</summary>\n\ninnen\n</details>\n\n![Bild](Anh%C3%A4nge/a.png) [Netz](https://a.b) [böse](javascript:alert(1))\n")
        ziel = os.path.join(self.tmp.name, "aus")
        os.makedirs(ziel)
        code, z = rufe("export_html", {"notiz": os.path.join(self.w, "Bericht.md"), "ziel": ziel, "titel": "Bericht"})
        self.assertEqual(code, 0, z)
        with open(z[-1]["pfad"], encoding="utf-8") as f:
            t = f.read()
        self.assertTrue(z[-1]["pfad"].endswith("Bericht.html"))
        for teil in ['<h1 id="bericht-b">Bericht &lt;b&gt;</h1>', "<strong>fett</strong>", "<em>schräg</em>", "<code>a&lt;b</code>", "<u>unter</u>", '<span style="color:#e5484d">rot</span>', "&lt;script&gt;x&lt;/script&gt;",
                     "<ul>\n<li>eins\n<ul>\n<li>zwei\n</li></ul>", 'checked> erledigt', "<ol>", "<blockquote><p>Zitat</p></blockquote>", '<pre><code class="sprache-py">print(&quot;&lt;hi&gt;&quot;)</code></pre>',
                     "<th>A</th>", "<details>", "<summary>Mehr</summary>", 'src="data:image/png;base64,', '<a href="https://a.b">Netz</a>', '<a href="#">böse</a>']:
            self.assertIn(teil, t)
        self.assertNotIn("tags: [x]", t)
        self.assertNotIn("<script>", t)
        code, z = rufe("export_html", {"notiz": os.path.join(self.w, "Bericht.md"), "ziel": ziel})
        self.assertTrue(z[-1]["pfad"].endswith("Bericht 2.html"))  # nie überschreiben

    def test_import_markdown_mit_bildern(self):
        q = os.path.join(self.tmp.name, "quelle")
        os.makedirs(os.path.join(q, "bilder"))
        with open(os.path.join(q, "bilder", "x y.png"), "wb") as f:
            f.write(b"png")
        with open(os.path.join(q, "Einkauf.md"), "w", encoding="utf-8") as f:
            f.write("# Fremd\n![a](bilder/x%20y.png) ![b](https://a.b/c.png) ![c](fehlt.png)\n")
        with open(os.path.join(q, "bild.png"), "wb") as f:
            f.write(b"x")
        code, z = rufe("importiere", dict(self.a, unter="Arbeit", pfade=[os.path.join(q, "Einkauf.md"), os.path.join(q, "bild.png")]))
        self.assertEqual((code, z[-1]["pfade"], z[-1]["uebersprungen"]), (0, ["Arbeit/Einkauf.md"], 1))
        self.assertEqual(self.lies("Arbeit/Einkauf.md"), "# Fremd\n![a](Anh%C3%A4nge/x%20y.png) ![b](https://a.b/c.png) ![c](fehlt.png)\n")
        with open(os.path.join(self.w, "Arbeit", "Anhänge", "x y.png"), "rb") as f:
            self.assertEqual(f.read(), b"png")
        code, z = rufe("importiere", dict(self.a, pfade=[os.path.join(q, "Einkauf.md")]))
        self.assertEqual(z[-1]["pfade"], ["Einkauf 2.md"])  # die vorhandene Einkauf.md bleibt
        self.assertIn("Milch", self.lies("Einkauf.md"))

    def test_drucken_mit_lp_attrappe(self):
        bin_ = os.path.join(self.tmp.name, "bin")
        os.makedirs(bin_)
        protokoll = os.path.join(self.tmp.name, "lp.txt")
        with open(os.path.join(bin_, "lp"), "w") as f:
            f.write("#!/bin/sh\nfor a; do last=$a; done\nhead -c 8 \"$last\" > %s\necho \"$@\" >> %s\n" % (protokoll, protokoll))
        os.chmod(os.path.join(bin_, "lp"), 0o755)
        seite = os.path.join(self.tmp.name, "s.jpg")
        with open(seite, "wb") as f:  # kleinstes JPEG mit SOF0 (1×1, grau)
            f.write(bytes.fromhex("ffd8ffc0000b080001000101011100ffd9"))
        r = subprocess.run([sys.executable, HELFER, "pdf", "-"], input=json.dumps({"seiten": [seite], "drucken": True, "name": "Plan"}), capture_output=True, text=True, env=dict(os.environ, PATH=bin_ + os.pathsep + "/usr/bin:/bin", ORCHARD_LANG="de"))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        with open(protokoll) as f:
            t = f.read()
        self.assertTrue(t.startswith("%PDF-1.4"))
        self.assertIn("-t Plan --", t)
        self.assertFalse(os.path.exists(seite))
        r = subprocess.run([sys.executable, HELFER, "pdf", "-"], input=json.dumps({"seiten": [seite], "drucken": True}), capture_output=True, text=True, env=dict(os.environ, PATH="/nirgends", ORCHARD_LANG="de"))
        self.assertNotEqual(r.returncode, 0)

    def test_versionsverlauf(self):
        code, z = rufe("verlauf_sichere", dict(self.a, pfad="Einkauf.md"))
        self.assertEqual((code, z[-1]["neu"]), (0, True))
        code, z = rufe("verlauf_sichere", dict(self.a, pfad="Einkauf.md"))
        self.assertEqual(z[-1]["neu"], False)  # gleicher Stand: keine zweite Fassung
        code, z = rufe("verlauf_sichere", dict(self.a, pfad="Einkauf.md", text="# Einkauf\n\n- [ ] Käse\n"))
        self.assertEqual(z[-1]["neu"], True)
        code, z = rufe("verlauf", dict(self.a, pfad="Einkauf.md"))
        f = z[-1]["fassungen"]
        self.assertEqual(len(f), 2)
        self.assertEqual(f[0]["anfang"], "Käse")  # neueste zuerst
        code, z = rufe("verlauf_lies", dict(self.a, pfad="Einkauf.md", fassung=f[1]["fassung"]))
        self.assertEqual(z[-1]["text"], "# Einkauf\n\n- [ ] Milch\n- [x] Brot\n")
        self.assertEqual(self.lies("Einkauf.md"), "# Einkauf\n\n- [ ] Milch\n- [x] Brot\n")  # die Notiz selbst bleibt
        # der Verlauf taucht nicht als Notiz auf
        _, z = rufe("liste", self.a)
        self.assertFalse(any(".verlauf" in e["pfad"] for t in z if "teil" in t for e in t["teil"]))
        self.assertNotIn(".verlauf", z[-1]["ordner"])
        # nichts außerhalb lesen
        code, z = rufe("verlauf_lies", dict(self.a, pfad="Einkauf.md", fassung="../../Einkauf.md"))
        self.assertNotEqual(code, 0)
        code, z = rufe("verlauf", dict(self.a, pfad=".verlauf/Einkauf.md/x.md"))
        self.assertNotEqual(code, 0)

    def test_verlauf_ausduennen(self):
        d = os.path.join(self.w, ".verlauf", "Einkauf.md")
        os.makedirs(d)
        for tag in range(1, 4):
            for stunde in range(3):
                with open(os.path.join(d, "202001%02d-%02d0000.md" % (tag, stunde)), "w") as f:
                    f.write("alt %d %d" % (tag, stunde))
        rufe("verlauf_sichere", dict(self.a, pfad="Einkauf.md"))
        namen = sorted(os.listdir(d))
        self.assertEqual(len(namen), 4)  # je alter Tag die letzte, dazu die neue
        self.assertEqual(namen[:3], ["20200101-020000.md", "20200102-020000.md", "20200103-020000.md"])

    def test_ordner_benennen_nie_ueberschreiben(self):
        os.makedirs(os.path.join(self.w, "Schule"))
        code, z = rufe("ordner_benennen", dict(self.a, pfad="Arbeit", name="Schule"))
        self.assertEqual(code, 1)
        self.assertIn("gibt es schon", z[0]["fehler"])
        code, z = rufe("ordner_benennen", dict(self.a, pfad="Arbeit", name="Beruf"))
        self.assertEqual((code, z[0]["ordner"]), (0, "Beruf"))
        self.assertTrue(os.path.isfile(os.path.join(self.w, "Beruf", "Plan.md")))
        code, z = rufe("ordner_benennen", dict(self.a, pfad="../", name="x"))
        self.assertEqual(code, 1)

    def test_geloescht_nur_aus_diesem_ordner(self):
        daten = os.path.join(self.tmp.name, "daten")
        t = os.path.join(daten, "Trash")
        os.makedirs(os.path.join(t, "files"))
        os.makedirs(os.path.join(t, "info"))

        def lege(name, ursprung, zeit, text="# Alt\n\nWeg damit\n"):
            with open(os.path.join(t, "files", name), "w", encoding="utf-8") as f:
                f.write(text)
            with open(os.path.join(t, "info", name + ".trashinfo"), "w", encoding="utf-8") as f:
                f.write("[Trash Info]\nPath=%s\nDeletionDate=%s\n" % (__import__("urllib.parse").parse.quote(ursprung), zeit))
        lege("Alt.md", os.path.join(os.path.realpath(self.w), "Arbeit", "Alt Notiz.md"), "2026-12-20T10:00:00")
        lege("Neu.md", os.path.join(os.path.realpath(self.w), "Neu.md"), "2026-12-24T10:00:00")
        lege("Fremd.md", "/anderswo/Fremd.md", "2026-12-24T11:00:00")
        lege("bild.png", os.path.join(os.path.realpath(self.w), "bild.png"), "2026-12-24T11:00:00")
        r = subprocess.run([sys.executable, HELFER, "geloescht", "-"], input=json.dumps(self.a), capture_output=True, text=True, env=dict(os.environ, ORCHARD_LANG="de", XDG_DATA_HOME=daten))
        g = json.loads(r.stdout)["geloescht"]
        self.assertEqual([x["titel"] for x in g], ["Neu", "Alt Notiz"])
        self.assertEqual(g[1]["pfad"], "Arbeit/Alt Notiz.md")
        self.assertEqual(g[1]["anfang"], "Weg damit")
        # außerhalb der Tonne wird nichts zurückgeholt oder gelöscht
        r = subprocess.run([sys.executable, HELFER, "vernichte", "-"], input=json.dumps(dict(self.a, tonne=os.path.join(self.w, "Einkauf.md"))), capture_output=True, text=True, env=dict(os.environ, ORCHARD_LANG="de", XDG_DATA_HOME=daten))
        self.assertEqual(r.returncode, 1)
        self.assertTrue(os.path.isfile(os.path.join(self.w, "Einkauf.md")))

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

    def test_vorschau_ohne_html(self):
        self.schreib("Farbe.md", "<details>\n<summary>Mehr</summary>\n\nText <u>unter</u> <span style=\"color:#e5484d\">rot</span>\n</details>\n")
        _, z = rufe("liste", self.a)
        n = next(e for t in z if "teil" in t for e in t["teil"] if e["titel"] == "Farbe")
        self.assertEqual(n["anfang"], "Mehr Text unter rot")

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



class Eigenschaften(unittest.TestCase):
    """Kopfdaten (Symbol, Titelbild, Eigenschaften) lesen und atomar setzen – Rest bleibt unberührt."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.w = os.path.join(self.tmp.name, "Notizen")
        os.makedirs(os.path.join(self.w, "Projekte"))
        with open(os.path.join(self.w, "Projekte", "Plan.md"), "w", encoding="utf-8") as f:
            f.write("---\nsymbol: 🚀\ntags:\n  - a\n  - b\nstatus: offen\n---\n# Plan\n\nText.\n")

    def tearDown(self):
        self.tmp.cleanup()

    def text(self):
        with open(os.path.join(self.w, "Projekte", "Plan.md"), encoding="utf-8") as f:
            return f.read()

    def test_liste_zeigt_symbol_und_eigenschaften(self):
        code, aus = rufe("liste", {"ordner": self.w})
        self.assertEqual(code, 0)
        n = [e for t in aus if "teil" in t for e in t["teil"] if e["pfad"] == "Projekte/Plan.md"][0]
        self.assertEqual(n["symbol"], "🚀")
        self.assertEqual(n["eigen"]["status"], "offen")
        self.assertEqual(n["eigen"]["tags"], "a, b")

    def test_setzen_aendern_entfernen(self):
        code, _ = rufe("eigenschaft", {"ordner": self.w, "pfad": "Projekte/Plan.md", "schluessel": "status", "wert": "fertig"})
        self.assertEqual(code, 0)
        self.assertIn("status: fertig\n", self.text())
        self.assertTrue(self.text().endswith("---\n# Plan\n\nText.\n"))
        rufe("eigenschaft", {"ordner": self.w, "pfad": "Projekte/Plan.md", "schluessel": "zeit", "wert": "10:30"})
        self.assertIn('zeit: "10:30"', self.text())
        rufe("eigenschaft", {"ordner": self.w, "pfad": "Projekte/Plan.md", "schluessel": "neu", "wert": "", "leer": True})
        self.assertIn("\nneu:\n", self.text())
        rufe("eigenschaft", {"ordner": self.w, "pfad": "Projekte/Plan.md", "schluessel": "status", "wert": ""})
        self.assertNotIn("status", self.text())
        self.assertIn("  - b\n", self.text())

    def test_kein_ausbruch_aus_dem_ordner(self):
        code, _ = rufe("eigenschaft", {"ordner": self.w, "pfad": "../x.md", "schluessel": "a", "wert": "b"})
        self.assertNotEqual(code, 0)
        self.assertFalse(os.path.exists(os.path.join(self.tmp.name, "x.md")))

    def test_oberflaeche_verdrahtet(self):
        with open(os.path.join(HIER, "..", "orchard", "apps", "notizen", "Notizen.qml"), encoding="utf-8") as f:
            n = f.read()
        for stueck in ("Seitenbaum {", "Datenbank {", "function setzeKopf", "Kopf.setze(", "\"eigenschaft\"", "papierFarbe", "notizen.aufbau"):
            self.assertIn(stueck, n)
        with open(os.path.join(HIER, "..", "orchard", "standard.json"), encoding="utf-8") as f:
            std = json.load(f)
        self.assertEqual(std["notizen"]["aufbau"], "baum")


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
        self.assertIn("datei.sichereKopie(editor.md", sofort)
        # Jeder Weg weg von der offenen Notiz geht über sofort() (verlasse() ruft es zuerst)
        def rumpf(f):
            r = q[q.index("function %s(" % f):]
            return r[: r.index("\n    }\n")]
        self.assertLess(rumpf("verlasse").index("sofort()"), rumpf("verlasse").index("still.rufe"))
        for f in ["oeffne", "schliesse", "neu", "umbenenneDatei", "dupliziere", "verschiebe", "kopiereText"]:
            self.assertTrue("sofort()" in rumpf(f) or "verlasse()" in rumpf(f), f)
        with open(os.path.join(HIER, "..", "orchard", "notizen.qml"), encoding="utf-8") as f:
            self.assertIn("notizen.beenden()", f.read())
        self.assertIn("sofort()", rumpf("beenden"))

    def test_absturz_waechter(self):
        q = self.quelle("Notizen.qml")
        # Die offene Notiz steht synchron auf der Platte, bevor der Editor sie setzt
        o = q[q.index("function oeffne("):]
        o = o[: o.index("\n    }\n")]
        self.assertLess(o.index("wacheSchreiben(rel)"), o.index("editor.setze(t)"))
        self.assertIn("blockWrites: true", q[q.index("id: wache"):q.index("id: vorlog")])
        # Sauberes Ende leert den Wächter; ein Absturz (orchard-app schreibt das Signal) schaltet die Notiz einfach
        b = q[q.index("function beenden("):]
        self.assertIn('wacheSchreiben("")', b[: b.index("\n    }\n")])
        self.assertIn("onAboutToQuit", q)
        self.assertIn("abgestürzt (Signal", q)
        with open(os.path.join(HIER, "..", "bin", "orchard-app"), encoding="utf-8") as f:
            app = f.read()
        self.assertIn("abgestürzt (Signal", app)
        self.assertIn('mv -f "$log" "$zustand/$name.vorher.log"', app)
        self.assertIn("coredumpctl info", app)
        self.assertNotIn("exec qs", app)
        self.assertIn("von außen beendet", app)  # TERM von außen ist kein Absturz, steht aber im Log
        self.assertIn('-le 192', app)  # Exit-Code 255 (Sitzung weg) ist kein Signal
        # Einfache Ansicht leert erst ganz (sonst erbt der Text das 1-px-Format des Kopf-Absatzes)
        e = self.quelle("Editor.qml")
        v = e[e.index("function voll("):]
        self.assertLess(v.index("flaeche.clear()"), v.index('flaeche.text = "\\n" + md'))

    def test_editor_nutzt_vorhandene_schnittstellen(self):
        # Sprache kennt „deutsch“ (kein „de“); Eigenschaften mit Unterstrich bekommen keinen on…Changed-Handler
        for name in ["Editor.qml", "Notizen.qml", "PdfDruck.qml", "Suchleiste.qml", "Gliederung.qml"]:
            q = self.quelle(name)
            self.assertIsNone(re.search(r"Sprache\.de\b", q), name)
            self.assertIsNone(re.search(r"\bon_[A-Za-z]+Changed\s*:", q), name)
        q = self.quelle("Editor.qml")
        self.assertIn("Platzhalter", q[q.index("function _ersetzeZeilen("):q.index("function _setzeZeilen(")])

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


class Editorhilfen(unittest.TestCase):
    """Einfügen, Anhänge, Rückverweise, Export als Markdown und PDF."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.w = os.path.join(self.tmp.name, "Notizen")
        os.makedirs(os.path.join(self.w, "Arbeit"))
        self.schreib("Plan.md", "# Plan\n![Foto](Anhänge/foto%201.png)\n![weg](https://a.b/c.png)\n")
        self.schreib("Arbeit/Idee.md", "Siehe [[Plan]] und mehr\n")
        self.schreib("Alias.md", "Text [[plan|der Plan]]\n")
        self.schreib("Fremd.md", "[[Planung]] zählt nicht\n")
        os.makedirs(os.path.join(self.w, "Anhänge"))
        with open(os.path.join(self.w, "Anhänge", "foto 1.png"), "wb") as f:
            f.write(b"\x89PNG-test")

    def tearDown(self):
        self.tmp.cleanup()

    def schreib(self, rel, text):
        with open(os.path.join(self.w, rel), "w", encoding="utf-8") as f:
            f.write(text)

    def modul(self):
        import importlib.machinery
        import importlib.util
        lader = importlib.machinery.SourceFileLoader("orchard_notizen", HELFER)
        m = importlib.util.module_from_spec(importlib.util.spec_from_loader("orchard_notizen", lader))
        lader.exec_module(m)
        return m

    def test_rueckverweise(self):
        code, z = rufe("rueckverweise", {"ordner": self.w, "pfad": "Plan.md"})
        self.assertEqual(code, 0)
        self.assertEqual(sorted(v["pfad"] for v in z[0]["verweise"]), ["Alias.md", "Arbeit/Idee.md"])
        self.assertIn("Siehe", next(v["stelle"] for v in z[0]["verweise"] if v["titel"] == "Idee"))

    def test_anhaenge_ordner_ist_kein_notizordner(self):
        _, z = rufe("liste", {"ordner": self.w})
        self.assertEqual(z[-1]["ordner"], ["Arbeit"])

    def test_anhang_kopiert_bilder(self):
        bild = os.path.join(self.tmp.name, "Urlaub am See.png")
        with open(bild, "wb") as f:
            f.write(b"\x89PNG")
        andere = os.path.join(self.tmp.name, "Liste.md")
        open(andere, "w").close()
        code, z = rufe("anhang", {"notiz": os.path.join(self.w, "Arbeit", "Idee.md"), "pfade": [bild, andere], "anhang": "Anhänge"})
        self.assertEqual(code, 0)
        self.assertEqual(z[0]["markdown"], "![Urlaub am See](Anhänge/Urlaub%20am%20See.png)\n[[Liste]]")
        self.assertTrue(os.path.isfile(os.path.join(self.w, "Arbeit", "Anhänge", "Urlaub am See.png")))
        # zweimal: nie überschreiben
        _, z = rufe("anhang", {"notiz": os.path.join(self.w, "Arbeit", "Idee.md"), "pfade": [bild], "anhang": "Anhänge"})
        self.assertEqual(z[0]["markdown"], "![Urlaub am See](Anhänge/Urlaub%20am%20See%202.png)")

    def test_anhang_kopiert_dateien(self):
        pdf = os.path.join(self.tmp.name, "Rechnung März.pdf")
        with open(pdf, "wb") as f:
            f.write(b"%PDF-1.4 probe")
        for erwartet in ("Rechnung März.pdf", "Rechnung März 2.pdf"):
            code, z = rufe("anhang", {"notiz": os.path.join(self.w, "Plan.md"), "pfade": [pdf], "anhang": "Anhänge"})
            self.assertEqual(code, 0)
            self.assertEqual(z[0]["markdown"], "[%s](Anhänge/%s)" % (erwartet, erwartet.replace(" ", "%20")))
            with open(os.path.join(self.w, "Anhänge", erwartet), "rb") as f:
                self.assertEqual(f.read(), b"%PDF-1.4 probe")

    def test_export_md_mit_bildern(self):
        ziel = os.path.join(self.tmp.name, "raus")
        os.makedirs(ziel)
        for _ in range(2):
            code, z = rufe("export_md", {"notiz": os.path.join(self.w, "Plan.md"), "ziel": ziel})
            self.assertEqual(code, 0)
        self.assertEqual(sorted(os.listdir(ziel)), ["Anhänge", "Plan 2.md", "Plan.md"])
        self.assertEqual(os.listdir(os.path.join(ziel, "Anhänge")), ["foto 1.png"])
        with open(os.path.join(ziel, "Plan.md"), encoding="utf-8") as f:
            self.assertEqual(f.read(), "# Plan\n![Foto](Anhänge/foto%201.png)\n![weg](https://a.b/c.png)\n")

    def test_html_zu_markdown(self):
        m = self.modul()
        h = '<h2>Titel</h2><p>Ein <b>fettes</b> und <a href="https://x.de">Link</a>.</p><ul><li>eins<ul><li>tief</li></ul></li></ul><script>weg()</script><table><tr><th>A</th><th>B</th></tr><tr><td>1</td><td>2|3</td></tr></table><pre>code\n  zeile</pre>'
        self.assertEqual(m.html_zu_markdown(h), "## Titel\n\nEin **fettes** und [Link](https://x.de).\n\n- eins\n  - tief\n\n| A | B |\n| --- | --- |\n| 1 | 2\\|3 |\n\n```\ncode\n  zeile\n```")

    def test_pdf(self):
        # kleinstes gültiges JPEG-Kopfstück reicht für Größe und Aufbau
        jpeg = b"\xff\xd8\xff\xc0\x00\x11\x08\x04\x63\x03\x1a\x03\x01\x22\x00" + b"\x00" * 40 + b"\xff\xd9"
        seiten = []
        for i in range(2):
            p = os.path.join(self.tmp.name, f"s{i}.jpg")
            with open(p, "wb") as f:
                f.write(jpeg)
            seiten.append(p)
        code, z = rufe("pdf", {"seiten": seiten, "ziel": self.tmp.name, "name": "Plan: neu"})
        self.assertEqual(code, 0)
        with open(z[0]["pfad"], "rb") as f:
            d = f.read()
        self.assertTrue(d.startswith(b"%PDF-1.4") and d.rstrip().endswith(b"%%EOF"))
        self.assertIn(b"/Count 2", d)
        self.assertIn(b"/Width 794 /Height 1123", d)
        # Querverweise zeigen genau auf die Objekte
        xref = int(d[d.rindex(b"startxref") + 10 :].split()[0])
        anzahl = int(d[d.rindex(b"/Size") + 6 :].split()[0])
        self.assertEqual(anzahl, 9)
        eintraege = d[xref:].split(b"\n")[3:3 + anzahl - 1]
        for n, e in enumerate(eintraege, 1):
            self.assertTrue(d[int(e[:10]) :].startswith(b"%d 0 obj" % n), n)
        self.assertEqual(os.path.basename(z[0]["pfad"]), "Plan neu.pdf")
        self.assertFalse(any(os.path.exists(p) for p in seiten))  # Seitenbilder aufgeräumt


if __name__ == "__main__":
    unittest.main(verbosity=1)
