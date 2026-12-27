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


class MitKalender(Grund):
    """Projekte und Tagesplan gegen den echten orchard-kalender (eigene Temp-Ordner)."""

    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        p = os.path.join(cls.heim, "bin", "orchard-kalender")
        os.remove(p)
        os.symlink(os.path.realpath(os.path.join(HIER, "..", "bin", "orchard-kalender")), p)

    def kal(self, befehl, auftrag=None):
        p = subprocess.run(["orchard-kalender", befehl, "-"], input=json.dumps(auftrag or {}), capture_output=True, text=True,
                           env=self.env, timeout=60)
        return json.loads(p.stdout.splitlines()[-1])

    def test_projekte_sind_listen_des_kalenders(self):
        o = self.ruf("projekt_neu", {"name": "Umzug", "ziel": "2030-05-01", "notiz": "Kisten"})
        self.assertTrue(o["ok"])
        pid = o["id"]
        self.assertTrue(any(k["id"] == pid and k["aufgaben"] for k in self.kal("kalender")["kalender"]))
        for titel, faellig in (("Kartons", GESTERN), ("Makler", "")):
            self.assertTrue(self.kal("aufgabe", {"liste": pid, "titel": titel, "faellig": faellig})["ok"])
        uid = next(x["uid"] for x in self.kal("aufgaben", {"liste": pid})["aufgaben"] if x["titel"] == "Makler")
        self.kal("erledigt", {"liste": pid, "uid": uid, "an": True})
        p = next(x for x in self.ruf("projekte")["projekte"] if x["id"] == pid)
        self.assertEqual((p["offen"], p["erledigt"], p["ueberfaellig"], p["naechste"]), (1, 1, 1, "Kartons"))
        self.assertEqual((p["ziel"], p["notiz"]), ("2030-05-01", "Kisten"))
        self.ruf("projekt_aendere", {"id": pid, "name": "Umzug 2030", "archiviert": True})
        self.assertFalse(any(x["id"] == pid for x in self.ruf("projekte")["projekte"]))
        p = next(x for x in self.ruf("projekte", {"archivierte": True})["projekte"] if x["id"] == pid)
        self.assertEqual((p["name"], p["archiviert"]), ("Umzug 2030", True))
        self.assertIn("fehler", self.ruf("projekt_neu", {"name": "  "}))
        self.assertIn("fehler", self.ruf("projekt_aendere", {"id": pid, "ziel": "morgen"}))
        self.ruf("projekt_loesche", {"id": pid})
        self.assertFalse(any(k["id"] == pid for k in self.kal("kalender")["kalender"]))
        with open(self.heim + "/.local/share/orchard/alltag/projekte.json") as f:
            self.assertNotIn(pid, json.load(f))

    def test_tagesplan_bloecke_im_kalender(self):
        liste = next(k["id"] for k in self.kal("kalender")["kalender"] if k["aufgaben"])
        auid = self.kal("aufgabe", {"liste": liste, "titel": "Bericht schreiben"})["uid"]
        self.assertEqual(self.ruf("plan", {"datum": HEUTE})["planKalender"], "")  # nur lesen legt nichts an
        o = self.ruf("block", {"datum": HEUTE, "von": "09:00", "bis": "10:30", "titel": "Fokus", "erinnerung": 5,
                               "aufgabe": {"liste": liste, "uid": auid, "titel": "Bericht schreiben"}})
        self.assertTrue(o["ok"])
        uid, pid = o["uid"], o["kalender"]
        plan = self.ruf("plan", {"datum": HEUTE})
        self.assertEqual(plan["planKalender"], pid)
        b = next(x for x in plan["termine"] if x["uid"] == uid)
        self.assertTrue(b["block"])
        self.assertEqual((b["beginn"][11:16], b["ende"][11:16], b["erinnerung"]), ("09:00", "10:30", [5]))
        self.assertEqual(b["aufgabe"]["uid"], auid)
        self.assertNotIn(auid, [x["uid"] for x in plan["offen"]])  # schon eingeplant
        # Der Kalender sieht den Block als Termin (und erinnert dafür).
        self.assertTrue(any(x["uid"] == uid for x in self.kal("termine", {"von": HEUTE, "bis": MORGEN})["termine"]))
        # Abhaken hakt die Aufgabe mit ab.
        self.ruf("block_erledigt", {"uid": uid, "an": True})
        self.assertTrue(next(x for x in self.kal("aufgaben", {"liste": liste})["aufgaben"] if x["uid"] == auid)["erledigt"])
        self.assertTrue(next(x for x in self.ruf("plan", {"datum": HEUTE})["termine"] if x["uid"] == uid)["erledigt"])
        # Verschieben behält die UID und legt keinen zweiten Kalender an.
        o2 = self.ruf("block", {"datum": HEUTE, "uid": uid, "von": "14:00", "bis": "13:00", "titel": "Fokus"})
        self.assertEqual((o2["uid"], o2["kalender"]), (uid, pid))
        b = next(x for x in self.ruf("plan", {"datum": HEUTE})["termine"] if x["uid"] == uid)
        self.assertEqual((b["beginn"][11:16], b["ende"][11:16]), ("14:00", "14:30"))
        self.assertEqual(sum(1 for k in self.kal("kalender")["kalender"] if k["name"] == "Tagesplan"), 1)
        self.assertIn("fehler", self.ruf("block", {"datum": HEUTE, "von": "25:00", "bis": "26:00"}))
        self.ruf("block_loesche", {"uid": uid})
        self.assertFalse(any(x["uid"] == uid for x in self.ruf("plan", {"datum": HEUTE})["termine"]))
        modus = stat.S_IMODE(os.stat(self.heim + "/.local/share/orchard/alltag").st_mode)
        self.assertEqual(modus, 0o700)
        self.assertEqual(stat.S_IMODE(os.stat(self.heim + "/.local/share/orchard/alltag/plan.json").st_mode), 0o600)


if __name__ == "__main__":
    unittest.main(verbosity=1)
