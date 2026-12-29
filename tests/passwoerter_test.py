#!/usr/bin/env python3
"""Prüft bin/orchard-passwoerter: Generator, Einmalcodes, Tresor-Dienst mit Test-Tresor und Testpasswort,
Kopieren/Tippen über Attrappen von wl-copy/wl-paste/wtype. Kein echter Tresor, keine echte Zwischenablage."""
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKRIPT = os.path.join(WURZEL, "bin", "orchard-passwoerter")
lader = importlib.machinery.SourceFileLoader("pw", SKRIPT)
spec = importlib.util.spec_from_loader("pw", lader)
pw = importlib.util.module_from_spec(spec)
lader.exec_module(pw)
try:
    import pykeepass  # noqa: F401
    MIT_BIB = True
except ImportError:
    MIT_BIB = False

TESTPASSWORT = "Test-Haupt-9876"
GEHEIM = "Zz9!Kx-Quarz-Lampe#41"


class Generator(unittest.TestCase):
    def test_laenge_und_gruppen(self):
        for n in (8, 20, 64):
            p = pw.generiere(n)
            self.assertEqual(len(p), n)
        p = pw.generiere(40)
        self.assertTrue(any(c in pw.GROSS for c in p) and any(c in pw.ZIFFERN for c in p) and any(c in pw.ZEICHEN for c in p))
        self.assertFalse(set(pw.generiere(128)) & pw.AEHNLICH)

    def test_nur_buchstaben(self):
        p = pw.generiere(30, gross=False, ziffern=False, zeichen=False)
        self.assertTrue(p.isalpha() and p.islower())

    def test_silben(self):
        p = pw.generiere(24, art="silben")
        self.assertGreaterEqual(p.count("-"), 2)
        self.assertTrue(any(c.isdigit() for c in p) and any(c.isupper() for c in p))

    def test_zufaellig(self):
        self.assertEqual(len({pw.generiere(16) for _ in range(50)}), 50)

    def test_staerke(self):
        self.assertEqual(pw.stufe(pw.bits("passwort123")), "schwach")
        self.assertEqual(pw.stufe(pw.bits("aaaaaaaaaaaaaaaa")), "schwach")
        self.assertEqual(pw.stufe(pw.bits(pw.generiere(24))), "stark")
        self.assertEqual(pw.bits(""), 0)


class Einmalcodes(unittest.TestCase):
    # RFC 6238, Anhang B (SHA1, 8 Stellen)
    RFC = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"

    def test_rfc(self):
        url = "otpauth://totp/Test?secret=%s&digits=8&period=30" % self.RFC
        self.assertEqual(pw.totp(url, 59)["code"], "94287082")
        self.assertEqual(pw.totp(url, 1111111109)["code"], "07081804")
        self.assertEqual(pw.totp(url, 2000000000)["code"], "69279037")

    def test_nackter_schluessel(self):
        t = pw.totp(self.RFC.lower(), 59)
        self.assertEqual(t["code"], "287082")
        self.assertEqual(t["rest"], 1)

    def test_ungueltig(self):
        for w in ("", "otpauth://hotp/x?secret=ABC", "nicht base32!", "otpauth://totp/x?secret=%s&algorithm=MD5" % self.RFC):
            self.assertIsNone(pw.totp(w), w)

    def test_als_otpauth(self):
        u = pw.als_otpauth("gezd gnbv", "Beispiel", "ich")
        self.assertTrue(u.startswith("otpauth://totp/Beispiel%3Aich?secret=GEZDGNBV"))
        self.assertEqual(pw.als_otpauth("otpauth://totp/a?secret=X", "t", ""), "otpauth://totp/a?secret=X")

    def test_kommando(self):
        r = subprocess.run([sys.executable, SKRIPT, "totp"], input=self.RFC + "\n", capture_output=True, text=True)
        self.assertEqual(r.returncode, 0)
        self.assertEqual(len(r.stdout.strip()), 6)


