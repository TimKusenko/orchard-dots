"""Prüft bin/orchard-alltag in Temp-Ordnern mit Attrappen für orchard-kalender und orchard-geschaeft.
Kein echtes Netz, keine echten Personendaten: alle Beispiel-Exporte sind hier erfunden."""
import datetime as dt
import json
import os
import shutil
import stat
import subprocess
import tempfile
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-alltag")
HEUTE = dt.date.today().isoformat()
MORGEN = (dt.date.today() + dt.timedelta(days=1)).isoformat()
GESTERN = (dt.date.today() - dt.timedelta(days=1)).isoformat()

# Attrappe für orchard-kalender: Antworten aus $HOME/kalender/<befehl>.json, Aufträge landen in $HOME/kalender/log.
KALENDER = r'''#!/usr/bin/env python3
import json, os, sys
d = os.path.join(os.environ["HOME"], "kalender")
roh = sys.stdin.read() if len(sys.argv) > 2 else ""
with open(os.path.join(d, "log"), "a") as f:
    f.write(json.dumps({"befehl": sys.argv[1], "auftrag": json.loads(roh or "{}")}) + "\n")
p = os.path.join(d, sys.argv[1] + ".json")
if os.path.exists(p):
    print(open(p).read().strip())
else:
    print(json.dumps({"ok": True}))
'''
GESCHAEFT = '#!/bin/sh\necho \'{"offen_cent": 12345, "ueberfaellig": 1, "wartungen_faellig": 2, "warnungen": []}\'\n'


class Grund(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="alltag-test-")
        cls.heim = os.path.join(cls.tmp, "heim")
        os.makedirs(cls.heim + "/bin")
        os.makedirs(cls.heim + "/kalender")
        for name, text in (("orchard-kalender", KALENDER), ("orchard-geschaeft", GESCHAEFT)):
            p = os.path.join(cls.heim, "bin", name)
            with open(p, "w") as f:
                f.write(text)
            os.chmod(p, 0o755)
        cls.env = dict(os.environ, HOME=cls.heim, XDG_DATA_HOME=cls.heim + "/.local/share", XDG_CONFIG_HOME=cls.heim + "/.config",
                       XDG_STATE_HOME=cls.heim + "/.local/state", ORCHARD_LANG="de",
                       PATH=cls.heim + "/bin:" + os.environ.get("PATH", "/usr/bin:/bin"))

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def kalender(self, befehl, antwort):
        with open(os.path.join(self.heim, "kalender", befehl + ".json"), "w") as f:
            json.dump(antwort, f)

    def kalender_log(self):
        try:
            with open(os.path.join(self.heim, "kalender", "log")) as f:
                return [json.loads(z) for z in f]
        except OSError:
            return []

    def ruf(self, befehl, auftrag=None, alle=False):
        p = subprocess.run([HELFER, befehl, "-"], input=json.dumps(auftrag or {}), capture_output=True, text=True, env=self.env,
                           timeout=120)
        zeilen = [json.loads(z) for z in p.stdout.splitlines() if z.strip()]
        self.assertTrue(zeilen, p.stderr)
        return zeilen if alle else zeilen[-1]


class Heute(Grund):
    def test_heute_sammelt_alles(self):
        self.kalender("ueberblick", {"termine": [
            {"uid": "a", "titel": "Zahnarzt", "beginn": HEUTE + "T09:00:00", "ende": HEUTE + "T10:00:00", "ganztag": False, "farbe": "#f00"},
            {"uid": "b", "titel": "Ausflug", "beginn": MORGEN, "ende": MORGEN, "ganztag": True, "farbe": "#0f0"}]})
        self.kalender("aufgaben", {"aufgaben": [
            {"uid": "x", "liste": "l", "titel": "Steuer", "faellig": GESTERN, "markiert": False, "erledigt": False},
            {"uid": "y", "liste": "l", "titel": "Milch", "faellig": "", "markiert": True, "erledigt": False},
            {"uid": "z", "liste": "l", "titel": "Später", "faellig": "2099-01-01", "markiert": False, "erledigt": False}]})
        notizen = os.path.join(self.heim, "Notizen")
        os.makedirs(notizen + "/Unter", exist_ok=True)
        for i, n in enumerate(("alt.md", "Unter/neu.md", "bild.png")):
            with open(os.path.join(notizen, n), "w") as f:
                f.write("# Titel\nErste Zeile %d\n" % i)
            os.utime(os.path.join(notizen, n), (1000 + i * 100, 1000 + i * 100))
        o = self.ruf("heute", {"notizen": notizen, "geschaeft": True})
        self.assertEqual(o["datum"], HEUTE)
        self.assertEqual([x["titel"] for x in o["termine"]], ["Zahnarzt"])
        self.assertEqual([x["titel"] for x in o["morgen"]], ["Ausflug"])
        self.assertEqual([x["titel"] for x in o["aufgaben"]], ["Steuer", "Milch"])
        self.assertEqual(o["ueberfaellig"], 1)
        self.assertEqual(o["offen"], 3)
        self.assertEqual([n["titel"] for n in o["notizen"]], ["neu", "alt"])
        self.assertEqual(o["notizen"][0]["anfang"], "Titel")
        self.assertEqual(o["geschaeft"]["offenCent"], 12345)

    def test_ohne_dienste(self):
        env = dict(self.env, PATH="/usr/bin:/bin")
        p = subprocess.run([HELFER, "heute", "-"], input="{}", capture_output=True, text=True, env=env, timeout=60)
        o = json.loads(p.stdout.splitlines()[-1])
        self.assertFalse(o["kalenderDa"])
        self.assertEqual(o["termine"], [])
        self.assertIsNone(o["geschaeft"])

    def test_falscher_auftrag(self):
        p = subprocess.run([HELFER, "heute", "-"], input="[1]", capture_output=True, text=True, env=self.env, timeout=60)
        self.assertEqual(p.returncode, 1)
        self.assertIn("fehler", json.loads(p.stdout))
        p = subprocess.run([HELFER, "gibtsnicht"], capture_output=True, text=True, env=self.env, timeout=60)
        self.assertEqual(p.returncode, 64)


if __name__ == "__main__":
    unittest.main(verbosity=1)
