#!/usr/bin/env python3
"""Tests für Welle 10 der Musik-App (mu10): „Jetzt hören“ mit zuletzt gehörten Titeln und Zahlen, Sender ändern,
und wie „orchard-musik befehl“ mit falscher Eingabe und ohne laufenden Dienst umgeht. Alles im Temp-Ordner,
kein echter Dienst, kein Netz."""
import importlib.machinery
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROGRAMM = WURZEL + "/bin/orchard-musik"


def lade(name, pfad):
    lader = importlib.machinery.SourceFileLoader(name, pfad)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, lader))
    lader.exec_module(m)
    return m


def umgebung(tmp):
    heim = tmp + "/heim"
    os.makedirs(heim + "/.config/orchard", exist_ok=True)
    return dict(os.environ, HOME=heim, XDG_CONFIG_HOME=heim + "/.config", XDG_STATE_HOME=heim + "/.local/state",
                XDG_DATA_HOME=heim + "/.local/share", XDG_CACHE_HOME=heim + "/.cache", XDG_RUNTIME_DIR=tmp + "/lauf", ORCHARD_LANG="de")


class JetztHoeren(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        os.environ.update(umgebung(cls.tmp))
        cls.m = lade("orchard_musik_app_probe", PROGRAMM)
        cls.d = cls.m.Dienst()

    @classmethod
    def tearDownClass(cls):
        cls.d.arbeit.shutdown(wait=True)
        cls.d.m.db.close()
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def setUp(self):
        d = self.d
        for t in ("titel", "alben", "offline"):
            d.m.tue(f"DELETE FROM {t}")
        sp = "INSERT INTO titel(id, quelle, titel, kuenstler, kuenstler_id, album, album_id, dauer, zuletzt) VALUES(?,?,?,?,?,?,?,?,?)"
        d.m.tue(sp, "lokal:1", "lokal", "Bahnsteig", "Die Pendler", "k1", "Linie 9", "a1", 96, 100)
        d.m.tue(sp, "lokal:2", "lokal", "Heimweg", "Die Pendler", "k1", "Linie 9", "a1", 124, 300)
        d.m.tue(sp, "lokal:3", "lokal", "Scherben", "Mira Sand", "k2", "Glas", "a2", 145, 0)
        d.m.tue(sp, "lokal:4", "lokal", "Spiegel", "Mira Sand", "k2", "Glas", "a2", 150, 200)
        # Aus dem Netz gesucht, aber weder Favorit noch geladen: gehört nicht zur Sammlung.
        d.m.tue(sp, "n:dz:9", "netz", "Fremd", "X", "nk:1", "Y", "na:1", 100, 999)
        sa = "INSERT INTO alben(id, quelle, name, kuenstler, kuenstler_id) VALUES(?,?,?,?,?)"
        d.m.tue(sa, "a1", "lokal", "Linie 9", "Die Pendler", "k1")
        d.m.tue(sa, "a2", "lokal", "Glas", "Mira Sand", "k2")

    def test_zuletzt_gehoert_neueste_zuerst_ohne_ungehoertes_und_netz(self):
        o = self.d.b_start({})
        self.assertEqual([t["titel"] for t in o["zuletzt"]], ["Heimweg", "Spiegel", "Bahnsteig"])

    def test_zahlen_fuer_die_begruessung(self):
        o = self.d.b_start({})
        self.assertEqual((o["gesamt"], o["alben"], o["kuenstler"]), (4, 2, 2))

    def test_sender_aendern_statt_neu(self):
        d = self.d
        d.radio = []
        d.b_quelle_speichere({"art": "radio", "name": "Eins", "adresse": "http://192.0.2.10/eins"})
        d.b_quelle_speichere({"art": "radio", "name": "Zwei", "adresse": "http://192.0.2.11/zwei"})
        d.b_quelle_speichere({"art": "radio", "id": "radio:1", "name": "Zwei neu", "adresse": "https://192.0.2.12/z"})
        self.assertEqual(d.radio, [{"name": "Eins", "adresse": "http://192.0.2.10/eins"}, {"name": "Zwei neu", "adresse": "https://192.0.2.12/z"}])
        # Unbekannte oder kaputte Kennung: wie bisher ein neuer Sender, nie ein Fehler.
        d.b_quelle_speichere({"art": "radio", "id": "radio:99", "name": "Drei", "adresse": "http://192.0.2.13/"})
        d.b_quelle_speichere({"art": "radio", "id": "radio:-1", "name": "Vier", "adresse": "http://192.0.2.14/"})
        self.assertEqual([r["name"] for r in d.radio], ["Eins", "Zwei neu", "Drei", "Vier"])
        with open(self.tmp + "/heim/.config/orchard/musik.json", encoding="utf-8") as f:
            self.assertEqual(json.load(f)["radio"][1]["name"], "Zwei neu")
        with self.assertRaises(self.m.Fehler):
            d.b_quelle_speichere({"art": "radio", "id": "radio:0", "adresse": "ftp://192.0.2.10/"})
        self.assertEqual(d.radio[0]["adresse"], "http://192.0.2.10/eins")


class Befehl(unittest.TestCase):
    """orchard-musik befehl: prüft die Eingabe, bevor es einen Dienst startet."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.env = umgebung(self.tmp)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def rufe(self, *a):
        return subprocess.run([sys.executable, PROGRAMM, *a], env=self.env, capture_output=True, text=True, timeout=30)

    def kein_dienst(self):
        self.assertFalse(os.path.exists(self.tmp + "/lauf/orchard-musik/dienst.sock"))
        self.assertFalse(os.path.exists(self.tmp + "/heim/.local/state/orchard/musik-dienst.log"))

    def test_kaputtes_json(self):
        r = self.rufe("befehl", "{kaputt")
        self.assertEqual(r.returncode, 64)
        self.assertIn("kein gültiges JSON", r.stderr)
        self.assertNotIn("Traceback", r.stderr)
        self.kein_dienst()

    def test_ohne_b(self):
        for text in ("[1]", '"x"', '{"x":1}', '{"b":5}'):
            self.assertEqual(self.rufe("befehl", text).returncode, 64, text)
        self.kein_dienst()

    def test_stand_und_beenden_starten_nichts(self):
        for b in ("stand", "beenden"):
            r = self.rufe("befehl", json.dumps({"b": b}))
            self.assertEqual(r.returncode, 0)
            self.assertEqual(json.loads(r.stdout), {"n": 1, "ok": True, "laeuft": False})
        self.kein_dienst()

    def test_start_meldet_sterbenden_dienst_sofort(self):
        # Ein Dienst, der sich gleich beendet: nicht 20 s warten, sondern sofort mit Hinweis aufs Log.
        m = lade("orchard_musik_app_start", PROGRAMM)
        m.LAUFZEIT = self.tmp + "/lauf/orchard-musik"
        m.SOCKEL = m.LAUFZEIT + "/dienst.sock"
        m.ZUSTAND = self.tmp + "/zustand"
        m.__file__ = self.tmp + "/stirbt"
        with open(m.__file__, "w") as f:
            f.write("import sys\nsys.exit(3)\n")
        vorher = time.monotonic()
        self.assertEqual(m.start(), 1)
        self.assertLess(time.monotonic() - vorher, 10)
        self.assertGreaterEqual(m.START_FRIST, 15)


if __name__ == "__main__":
    unittest.main(verbosity=1)