class MitAttrappen(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.t = self.tmp.name
        self.bin = os.path.join(self.t, "bin")
        os.mkdir(self.bin)
        # Attrappen: merken Aufrufe (Argumente) und Eingaben getrennt.
        for name, rumpf in {
            "wl-copy": 'echo "wl-copy $*" >>"$T/aufrufe"; if [ "$1" = --clear ]; then : >"$T/ablage"; else cat >"$T/ablage"; fi',
            "wl-paste": 'echo "wl-paste $*" >>"$T/aufrufe"; cat "$T/ablage" 2>/dev/null',
            "wtype": 'echo "wtype $*" >>"$T/aufrufe"; if [ "$*" = "-d 6 -" ]; then cat >>"$T/getippt"; else echo "[$2]" >>"$T/getippt"; fi',
        }.items():
            p = os.path.join(self.bin, name)
            with open(p, "w") as f:
                f.write("#!/bin/sh\n" + rumpf + "\n")
            os.chmod(p, 0o755)
        self.env = dict(os.environ, PATH=self.bin + os.pathsep + os.environ["PATH"], T=self.t, HOME=self.t)

    def tearDown(self):
        self.tmp.cleanup()

    def aufrufe(self):
        try:
            return open(os.path.join(self.t, "aufrufe")).read()
        except FileNotFoundError:
            return ""

    def test_leere_nur_eigenes(self):
        with open(os.path.join(self.t, "ablage"), "w") as f:
            f.write(GEHEIM)
        salz, wert = pw.pruefwert(GEHEIM)
        r = subprocess.run([sys.executable, SKRIPT, "leere", "1"], input="%s %s\n" % (salz, wert), env=self.env, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0)
        self.assertIn("wl-copy --clear", self.aufrufe())
        # Hat der Nutzer inzwischen etwas anderes kopiert, bleibt es.
        with open(os.path.join(self.t, "ablage"), "w") as f:
            f.write("etwas anderes")
        open(os.path.join(self.t, "aufrufe"), "w").close()
        subprocess.run([sys.executable, SKRIPT, "leere", "1"], input="%s %s\n" % (salz, wert), env=self.env, capture_output=True, text=True)
        self.assertNotIn("--clear", self.aufrufe())
        self.assertNotIn(GEHEIM, self.aufrufe())

    def test_leere_falls_eigen(self):
        alt = os.environ["PATH"]
        os.environ["PATH"] = self.env["PATH"]
        os.environ["T"] = self.t
        try:
            with open(os.path.join(self.t, "ablage"), "w") as f:
                f.write("fremder Text")
            salz, wert = pw.pruefwert(GEHEIM)
            self.assertFalse(pw.leere_falls_eigen(salz, wert))
            self.assertFalse(pw.leere_falls_eigen("", ""))
            with open(os.path.join(self.t, "ablage"), "w") as f:
                f.write(GEHEIM)
            self.assertTrue(pw.leere_falls_eigen(salz, wert))
            self.assertEqual(open(os.path.join(self.t, "ablage")).read(), "")
        finally:
            os.environ["PATH"] = alt


@unittest.skipUnless(MIT_BIB, "python-pykeepass fehlt")
class Dienst(MitAttrappen):
    def setUp(self):
        super().setUp()
        self.pfad = os.path.join(self.t, "Tresor", "test.kdbx")
        self.p = subprocess.Popen([sys.executable, SKRIPT, "dienst"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE, text=True, env=self.env)
        self.n = 0

    def tearDown(self):
        self.p.stdin.close()
        self.p.wait(10)
        self.fehler = self.p.stderr.read()
        self.p.stdout.close()
        self.p.stderr.close()
        self.assertEqual(self.fehler, "")
        super().tearDown()

    def ruf(self, b, **args):
        self.n += 1
        self.p.stdin.write(json.dumps(dict(args, b=b, n=self.n)) + "\n")
        self.p.stdin.flush()
        o = json.loads(self.p.stdout.readline())
        self.assertEqual(o.pop("n"), self.n)
        return o

    def anlegen(self):
        self.assertTrue(self.ruf("neu", pfad=self.pfad, passwort=TESTPASSWORT)["ok"])
        r = self.ruf("speichere", eintrag={"titel": "Beispiel", "nutzer": "ich@example.org", "passwort": GEHEIM, "url": "https://example.org",
                                           "notiz": "Notiz", "gruppe": "Netz/Konten", "totp": Einmalcodes.RFC, "favorit": True})
        self.assertTrue(r["ok"], r)
        return r["id"]

    def test_ablauf(self):
        self.assertFalse(self.ruf("zustand")["offen"])
        self.assertTrue(self.ruf("liste").get("gesperrt"))
        self.assertIn("fehler", self.ruf("neu", pfad=self.pfad, passwort="kurz"))
        id_ = self.anlegen()
        self.assertIn("fehler", self.ruf("neu", pfad=self.pfad, passwort=TESTPASSWORT))  # nie überschreiben
        l = self.ruf("liste")
        self.assertEqual([e["titel"] for e in l["eintraege"]], ["Beispiel"])
        e = l["eintraege"][0]
        self.assertEqual((e["gruppe"], e["totp"], e["favorit"], e["stufe"], e["doppelt"]), ("Netz/Konten", True, True, "stark", False))
        self.assertIn("Netz/Konten", l["gruppen"])
        # Liste und Eintrag enthalten nie das Passwort, nur zeige.
        self.assertNotIn(GEHEIM, json.dumps(l))
        d = self.ruf("eintrag", id=id_)
        self.assertNotIn(GEHEIM, json.dumps(d))
        self.assertEqual((d["notiz"], d["laenge"]), ("Notiz", len(GEHEIM)))
        self.assertEqual(self.ruf("zeige", id=id_)["passwort"], GEHEIM)
        self.assertEqual(len(self.ruf("totp", id=id_)["code"]), 6)
        # Auf der Platte nur verschlüsselt.
        roh = open(self.pfad, "rb").read()
        self.assertNotIn(GEHEIM.encode(), roh)
        self.assertNotIn(b"example.org", roh)
        self.assertEqual(oct(os.stat(self.pfad).st_mode & 0o777), "0o600")
        # Doppelt verwendet
        self.ruf("speichere", eintrag={"titel": "Zweit", "passwort": GEHEIM})
        self.assertEqual([e["doppelt"] for e in self.ruf("liste")["eintraege"]], [True, True])
        # Ändern ohne Passwort lässt es stehen.
        self.assertTrue(self.ruf("speichere", eintrag={"id": id_, "titel": "Beispiel 2", "nutzer": "ich", "gruppe": ""})["ok"])
        self.assertEqual(self.ruf("zeige", id=id_)["passwort"], GEHEIM)
        # Sperren, falsch und richtig öffnen
        self.ruf("sperre")
        self.assertTrue(self.ruf("zeige", id=id_).get("gesperrt"))
        self.assertIn("fehler", self.ruf("oeffne", pfad=self.pfad, passwort="falsch"))
        self.assertTrue(self.ruf("oeffne", pfad=self.pfad, passwort=TESTPASSWORT)["ok"])
        self.assertEqual(sorted(e["titel"] for e in self.ruf("liste")["eintraege"]), ["Beispiel 2", "Zweit"])
        # Löschen → Papierkorb des Tresors, nicht mehr in der Liste
        self.assertTrue(self.ruf("loesche", id=id_)["ok"])
        self.assertEqual([e["titel"] for e in self.ruf("liste")["eintraege"]], ["Zweit"])

    def test_kopieren_und_tippen_ohne_argumente(self):
        id_ = self.anlegen()
        self.assertTrue(self.ruf("kopiere", id=id_, feld="passwort", sekunden=1)["ok"])
        self.assertEqual(open(os.path.join(self.t, "ablage")).read(), GEHEIM)
        self.assertIn("wl-copy --sensitive --type text/plain", self.aufrufe())
        time.sleep(2.5)
        self.assertIn("wl-copy --clear", self.aufrufe())
        self.assertEqual(open(os.path.join(self.t, "ablage")).read(), "")
        self.assertTrue(self.ruf("tippe", id=id_, art="alles", warten=0.2, enter=True)["ok"])
        self.assertEqual(open(os.path.join(self.t, "getippt")).read(), "ich@example.org[Tab]\n" + GEHEIM + "[Return]\n")
        # Weder Passwort noch Nutzer stehen je in einer Befehlszeile.
        self.assertNotIn(GEHEIM, self.aufrufe())
        self.assertNotIn("example.org", self.aufrufe())

    def test_sicherheit_und_codes(self):
        id_ = self.anlegen()
        self.ruf("speichere", eintrag={"titel": "Zweit", "passwort": GEHEIM})
        self.ruf("speichere", eintrag={"titel": "Dritt", "passwort": "anderes-Pw-77!x"})
        l = {e["titel"]: e for e in self.ruf("liste")["eintraege"]}
        self.assertEqual((l["Beispiel"]["doppeltAnzahl"], l["Zweit"]["doppeltAnzahl"], l["Dritt"]["doppeltAnzahl"]), (2, 2, 0))
        self.assertEqual(l["Beispiel"]["doppeltGruppe"], l["Zweit"]["doppeltGruppe"])
        self.assertGreater(l["Beispiel"]["doppeltGruppe"], 0)
        self.assertEqual(l["Dritt"]["doppeltGruppe"], 0)
        # Passwortalter: Ändern ohne neues Passwort lässt das Alter stehen, ein neues Passwort setzt es neu.
        z0 = l["Beispiel"]["pwZeit"]
        self.assertGreater(z0, 0)
        time.sleep(1.1)
        self.ruf("speichere", eintrag={"id": id_, "titel": "Beispiel", "notiz": "neu"})
        self.assertEqual(self.ruf("eintrag", id=id_)["pwZeit"], z0)
        time.sleep(1.1)
        self.ruf("speichere", eintrag={"id": id_, "titel": "Beispiel", "passwort": "Neu-Pw-123!abc"})
        self.assertGreater(self.ruf("eintrag", id=id_)["pwZeit"], z0)
        # Einmalcodes aller Einträge, ohne Passwörter
        c = self.ruf("codes")["codes"]
        self.assertEqual(list(c), [id_])
        self.assertEqual(len(c[id_]["code"]), 6)
        self.assertNotIn(GEHEIM, json.dumps(c))
        # Jetzt leeren: nur das eigene Geheimnis
        self.assertTrue(self.ruf("kopiere", id=id_, feld="passwort", sekunden=0)["ok"])
        self.assertTrue(self.ruf("leereJetzt")["geleert"])
        self.assertEqual(open(os.path.join(self.t, "ablage")).read(), "")
        self.assertFalse(self.ruf("leereJetzt")["geleert"])

    def test_aussen_geaendert(self):
        id_ = self.anlegen()
        t = os.path.getmtime(self.pfad) + 5
        os.utime(self.pfad, (t, t))
        r = self.ruf("speichere", eintrag={"id": id_, "titel": "x"})
        self.assertIn("außerhalb", r.get("fehler", ""))

    def test_generator_und_pruefe(self):
        self.assertEqual(len(self.ruf("generiere", laenge=32)["passwort"]), 32)
        self.assertEqual(self.ruf("pruefe", passwort="123456")["stufe"], "schwach")


if __name__ == "__main__":
    unittest.main(verbosity=1)
