#!/usr/bin/env python3
"""Tests für bin/orchard-dateien. Aufruf nur über tests/dateien_test.sh, das einen Wegwerf-Ordner anlegt."""
import errno
import importlib.machinery
import importlib.util
import io
import json
import os
import re
import shutil
import signal
import stat
import struct
import subprocess
import sys
import tarfile
import tempfile
import time
import unittest
import zlib
from unittest import mock

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HELFER = os.path.join(WURZEL, "bin", "orchard-dateien")
WEGWERF = os.path.realpath(os.environ.get("ORCHARD_TEST_ORDNER") or "/")
# Hier wird gelöscht und verschoben: ohne eigenes HOME im Wegwerf-Ordner geht nichts los.
if WEGWERF == "/" or not os.path.realpath(os.environ["HOME"]).startswith(WEGWERF + "/"):
    sys.exit("Nur über tests/dateien_test.sh aufrufen.")
lader = importlib.machinery.SourceFileLoader("orchard_dateien", HELFER)
D = importlib.util.module_from_spec(importlib.util.spec_from_loader("orchard_dateien", lader))
lader.exec_module(D)
LINUX = sys.platform == "linux"


def ruf(befehl, auftrag=None, env=None):
    r = subprocess.run([HELFER, befehl, "-"], input=json.dumps(auftrag or {}).encode(), capture_output=True, timeout=20, env={**os.environ, **(env or {})})
    assert r.stdout.isascii()
    return r.returncode, [json.loads(z) for z in r.stdout.splitlines()]


def finde(zeilen, feld):
    return [z[feld] for z in zeilen if feld in z]


def baum(p):
    """Alles unter p mit Inhalt, zum Vergleichen."""
    o = {}
    for w, unter, dateien in os.walk(p):
        for n in unter + dateien:
            q = os.path.join(w, n)
            k = os.path.relpath(q, p)
            if os.path.islink(q):
                o[k] = ("link", os.readlink(q))
            elif os.path.isdir(q):
                o[k] = "ordner"
            else:
                with open(q, "rb") as f:
                    o[k] = f.read()
    return o


class Basis(unittest.TestCase):
    def setUp(self):
        self.t = os.path.realpath(tempfile.mkdtemp(dir=WEGWERF))
        self.heim = os.path.join(self.t, "heim")
        os.mkdir(self.heim)
        self.alt = os.environ["HOME"]
        os.environ["HOME"] = self.heim
        D.ABBRUCH = False
        self.zeilen = []
        p = mock.patch.object(D, "sag", lambda **o: self.zeilen.append(json.loads(json.dumps(o))))
        p.start()
        self.addCleanup(p.stop)

    def tearDown(self):
        os.environ["HOME"] = self.alt

    def p(self, *teile):
        return os.path.join(self.heim, *teile)

    def schreibe(self, pfad, inhalt=b"x"):
        os.makedirs(os.path.dirname(self.p(pfad)), exist_ok=True)
        with open(self.p(pfad), "wb") as f:
            f.write(inhalt if isinstance(inhalt, bytes) else inhalt.encode())
        return self.p(pfad)

    def lies(self, pfad):
        with open(self.p(pfad), "rb") as f:
            return f.read()

    def tue(self, befehl, **auftrag):
        self.zeilen.clear()
        return D.fuehre_aus(D.BEFEHLE[befehl][0], auftrag)

    def feld(self, name):
        return finde(self.zeilen, name)

    def keine_teile(self):
        reste = [os.path.join(w, n) for w, u, d in os.walk(self.t) for n in u + d if n.startswith(D.TEIL)]
        self.assertEqual(reste, [])

    def anderes_laufwerk(self):
        """Umbenennen scheitert wie zwischen zwei Laufwerken, außer bei den eigenen Teil-Dateien."""

        def huelle(f):
            def g(a, b):
                if not os.path.basename(a).startswith(D.TEIL):
                    raise OSError(errno.EXDEV, "anderes Laufwerk")
                f(a, b)

            return g

        for n in ("umbenennen", "umbenennen_neu"):
            p = mock.patch.object(D, n, huelle(getattr(D, n)))
            p.start()
            self.addCleanup(p.stop)


class Kopieren(Basis):
    def test_datei_mit_rechten_und_zeit(self):
        q = self.schreibe("a/Über uns.txt", "hallo")
        os.chmod(q, 0o640)
        os.utime(q, (1000, 2000))
        os.mkdir(self.p("z"))
        self.assertEqual(self.tue("kopiere", pfade=[q], ziel=self.p("z")), 0)
        st = os.stat(self.p("z/Über uns.txt"))
        self.assertEqual((self.lies("z/Über uns.txt"), stat.S_IMODE(st.st_mode), st.st_mtime), (b"hallo", 0o640, 2000))
        self.assertEqual(self.lies("a/Über uns.txt"), b"hallo")
        self.assertEqual(self.feld("fertig"), [{"erledigt": 1, "konflikte": 0, "probleme": 0}])
        self.keine_teile()

    def test_konflikt_aendert_nichts(self):
        q = self.schreibe("a/x.txt", "neu")
        self.schreibe("z/x.txt", "alt!")
        for befehl in ("kopiere", "verschiebe"):
            self.assertEqual(self.tue(befehl, pfade=[q], ziel=self.p("z")), 0)
            k = self.feld("konflikt")
            self.assertEqual((len(k), k[0]["name"], k[0]["alt"]["groesse"]), (1, "x.txt", 4))
            self.assertEqual((self.lies("a/x.txt"), self.lies("z/x.txt")), (b"neu", b"alt!"))
        self.tue("kopiere", pfade=[q], ziel=self.p("z"), bei="ueberspringen")
        self.assertEqual((self.lies("z/x.txt"), self.feld("konflikt")), (b"alt!", []))

    def test_ersetzen_und_beide(self):
        q = self.schreibe("a/x.tar.gz", "neu")
        self.schreibe("z/x.tar.gz", "alt")
        self.tue("kopiere", pfade=[q], ziel=self.p("z"), bei="beide")
        self.assertEqual((self.lies("z/x.tar.gz"), self.lies("z/x (2).tar.gz")), (b"alt", b"neu"))
        self.tue("kopiere", pfade=[q], ziel=self.p("z"), bei="ersetzen")
        self.assertEqual(self.lies("z/x.tar.gz"), b"neu")
        self.keine_teile()

    def test_im_selben_ordner_gibt_es_eine_kopie(self):
        q = self.schreibe("a/x.txt", "1")
        for bei in (None, "ersetzen", "beide"):
            self.assertEqual(self.tue("kopiere", pfade=[q], ziel=self.p("a"), bei=bei), 0)
        self.assertEqual(sorted(os.listdir(self.p("a"))), ["x (2).txt", "x (3).txt", "x (4).txt", "x.txt"])
        self.tue("verschiebe", pfade=[q], ziel=self.p("a"), bei="ersetzen")
        self.assertEqual(self.lies("a/x.txt"), b"1")

    def test_langer_name_wird_gekuerzt(self):
        q = self.schreibe("a/" + "ä" * 120 + ".txt", "1")
        self.assertEqual(self.tue("kopiere", pfade=[q], ziel=self.p("a")), 0)
        self.assertEqual(len(os.listdir(self.p("a"))), 2)

    def test_ordner_nicht_in_sich_selbst(self):
        self.schreibe("a/b/x", "1")
        os.symlink(self.p("a/b"), self.p("umweg"))
        vorher = baum(self.heim)
        for befehl in ("kopiere", "verschiebe"):
            for ziel in ("a", "a/b", "umweg"):
                for bei in (None, "ersetzen", "beide"):
                    self.assertEqual(self.tue(befehl, pfade=[self.p("a")], ziel=self.p(ziel), bei=bei), 1, (befehl, ziel, bei))
                    self.assertEqual(baum(self.heim), vorher)
        # Das Ziel enthält die Quelle: v/v auf v
        self.schreibe("v/v/x", "1")
        vorher = baum(self.p("v"))
        self.assertEqual(self.tue("verschiebe", pfade=[self.p("v/v")], ziel=self.heim, bei="ersetzen"), 1)
        self.assertEqual(baum(self.p("v")), vorher)

    def test_links_bleiben_links(self):
        self.schreibe("aussen/wichtig", "geheim")
        os.mkdir(self.p("a"))
        os.symlink("../aussen", self.p("a/l"))
        os.symlink("gibtsnicht", self.p("a/kaputt"))
        os.mkdir(self.p("z"))
        self.assertEqual(self.tue("kopiere", pfade=[self.p("a")], ziel=self.p("z")), 0)
        self.assertEqual(baum(self.p("z/a")), {"l": ("link", "../aussen"), "kaputt": ("link", "gibtsnicht")})
        # Ein Link am Ziel wird ersetzt, nicht das, worauf er zeigt.
        self.schreibe("q/wichtig", "neu")
        os.symlink(self.p("aussen/wichtig"), self.p("z/wichtig"))
        self.assertEqual(self.tue("kopiere", pfade=[self.p("q/wichtig")], ziel=self.p("z"), bei="ersetzen"), 0)
        self.assertEqual((self.lies("aussen/wichtig"), self.lies("z/wichtig"), os.path.islink(self.p("z/wichtig"))), (b"geheim", b"neu", False))

    def test_ordner_zusammenfuehren_behaelt_fremdes(self):
        self.schreibe("a/o/gleich", "neu")
        self.schreibe("a/o/tief/n", "n")
        self.schreibe("z/o/gleich", "alt")
        self.schreibe("z/o/nur-hier", "bleibt")
        self.schreibe("z/o/tief/auch", "bleibt")
        self.tue("kopiere", pfade=[self.p("a/o")], ziel=self.p("z"))
        self.assertTrue(self.feld("konflikt")[0]["alt"]["ordner"])
        self.assertEqual(self.lies("z/o/gleich"), b"alt")
        for befehl in ("kopiere", "verschiebe"):
            self.assertEqual(self.tue(befehl, pfade=[self.p("a/o")], ziel=self.p("z"), bei="ersetzen"), 0)
            self.assertEqual(baum(self.p("z/o")), {"gleich": b"neu", "nur-hier": b"bleibt", "tief": "ordner", "tief/n": b"n", "tief/auch": b"bleibt"})
        self.assertFalse(os.path.exists(self.p("a/o")))

    def test_ordner_und_datei_ersetzen_sich_nie(self):
        self.schreibe("a/x/innen", "1")
        self.schreibe("z/x", "datei")
        self.schreibe("b/y", "datei")
        self.schreibe("z/y/innen", "2")
        vorher = baum(self.heim)
        for befehl in ("kopiere", "verschiebe"):
            self.assertEqual(self.tue(befehl, pfade=[self.p("a/x"), self.p("b/y")], ziel=self.p("z"), bei="ersetzen"), 1)
            self.assertEqual(len(self.feld("problem")), 2)
            self.assertEqual(baum(self.heim), vorher)

    def test_fehler_bei_einer_datei_haelt_andere_nicht_auf(self):
        a, b = self.schreibe("a/1", "1"), self.schreibe("a/2", "2")
        os.mkfifo(self.p("a/0"))
        os.mkdir(self.p("z"))
        self.assertEqual(self.tue("kopiere", pfade=[self.p("a/0"), a, self.p("a/weg"), b], ziel=self.p("z")), 1)
        self.assertEqual(sorted(os.listdir(self.p("z"))), ["1", "2"])
        self.assertEqual(self.feld("fertig")[0], {"erledigt": 2, "konflikte": 0, "probleme": 2})

    def test_datei_waechst_beim_kopieren(self):
        q = self.schreibe("a/log", b"x" * 100)
        self.schreibe("z/log", "alt")
        echt = os.read

        def lesen(fd, n):
            b = echt(fd, n)
            if not b:
                with open(q, "ab") as f:
                    f.write(b"mehr")
            return b

        with mock.patch.object(D.os, "read", lesen):
            self.assertEqual(self.tue("kopiere", pfade=[q], ziel=self.p("z"), bei="ersetzen"), 1)
        self.assertEqual(self.lies("z/log"), b"alt")
        self.keine_teile()

    def test_ziel_taucht_im_letzten_moment_auf(self):
        q = self.schreibe("a/x", "neu")
        os.mkdir(self.p("z"))
        echt = D.eigenschaften

        def dazwischen(a, b):
            echt(a, b)
            self.schreibe("z/x", "gerade angelegt")

        with mock.patch.object(D, "eigenschaften", dazwischen):
            self.assertEqual(self.tue("kopiere", pfade=[q], ziel=self.p("z")), 1)
        self.assertEqual(self.lies("z/x"), b"gerade angelegt")
        self.keine_teile()

    def test_umbenennen_neu_ohne_hilfe_vom_kernel(self):
        a, b = self.schreibe("a", "a"), self.schreibe("b", "b")
        with mock.patch.object(D.sys, "platform", "anders"):
            with self.assertRaises(FileExistsError):
                D.umbenennen_neu(a, b)
            D.umbenennen_neu(a, self.p("c"))
            os.mkdir(self.p("o"))
            with self.assertRaises(FileExistsError):
                D.umbenennen_neu(self.p("o"), b)
        self.assertEqual((self.lies("b"), self.lies("c")), (b"b", b"a"))

    def test_kein_platz_und_voll(self):
        q = self.schreibe("a/x", b"x" * 5000)
        self.schreibe("z/x", "alt")
        voll = mock.Mock(f_blocks=10, f_bavail=0, f_frsize=4096)
        with mock.patch.object(D.os, "statvfs", lambda p: voll):
            self.assertEqual(self.tue("kopiere", pfade=[q], ziel=self.p("z"), bei="ersetzen"), 1)
        with mock.patch.object(D.os, "write", mock.Mock(side_effect=OSError(errno.ENOSPC, "voll"))):
            self.assertEqual(self.tue("kopiere", pfade=[q], ziel=self.p("z"), bei="ersetzen"), 1)
        self.assertEqual((self.feld("fehler"), self.lies("z/x")), (["Das Laufwerk ist voll."], b"alt"))
        self.keine_teile()

    def test_loecher_und_leere_datei(self):
        q = self.p("gross")
        with open(q, "wb") as f:
            f.write(b"anfang")
            f.seek(5 * 1024 * 1024)
            f.write(b"mitte")
            f.truncate(9 * 1024 * 1024)
        leer = self.schreibe("leer", "")
        os.mkdir(self.p("z"))
        self.assertEqual(self.tue("kopiere", pfade=[q, leer], ziel=self.p("z")), 0)
        self.assertEqual((self.lies("z/gross") == self.lies("gross"), self.lies("z/leer")), (True, b""))

    def test_fortschritt(self):
        q = self.schreibe("a/x", b"x" * (3 * 1024 * 1024))
        os.mkdir(self.p("z"))
        self.tue("kopiere", pfade=[q], ziel=self.p("z"))
        f = self.feld("fortschritt")[-1]
        self.assertEqual((f["bytes"], f["gesamt"], f["dateien"], f["dateienGesamt"]), (3 * 1024 * 1024, 3 * 1024 * 1024, 1, 1))


class AnderesLaufwerk(Basis):
    def setUp(self):
        super().setUp()
        self.schreibe("a/o/eins", "1")
        self.schreibe("a/o/tief/zwei", "2")
        os.symlink("eins", self.p("a/o/l"))
        os.mkdir(self.p("z"))
        self.anderes_laufwerk()

    def test_verschieben_prueft_und_raeumt_auf(self):
        vorher = baum(self.p("a/o"))
        self.assertEqual(self.tue("verschiebe", pfade=[self.p("a/o")], ziel=self.p("z")), 0)
        self.assertEqual(baum(self.p("z/o")), vorher)
        self.assertFalse(os.path.lexists(self.p("a/o")))
        self.keine_teile()

    def test_falsche_kopie_behaelt_quelle(self):
        vorher = baum(self.p("a"))
        with mock.patch.object(D, "pruefsumme", lambda p: b"falsch"):
            self.assertEqual(self.tue("verschiebe", pfade=[self.p("a/o")], ziel=self.p("z")), 1)
        self.assertEqual(baum(self.p("a")), vorher)
        self.keine_teile()

    def test_unlesbares_behaelt_ganze_quelle(self):
        os.mkfifo(self.p("a/o/tief/rohr"))
        self.assertEqual(self.tue("verschiebe", pfade=[self.p("a/o")], ziel=self.p("z")), 1)
        self.assertEqual((self.lies("a/o/eins"), self.lies("a/o/tief/zwei")), (b"1", b"2"))

    def test_neues_und_geaendertes_in_der_quelle_bleibt(self):
        echt = D.loesche_protokoll

        def dazwischen(protokoll, stand):
            self.schreibe("a/o/tief/neu", "gerade gekommen")
            self.schreibe("a/o/eins", "geändert")
            echt(protokoll, stand)

        with mock.patch.object(D, "loesche_protokoll", dazwischen):
            self.assertEqual(self.tue("verschiebe", pfade=[self.p("a/o")], ziel=self.p("z")), 1)
        self.assertEqual((self.lies("a/o/tief/neu"), self.lies("a/o/eins")), (b"gerade gekommen", "geändert".encode()))
        self.assertEqual(self.lies("z/o/eins"), b"1")

    def test_konflikt_und_ersetzen(self):
        self.schreibe("z/o/eins", "alt")
        self.schreibe("z/o/fremd", "bleibt")
        self.tue("verschiebe", pfade=[self.p("a/o")], ziel=self.p("z"))
        self.assertEqual((len(self.feld("konflikt")), self.lies("z/o/eins"), self.lies("a/o/eins")), (1, b"alt", b"1"))
        self.assertEqual(self.tue("verschiebe", pfade=[self.p("a/o")], ziel=self.p("z"), bei="ersetzen"), 0)
        self.assertEqual((self.lies("z/o/eins"), self.lies("z/o/fremd"), os.path.exists(self.p("a/o"))), (b"1", b"bleibt", False))

    def test_abbruch_mittendrin(self):
        vorher = baum(self.p("a"))
        echt = D.kopiere_datei

        def kopiere(*a):
            r = echt(*a)
            D.ABBRUCH = True
            return r

        with mock.patch.object(D, "kopiere_datei", kopiere):
            self.assertEqual(self.tue("verschiebe", pfade=[self.p("a/o")], ziel=self.p("z")), 1)
        self.assertEqual(self.feld("fehler"), ["Abgebrochen."])
        self.assertEqual((baum(self.p("a")), os.listdir(self.p("z"))), (vorher, []))


class Loeschen(Basis):
    def test_links_nie_verfolgen(self):
        self.schreibe("wichtig/x", "1")
        self.schreibe("weg/y", "1")
        os.symlink(self.p("wichtig"), self.p("weg/l"))
        os.symlink(self.p("wichtig"), self.p("l"))
        self.assertEqual(self.tue("loesche", pfade=[self.p("weg"), self.p("l")]), 0)
        self.assertEqual(baum(self.heim), {"wichtig": "ordner", "wichtig/x": b"1"})

    def test_geschuetzt(self):
        # Nur die Prüfung selbst, nie ein Lösch-Befehl: Versagt der Schutz, darf hier nichts passieren.
        os.symlink(self.t, os.path.join(self.t, "link"))
        for p in (self.heim, self.t, WEGWERF, "/", os.path.join(self.t, "link", "heim")):
            with self.assertRaises(D.Fehler):
                D.geschuetzt(p)
        D.geschuetzt(self.p("x"))
        D.geschuetzt(os.path.join(self.t, "link"))  # nur der Link

    def test_jeder_gefaehrliche_befehl_fragt_den_schutz(self):
        q = self.schreibe("x", "1")
        os.mkdir(self.p("z"))
        with mock.patch.object(D, "geschuetzt", mock.Mock(side_effect=D.Fehler("nein", "no"))):
            for befehl, a in (("loesche", {}), ("papierkorb", {}), ("verschiebe", {"ziel": self.p("z")}), ("benenne", {"pfad": q, "name": "y"})):
                self.assertEqual(self.tue(befehl, pfade=[q], **a), 1, befehl)
                self.assertEqual(self.lies("x"), b"1")

    def test_eingehaengtes_laufwerk_bleibt(self):
        self.schreibe("weg/usb/foto", "1")
        with mock.patch.object(D, "einhaengungen", lambda: [(self.p("weg/usb"), "ext4", "/dev/sdx1")]):
            self.assertEqual(self.tue("loesche", pfade=[self.p("weg")]), 1)
        self.assertEqual(self.lies("weg/usb/foto"), b"1")

    def test_leere_auswahl_und_relative_pfade(self):
        for auftrag in ({}, {"pfade": []}, {"pfade": [""]}, {"pfade": ["x"]}, {"pfade": "x"}, {"pfade": [None]}):
            self.assertEqual(self.tue("loesche", **auftrag), 1, auftrag)


class PapierkorbEigen(Basis):
    GIO = False

    def setUp(self):
        super().setUp()
        echt = shutil.which
        p = mock.patch.object(D.shutil, "which", lambda n: None if n == "gio" and not self.GIO else echt(n))
        p.start()
        self.addCleanup(p.stop)

    def inhalt(self):
        self.assertEqual(self.tue("liste", pfad="papierkorb:"), 0)
        return [e for z in self.feld("eintraege") for e in z]

    def test_hin_und_zurueck(self):
        namen = ["normal.txt", "mit leer zeichen", "zeile\numbruch", "Übergröße %20#?.txt", "-rf", "Fotos 2026"]
        for n in namen[:-1]:
            self.schreibe("a/" + n, n)
        self.schreibe("a/Fotos 2026/1.jpg", "bild")
        vorher = baum(self.p("a"))
        self.assertEqual(self.tue("papierkorb", pfade=[self.p("a", n) for n in namen]), 0, self.zeilen)
        self.assertEqual(baum(self.p("a")), {})
        e = self.inhalt()
        self.assertEqual(sorted(x["ursprung"] for x in e), sorted(self.p("a", n) for n in namen))
        self.assertTrue(all(abs(x["zeit"] - time.time()) < 60 for x in e))
        os.rmdir(self.p("a"))  # der alte Ordner fehlt inzwischen
        self.assertEqual(self.tue("wiederherstelle", pfade=[x["pfad"] for x in e]), 0)
        self.assertEqual((baum(self.p("a")), self.inhalt()), (vorher, []))
        self.assertEqual(os.listdir(os.path.join(D.heim_tonne(), "info")), [])

    def test_gleicher_name_zweimal(self):
        for i in "12":
            self.schreibe("x.txt", i)
            self.assertEqual(self.tue("papierkorb", pfade=[self.p("x.txt")]), 0)
        e = self.inhalt()
        self.assertEqual([x["name"] for x in e], ["x.txt", "x.txt"])
        self.schreibe("x.txt", "jetzt")
        self.tue("wiederherstelle", pfade=[e[0]["pfad"]])
        self.assertEqual((len(self.feld("konflikt")), self.lies("x.txt"), len(self.inhalt())), (1, b"jetzt", 2))
        self.assertEqual(self.tue("wiederherstelle", pfade=[x["pfad"] for x in e], bei="beide"), 0)
        self.assertEqual(sorted(self.lies(n) for n in os.listdir(self.heim) if n.startswith("x")), [b"1", b"2", b"jetzt"])
        self.assertEqual(self.inhalt(), [])

    def test_leeren_nur_den_papierkorb(self):
        self.schreibe("wichtig/x", "1")
        self.schreibe("weg/zu/y", "1")
        os.symlink(self.p("wichtig"), self.p("weg/l"))
        os.chmod(self.p("weg/zu"), 0o500)
        self.assertEqual(self.tue("papierkorb", pfade=[self.p("weg")]), 0)
        self.assertEqual(self.tue("leere"), 0)
        self.assertEqual((self.inhalt(), self.lies("wichtig/x")), ([], b"1"))

    def test_nur_aus_dem_papierkorb_wiederherstellen(self):
        q = self.schreibe("a/files/x", "1")
        self.schreibe("a/info/x.trashinfo", "[Trash Info]\nPath=" + self.p("boese") + "\n")
        self.assertEqual(self.tue("wiederherstelle", pfade=[q]), 1)
        self.assertEqual((self.lies("a/files/x"), os.path.exists(self.p("boese"))), (b"1", False))

    def test_info_auf_einem_stick_zeigt_nie_nach_aussen(self):
        for pfad, soll in (("/etc/x", ""), ("../x", ""), ("a/../../x", ""), ("fotos/x%20y", "/stick/fotos/x y")):
            self.schreibe("t/info/x.trashinfo", "[Trash Info]\nPath=" + pfad + "\nDeletionDate=quatsch\n")
            self.assertEqual(D.lies_info(self.p("t/files/x"), "/stick"), (soll, 0))

    def test_verknuepfung_auf_einem_stick_zeigt_nie_nach_aussen(self):
        self.schreibe("stick/da/x", "1")
        self.schreibe("aussen/x", "1")
        os.symlink(self.p("aussen"), self.p("stick/a"))
        for pfad, soll in (("a/neu", ""), ("a/tief/neu", ""), ("da/neu", self.p("stick/da/neu"))):
            self.schreibe("t/info/x.trashinfo", "[Trash Info]\nPath=" + pfad + "\n")
            self.assertEqual(D.lies_info(self.p("t/files/x"), self.p("stick"))[0], soll)

    def test_ntfs_ist_kein_netzordner(self):
        self.assertEqual([D.ist_netz(a) for a in ("fuseblk", "fuse.sshfs", "nfs4", "ext4")], [False, True, True, False])


@unittest.skipUnless(LINUX and shutil.which("gio"), "braucht gio unter Linux")
class PapierkorbGio(PapierkorbEigen):
    GIO = True


class Listen(Basis):
    def test_reihenfolge_und_felder(self):
        for n in ("Bild 10.png", "bild 2.png", "Äpfel.txt", "Zebra.pdf", ".versteckt", "run.sh", "a.tar.gz"):
            self.schreibe("o/" + n, "123")
        os.mkdir(self.p("o/zz Ordner"))
        os.symlink("zz Ordner", self.p("o/link"))
        os.symlink("nix", self.p("o/tot"))
        self.assertEqual(self.tue("liste", pfad=self.p("o")), 0)
        e = self.feld("eintraege")[0]
        self.assertEqual([x["name"] for x in e], ["link", "zz Ordner", "a.tar.gz", "Äpfel.txt", "bild 2.png", "Bild 10.png", "run.sh", "tot", "Zebra.pdf"])
        self.assertEqual([x["art"] for x in e], ["ordner", "ordner", "archiv", "text", "bild", "bild", "text", "kaputt", "pdf"])
        self.assertEqual((e[0]["link"], e[2]["groesse"], self.feld("fertig")), (True, 3, [{"anzahl": 9, "versteckt": 1}]))
        self.tue("liste", pfad=self.p("o"), versteckt=True)
        self.assertEqual(len(self.feld("eintraege")[0]), 10)

    def test_datei_oeffnet_ihren_ordner(self):
        q = self.schreibe("o/.x", "1")
        self.tue("liste", pfad=q)
        self.assertEqual((self.zeilen[0]["ordner"], self.zeilen[0]["markiere"], self.feld("eintraege")[0][0]["name"]), (self.p("o"), ".x", ".x"))

    def test_toter_netzordner_wird_nicht_angefasst(self):
        self.schreibe("nas/x", "1")
        os.symlink(self.p("nas/x"), self.p("zum-nas"))
        echt = os.stat

        def still(p, *a, **k):
            assert "nas" not in str(p), "Netzordner angefasst"
            return echt(p, *a, **k)

        with mock.patch.object(D, "einhaengungen", lambda: [(self.p("nas"), "nfs4", "server:/x")]), mock.patch.object(D.os, "stat", still):
            self.assertEqual(self.tue("liste", pfad=self.heim), 0)
        self.assertEqual([(x["name"], x["netz"]) for x in self.feld("eintraege")[0]], [("nas", True), ("zum-nas", True)])

    def test_zehntausend_gebuendelt(self):
        os.mkdir(self.p("viele"))
        for i in range(10000):
            os.close(os.open(self.p("viele", f"Datei {i}.txt"), os.O_CREAT | os.O_WRONLY))
        t = time.monotonic()
        code, z = ruf("liste", {"pfad": self.p("viele")})
        dauer = time.monotonic() - t
        b = finde(z, "eintraege")
        self.assertEqual((code, len(b), sum(map(len, b)), b[0][2]["name"]), (0, 20, 10000, "Datei 2.txt"))
        self.assertLess(dauer, 3)

    def test_suche(self):
        for n in ("a/Rechnung.pdf", "a/b/rechnung-alt.txt", "a/.geheim/rechnung", "a/anderes"):
            self.schreibe(n)
        os.symlink(self.p("a"), self.p("a/b/schleife"))
        self.assertEqual(self.tue("suche", pfad=self.p("a"), text="RECHNUNG"), 0)
        self.assertEqual(sorted(e["pfad"] for z in self.feld("eintraege") for e in z), [self.p("a/Rechnung.pdf"), self.p("a/b/rechnung-alt.txt")])

    def test_info_und_text(self):
        self.schreibe("o/a", b"x" * 1000)
        self.schreibe("o/u/b", b"y" * 10)
        self.assertEqual(self.tue("info", pfade=[self.p("o")]), 0)
        self.assertEqual((self.feld("info")[0]["art"], self.feld("summe")[-1]), ("ordner", {"bytes": 1010, "dateien": 2, "ordner": 1}))
        self.tue("text", pfad=self.schreibe("t", "ä" * 40000))
        self.assertEqual((self.zeilen[0]["gekuerzt"], len(self.zeilen[0]["text"])), (True, 32768))
        self.assertEqual(self.tue("text", pfad=self.schreibe("b", b"a\0b")), 1)
        os.mkfifo(self.p("rohr"))
        self.assertEqual(self.tue("text", pfad=self.p("rohr")), 1)

    def test_neu_und_benenne(self):
        q = self.schreibe("o/a", "1")
        self.schreibe("o/b", "2")
        self.assertEqual(self.tue("benenne", pfad=q, name="b"), 1)
        self.assertEqual((self.lies("o/a"), self.lies("o/b")), (b"1", b"2"))
        self.assertEqual(self.tue("benenne", pfad=q, name="A"), 0)
        self.assertEqual(sorted(os.listdir(self.p("o"))), ["A", "b"])
        for n in ("", " ", ".", "..", "a/b", "x" * 256, None, "a\0"):
            self.assertEqual(self.tue("benenne", pfad=self.p("o/b"), name=n), 1, n)
            self.assertEqual(self.tue("neu", ordner=self.p("o"), name=n), 1, n)
        self.assertEqual(self.tue("neu", ordner=self.p("o"), name="b"), 1)
        self.assertEqual(self.tue("neu", ordner=self.p("o"), name="b", datei=True), 1)
        self.assertEqual(self.tue("neu", ordner=self.p("o"), name="Neuer Ordner"), 0)
        self.assertEqual(self.lies("o/b"), b"2")

    def test_orte(self):
        for n in ("Downloads", "Meine Bilder", ".config/orchard"):
            os.makedirs(self.p(n))
        self.schreibe(".config/user-dirs.dirs", 'XDG_PICTURES_DIR="$HOME/Meine Bilder"\nXDG_DESKTOP_DIR="$HOME/"\nXDG_MUSIC_DIR="$HOME/fehlt"\n')
        self.schreibe(".config/orchard/netzorte.json", '[{"name": "NAS", "pfad": "/mnt/nas"}, {"pfad": "relativ"}, 3]')
        with mock.patch.object(D, "geraeteliste", lambda: []):
            self.assertEqual(self.tue("orte"), 0)
        o = {z["abschnitt"]: z["orte"] for z in self.zeilen}
        self.assertEqual([x["pfad"] for x in o["persoenlich"]], [self.heim, self.p("Downloads"), self.p("Meine Bilder")])
        self.assertEqual((o["netz"], o["lesezeichen"]), ([{"name": "NAS", "pfad": "/mnt/nas"}], []))

    def test_lesezeichen(self):
        self.tue("lesezeichen", dazu=self.p("a"))
        self.tue("lesezeichen", dazu=self.p("b"), name="Bee")
        self.tue("lesezeichen", dazu=self.p("a"))
        self.tue("lesezeichen", weg=self.p("a"))
        datei = self.p(".config/orchard/lesezeichen.json")
        self.assertEqual(json.loads(self.lies(datei)), [{"name": "Bee", "pfad": self.p("b")}])
        self.assertEqual((stat.S_IMODE(os.stat(datei).st_mode), stat.S_IMODE(os.stat(os.path.dirname(datei)).st_mode)), (0o600, 0o700))
        self.schreibe(datei, "kaputt{")
        self.assertEqual(self.tue("lesezeichen", dazu=self.p("a")), 1)
        self.assertEqual(self.lies(datei), b"kaputt{")


@unittest.skipUnless(shutil.which("bsdtar"), "braucht bsdtar")
class Archive(Basis):
    def test_hin_und_zurueck(self):
        namen = ["-C", "@liste", "Über uns.txt", "zeile\numbruch"]
        for n in namen:
            self.schreibe("o/" + n, n)
        self.schreibe("o/unter/x", "1")
        vorher = baum(self.p("o"))
        for endung in (".zip", ".tar.gz", ".tar.xz"):
            self.assertEqual(self.tue("packe", pfade=[self.p("o", n) for n in [*namen, "unter"]], name="alles" + endung, ziel=self.heim), 0, self.zeilen)
            self.assertEqual(self.tue("entpacke", pfad=self.p("alles" + endung)), 0, self.zeilen)
            ziel = self.feld("ergebnis")[0]["ziel"]
            self.assertEqual(baum(ziel), vorher)
        self.assertEqual(os.path.basename(ziel), "alles (3)")
        self.assertEqual(baum(self.p("o")), vorher)
        self.tue("packe", pfade=[self.p("o")], name="alles.zip")
        self.assertEqual(self.feld("ergebnis")[0]["name"], "alles (2).zip")
        self.keine_teile()

    def boese(self, *eintraege):
        with tarfile.open(self.p("boese.tar"), "w") as t:
            for name, art, inhalt in eintraege:
                i = tarfile.TarInfo(name)
                i.type = art
                if art == tarfile.REGTYPE:
                    i.size = len(inhalt)
                    t.addfile(i, io.BytesIO(inhalt))
                else:
                    i.linkname = inhalt
                    t.addfile(i)
        code = self.tue("entpacke", pfad=self.p("boese.tar"))
        self.keine_teile()
        return code

    def test_nichts_landet_ausserhalb(self):
        R, S, L = tarfile.REGTYPE, tarfile.SYMTYPE, tarfile.LNKTYPE
        self.schreibe("opfer", "gut")
        self.assertEqual(self.boese(("../opfer", R, b"boese")), 1)
        self.assertEqual(self.boese(("gut", R, b"1"), ("a/../../opfer", R, b"boese")), 1)
        self.assertEqual(sorted(os.listdir(self.heim)), ["boese.tar", "opfer"])
        self.boese(("l", S, ".."), ("l/opfer", R, b"boese"))
        self.boese(("l", S, self.heim), ("l/opfer", R, b"boese"))
        self.boese(("h", L, self.p("opfer")), ("h", R, b"boese"))
        self.boese(("h", L, "../opfer"))
        self.assertEqual(self.lies("opfer"), b"gut")

    def test_links_nach_aussen_fallen_weg(self):
        R, S = tarfile.REGTYPE, tarfile.SYMTYPE
        self.assertEqual(self.boese((self.p("abs"), R, b"1"), ("raus", S, "../.."), ("abs-l", S, "/etc"), ("innen", S, "x"), ("x", R, b"1")), 0)
        self.assertFalse(os.path.exists(self.p("abs")))
        self.assertEqual([n for n in os.listdir(self.p("boese")) if os.path.islink(self.p("boese", n))], ["innen"])
        self.assertEqual(len(self.feld("hinweis")), 1)

    def test_kaputtes_archiv(self):
        q = self.schreibe("k.zip", b"PK\x03\x04kaputt")
        self.assertEqual(self.tue("entpacke", pfad=q), 1)
        self.assertEqual(os.listdir(self.heim), ["k.zip"])


class ArchivWieOrdner(Basis):
    def archiv(self):
        import zipfile
        self.schreibe("q/a/b/x.txt", "hallo")
        self.schreibe("q/a/y.md", "eins")
        with zipfile.ZipFile(self.p("p.zip"), "w") as z:
            z.write(self.p("q/a/b/x.txt"), "a/b/x.txt")
            z.write(self.p("q/a/y.md"), "a/y.md")
            z.writestr("../boese.txt", "nein")
            z.writestr("/abs.txt", "abs")
        with tarfile.open(self.p("p.tar.gz"), "w:gz") as t:
            t.add(self.p("q/a"), "a")
        return "archiv:" + self.p("p.zip") + "!"

    def namen(self):
        return [(e["name"], e["art"]) for z in self.feld("eintraege") for e in z]

    def test_lesen_wie_ordner(self):
        w = self.archiv()
        self.assertEqual(self.tue("liste", pfad=w), 0, self.zeilen)
        self.assertEqual(self.namen(), [("a", "ordner"), ("abs.txt", "text")])  # „..“ fällt weg
        self.assertFalse(self.feld("schreibbar")[0])
        self.assertEqual(self.tue("liste", pfad=w + "/a"), 0)
        self.assertEqual(self.namen(), [("b", "ordner"), ("y.md", "text")])
        self.assertEqual(self.tue("liste", pfad="archiv:" + self.p("p.tar.gz") + "!/a/b"), 0, self.zeilen)
        self.assertEqual(self.namen(), [("x.txt", "text")])
        self.assertEqual(self.tue("liste", pfad=w + "/fehlt"), 1)
        self.assertEqual(self.tue("text", pfad=w + "/a/b/x.txt"), 0)
        self.assertEqual(self.feld("text"), ["hallo"])
        self.assertEqual(self.tue("liste", pfad=w + "/../../etc"), 1)

    def test_herausholen(self):
        w = self.archiv()
        os.mkdir(self.p("ziel"))
        self.assertEqual(self.tue("archiv-hole", pfade=[w + "/a"], ziel=self.p("ziel")), 0, self.zeilen)
        self.assertEqual(baum(self.p("ziel")), {"a": "ordner", "a/b": "ordner", "a/b/x.txt": b"hallo", "a/y.md": b"eins"})
        self.assertEqual(self.tue("archiv-hole", pfade=[w + "/a/y.md"], ziel=self.p("ziel")), 0)
        self.assertEqual(self.feld("ergebnis")[0]["name"], "y.md")
        self.assertEqual(self.lies("ziel/y.md"), b"eins")
        # ohne Ziel: zum Ansehen in den Zwischenspeicher, nie daneben
        self.assertEqual(self.tue("archiv-hole", pfade=[w + "/a/b/x.txt"]), 0)
        z = self.feld("ergebnis")[0]["ziel"]
        self.assertTrue(z.startswith(os.path.join(self.heim, ".cache", "orchard", "archiv")), z)
        self.keine_teile()
        self.assertFalse(os.path.exists(os.path.join(self.t, "boese.txt")))

    def test_kaputt_und_unbekannt(self):
        self.schreibe("k.zip", b"PK\x03\x04kaputt")
        self.assertEqual(self.tue("liste", pfad="archiv:" + self.p("k.zip") + "!"), 1)
        self.schreibe("x.7z", b"7z")
        self.assertEqual(self.tue("liste", pfad="archiv:" + self.p("x.7z") + "!"), 1)


class Anpassen(Basis):
    def test_farbe_symbol_ansicht(self):
        os.makedirs(self.p("o/rot"))
        self.assertEqual(self.tue("anpassen", pfad=self.p("o/rot"), farbe="rot", symbol="star"), 0)
        self.assertEqual(self.tue("anpassen", pfad=self.p("o"), ansicht="spalten"), 0)
        self.assertEqual(self.tue("liste", pfad=self.p("o")), 0)
        self.assertEqual(self.feld("anpassung"), [{"ansicht": "spalten"}])
        e = [e for z in self.feld("eintraege") for e in z][0]
        self.assertEqual((e["farbe"], e["symbol"], "ansicht" in e), ("rot", "star", False))
        self.assertEqual(self.tue("anpassen", pfad=self.p("o/rot"), farbe="#ff0000"), 1)
        self.assertEqual(self.tue("anpassen", pfad=self.p("o/rot"), farbe="", symbol=""), 0)
        self.assertNotIn(self.p("o/rot"), D.anpassungen())
        self.assertEqual(stat.S_IMODE(os.stat(os.path.join(D.konfig(), "ordner.json")).st_mode), 0o600)

    def test_unlesbar_ist_leer(self):
        os.makedirs(D.konfig(), exist_ok=True)
        with open(os.path.join(D.konfig(), "ordner.json"), "w") as f:
            f.write("{kaputt")
        self.assertEqual(D.anpassungen(), {})


class Markierungen(Basis):
    def eintraege(self):
        return [e for z in self.feld("eintraege") for e in z]

    def test_farbe_setzen_listen_wegnehmen(self):
        a, b = self.schreibe("o/a.txt"), self.schreibe("o/b.txt")
        self.assertEqual(self.tue("markiere", pfade=[a, b], farbe="rot"), 0)
        self.assertEqual(self.tue("markiere", pfade=[a], farbe="blau"), 0)
        self.assertEqual(D.tag_verzeichnis()[a], ["rot", "blau"])
        self.assertEqual(stat.S_IMODE(os.stat(D.tag_datei()).st_mode), 0o600)
        self.tue("liste", pfad=self.p("o"))
        self.assertEqual({e["name"]: e.get("tags") for e in self.eintraege()}, {"a.txt": ["rot", "blau"], "b.txt": ["rot"]})
        self.tue("liste", pfad="markiert:rot")
        self.assertEqual(sorted(e["pfad"] for e in self.eintraege()), [a, b])
        self.assertEqual(self.feld("ordner"), ["markiert:rot"])
        self.assertEqual(self.tue("markiere", pfade=[b], farbe="rot", an=False), 0)
        self.tue("liste", pfad="markiert:rot")
        self.assertEqual([e["pfad"] for e in self.eintraege()], [a])
        self.assertEqual(self.tue("markiere", pfade=[a], farbe=""), 0)
        self.assertNotIn(a, D.tag_verzeichnis())
        self.assertEqual(self.tue("markiere", pfade=[a], farbe="pink"), 1)

    def test_umbenennen_und_verschieben_ziehen_mit(self):
        a = self.schreibe("o/a.txt")
        os.makedirs(self.p("z"))
        self.tue("markiere", pfade=[a], farbe="gruen")
        self.assertEqual(self.tue("benenne", pfad=a, name="c.txt"), 0)
        self.assertEqual(D.tag_verzeichnis(), {self.p("o/c.txt"): ["gruen"]})
        self.assertEqual(self.tue("verschiebe", pfade=[self.p("o")], ziel=self.p("z")), 0)
        self.assertEqual(D.tag_verzeichnis(), {self.p("z/o/c.txt"): ["gruen"]})
        self.tue("liste", pfad="markiert:gruen")
        self.assertEqual([e["pfad"] for e in self.eintraege()], [self.p("z/o/c.txt")])

    def test_kopie_traegt_farbe_im_attribut(self):
        a = self.schreibe("o/a.txt")
        os.makedirs(self.p("k"))
        self.tue("markiere", pfade=[a], farbe="gelb")
        if D.tag_attr(a) is None:
            self.skipTest("Laufwerk ohne erweiterte Attribute")
        self.assertEqual(self.tue("kopiere", pfade=[a], ziel=self.p("k")), 0)
        self.assertEqual(D.tag_attr(self.p("k/a.txt")), ["gelb"])

    def test_zuletzt_benutzt(self):
        a, b = self.schreibe("d/a.txt"), self.schreibe("d/b c.txt")
        os.makedirs(self.p(".local/share"), exist_ok=True)
        with open(self.p(".local/share/recently-used.xbel"), "w") as f:
            f.write('<?xml version="1.0"?><xbel version="1.0">'
                    '<bookmark href="file://%s" modified="2026-12-01T10:00:00Z" visited="2026-12-01T10:00:00Z"/>'
                    '<bookmark href="file://%s" modified="2026-12-20T10:00:00Z" visited="2026-12-20T10:00:00Z"/>'
                    '<bookmark href="file:///weg/gibt-es-nicht.txt" visited="2026-12-24T10:00:00Z"/>'
                    '<bookmark href="https://example.org/" visited="2026-12-24T10:00:00Z"/></xbel>' % (a, b.replace(" ", "%20")))
        env = os.environ.pop("XDG_DATA_HOME", None)
        try:
            self.assertEqual(D.zuletzt_benutzt(), [b, a])
        finally:
            if env is not None:
                os.environ["XDG_DATA_HOME"] = env


class Standard(Basis):
    def test_xdg_mime(self):
        app = os.path.join(self.heim, ".local/share/applications")
        os.makedirs(app)
        with open(os.path.join(app, "lesen.desktop"), "w") as f:
            f.write("[Desktop Entry]\nType=Application\nName=Lesen\nExec=lesen %f\nMimeType=text/plain;\n")
        bin_ = os.path.join(self.t, "bin")
        os.mkdir(bin_)
        with open(os.path.join(bin_, "xdg-mime"), "w") as f:
            f.write('#!/bin/sh\necho "$@" >> "%s"\n' % os.path.join(self.t, "aufrufe"))
        os.chmod(os.path.join(bin_, "xdg-mime"), 0o755)
        with mock.patch.dict(os.environ, {"PATH": bin_ + ":" + os.environ["PATH"], "XDG_DATA_HOME": os.path.join(self.heim, ".local/share")}):
            self.assertEqual(self.tue("standard", typ="text/plain", id="lesen.desktop"), 0, self.zeilen)
            self.assertEqual(self.tue("standard", typ="text/plain; rm", id="lesen.desktop"), 1)
            self.assertEqual(self.tue("standard", typ="text/plain", id="gibtsnicht.desktop"), 1)
        with open(os.path.join(self.t, "aufrufe")) as f:
            self.assertEqual(f.read(), "default lesen.desktop text/plain\n")


class Rueckgaengig(PapierkorbEigen):
    def test_aus_dem_papierkorb_zurueck(self):
        self.schreibe("a/eins.txt", "1")
        self.schreibe("a/zwei.txt", "2")
        self.assertEqual(self.tue("papierkorb", pfade=[self.p("a/eins.txt"), self.p("a/zwei.txt")]), 0)
        self.assertEqual(self.tue("aus-papierkorb", pfade=[self.p("a/eins.txt")]), 0, self.zeilen)
        self.assertEqual(self.lies("a/eins.txt"), b"1")
        self.assertFalse(os.path.exists(self.p("a/zwei.txt")))
        self.assertEqual(self.tue("aus-papierkorb", pfade=[self.p("a/eins.txt")]), 1)


class PdfVorschau(Basis):
    def test_ohne_poppler_klare_meldung(self):
        self.schreibe("d.pdf", b"%PDF-1.4\n")
        with mock.patch.object(D.shutil, "which", lambda n: None):
            self.assertEqual(self.tue("vorschaubild", pfad=self.p("d.pdf")), 1)
        self.schreibe("d.txt", "x")
        self.assertEqual(self.tue("vorschaubild", pfad=self.p("d.txt")), 1)


# Lädt den Helfer in einem eigenen Prozess und verändert vorher etwas daran.
VORSPANN = """
import importlib.machinery as m, importlib.util as u, sys, time, errno
l = m.SourceFileLoader('d', sys.argv[1]); d = u.module_from_spec(u.spec_from_loader('d', l)); l.exec_module(d)
sys.argv = sys.argv[1:]
"""


class Aufruf(Basis):
    """Über den echten Prozess: JSON, Signale, Zeitlimits."""

    @unittest.skipUnless(LINUX, "das Dateisystem des Mac nimmt nur gültiges UTF-8")
    def test_ungueltiges_utf8(self):
        n = os.fsdecode(b"kaputt\xff\xfe\n.txt")
        q = self.schreibe("a/" + n, "1")
        os.mkdir(self.p("z"))
        _, z = ruf("liste", {"pfad": self.p("a")})
        self.assertEqual(finde(z, "eintraege")[0][0]["name"], n)
        self.assertEqual(ruf("kopiere", {"pfade": [q], "ziel": self.p("z")})[0], 0)
        self.assertEqual(os.listdir(os.fsencode(self.p("z"))), [b"kaputt\xff\xfe\n.txt"])
        self.assertEqual(ruf("benenne", {"pfad": self.p("z", n), "name": n + "2"})[0], 0)
        self.assertEqual(ruf("papierkorb", {"pfade": [q]})[0], 0)
        _, z = ruf("liste", {"pfad": "papierkorb:"})
        e = finde(z, "eintraege")[0][0]
        self.assertEqual(e["ursprung"], q)
        self.assertEqual(ruf("wiederherstelle", {"pfade": [e["pfad"]]})[0], 0)
        self.assertTrue(os.path.exists(q))

    def test_uri_hin_und_zurueck(self):
        for p in ("/a b/ü#?%.txt", "/zeile\numbruch", os.fsdecode(b"/kaputt\xff")):
            self.assertEqual(D.aus_uri(D.zu_uri(p)), p)
        self.assertIsNone(D.aus_uri("http://example.com/x"))
        self.assertIsNone(D.aus_uri("file://server/x"))

    def test_abbruch_raeumt_auf(self):
        # Langsames Lesen, damit der Abbruch sicher mittendrin kommt; EXDEV erzwingt das Kopieren.
        code = VORSPANN + """
d.BLOCK = 4096
lesen, neu = d.os.read, d.umbenennen_neu
def langsam(f, n):
    time.sleep(0.02)
    return lesen(f, n)
def anderes(a, b):
    if d.TEIL not in a:
        raise OSError(errno.EXDEV, '')
    neu(a, b)
d.os.read, d.umbenennen_neu = langsam, anderes
sys.exit(d.main())
"""
        q = self.schreibe("gross", os.urandom(1 << 20))
        os.mkdir(self.p("z"))
        for befehl in ("kopiere", "verschiebe"):
            p = subprocess.Popen([sys.executable, "-c", code, HELFER, befehl, "-"], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
            p.stdin.write(json.dumps({"pfade": [q], "ziel": self.p("z")}).encode())
            p.stdin.close()
            ende = time.monotonic() + 10
            while not any(n.startswith(D.TEIL) for n in os.listdir(self.p("z"))) and time.monotonic() < ende:
                time.sleep(0.01)
            p.send_signal(signal.SIGTERM)
            aus = p.stdout.read()
            p.stdout.close()
            self.assertEqual((p.wait(10), json.loads(aus.splitlines()[-1])["error"]), (1, "Cancelled."))
            self.assertEqual((os.listdir(self.p("z")), os.path.getsize(q)), ([], 1 << 20))

    def test_fenster_weg_auftrag_laeuft_zu_ende(self):
        code = VORSPANN + """
lesen = d.os.read
d.BLOCK = 65536
def langsam(f, n):
    if n == d.BLOCK:
        time.sleep(0.03)
    return lesen(f, n)
d.os.read, d.benachrichtige = langsam, lambda gut: None
sys.exit(d.main())
"""
        q = self.schreibe("gross", os.urandom(1 << 20))
        os.mkdir(self.p("z"))
        p = subprocess.Popen([sys.executable, "-c", code, HELFER, "kopiere", "-"], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        p.stdin.write(json.dumps({"pfade": [q], "ziel": self.p("z")}).encode())
        p.stdin.close()
        p.stdout.readline()
        p.kill()
        p.stdout.close()
        p.wait(5)
        ende = time.monotonic() + 10
        while os.listdir(self.p("z")) != ["gross"] and time.monotonic() < ende:
            time.sleep(0.02)
        self.assertEqual(os.listdir(self.p("z")), ["gross"])
        self.assertEqual(self.lies("z/gross"), self.lies("gross"))

    def test_haengender_ordner_meldet_sich(self):
        code = VORSPANN + "d.os.scandir = lambda p: time.sleep(60)\nsys.exit(d.main())\n"
        t = time.monotonic()
        r = subprocess.run([sys.executable, "-c", code, HELFER, "liste", self.heim], capture_output=True, env={**os.environ, "ORCHARD_DATEIEN_STILL": "0.5"}, timeout=10)
        self.assertEqual(r.returncode, 1)
        self.assertIn("antwortet nicht", json.loads(r.stdout.splitlines()[-1])["fehler"])
        self.assertLess(time.monotonic() - t, 5)

    def test_beobachten(self):
        p = subprocess.Popen([HELFER, "beobachte", self.heim], stdout=subprocess.PIPE, env={**os.environ, "ORCHARD_DATEIEN_TAKT": "0.2"})
        try:
            self.assertEqual(json.loads(p.stdout.readline())["schlaeft"], LINUX)
            time.sleep(0.1)
            self.schreibe("neu", "1")
            self.assertEqual(json.loads(p.stdout.readline()), {"geaendert": True})
        finally:
            p.terminate()
            p.stdout.close()
            p.wait(5)

    def test_falsche_auftraege(self):
        self.assertEqual(subprocess.run([HELFER], capture_output=True).returncode, 64)
        r = subprocess.run([HELFER, "liste", "-"], input=b"quatsch", capture_output=True)
        self.assertEqual((r.returncode, set(json.loads(r.stdout))), (1, {"fehler", "error"}))
        self.assertEqual(ruf("liste", {"pfad": self.p("fehlt")})[1][0]["error"], "The folder does not exist.")
        self.assertEqual(ruf("einhaengen", {"geraet": "/dev/sda1; x"})[0], 1)


class Steckbrief(Basis):
    """Infobereich und Eigenschaften (da10): Bildmaße aus dem Dateikopf, Ordnerinhalt, Papierkorb-Zahl."""

    def png(self, w, h):
        kopf = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
        return b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + kopf + struct.pack(">I", zlib.crc32(b"IHDR" + kopf))

    def test_bildmasse(self):
        faelle = {
            "a.png": (self.png(640, 480), (640, 480)),
            "a.gif": (b"GIF89a" + struct.pack("<HH", 33, 44) + b"\0" * 20, (33, 44)),
            "a.bmp": (b"BM" + b"\0" * 16 + struct.pack("<ii", 120, -90) + b"\0" * 8, (120, 90)),
            "x.webp": (b"RIFF" + b"\0" * 4 + b"WEBPVP8X" + b"\0" * 8 + (299).to_bytes(3, "little") + (199).to_bytes(3, "little") + b"\0" * 4, (300, 200)),
            # JPEG: ein APP0-Abschnitt, dann der Bildkopf SOF0 mit Höhe 768 und Breite 1366
            "a.jpg": (b"\xff\xd8\xff\xe0" + struct.pack(">H", 16) + b"JFIF\0" + b"\0" * 9 + b"\xff\xc0" + struct.pack(">HBHH", 17, 8, 768, 1366) + b"\0" * 12, (1366, 768)),
            "kaputt.jpg": (b"\xff\xd8\xff", None),
            "endlos.jpg": (b"\xff\xd8\xff\xe0\x00\x00", None),
            "text.png": (b"hallo", None),
        }
        for n, (inhalt, soll) in faelle.items():
            self.assertEqual(D.bildmasse(self.schreibe(n, inhalt)), soll, n)
        self.assertIsNone(D.bildmasse(self.p("fehlt.png")))

    def test_steckbrief_bild_und_ordner(self):
        self.assertEqual(self.tue("steckbrief", pfad=self.schreibe("b/foto.png", self.png(10, 20))), 0)
        self.assertEqual(self.feld("steckbrief"), [{"masse": [10, 20]}])
        self.schreibe("b/.versteckt")
        self.assertEqual(self.tue("steckbrief", pfad=self.p("b")), 0)
        self.assertEqual(self.feld("steckbrief"), [{"inhalt": 1}])
        self.assertEqual(self.tue("steckbrief", pfad=self.p("b"), versteckt=True), 0)
        self.assertEqual(self.feld("steckbrief"), [{"inhalt": 2}])
        self.assertEqual(self.tue("steckbrief", pfad=self.schreibe("b/notiz.txt", "x")), 0)
        self.assertEqual(self.feld("steckbrief"), [{}])

    def test_steckbrief_fasst_netzordner_nicht_an(self):
        self.schreibe("netz/a")
        with mock.patch.object(D, "netzpunkte", lambda: [self.p("netz")]):
            self.assertEqual(self.tue("steckbrief", pfad=self.p("netz")), 0)
        self.assertEqual(self.feld("steckbrief"), [{}])

    def test_info_mit_massen_und_zugriff(self):
        q = self.schreibe("i/foto.png", self.png(64, 32))
        os.utime(q, (5000, 6000))
        self.assertEqual(self.tue("info", pfade=[q]), 0)
        i = self.feld("info")[0]
        self.assertEqual((i["masse"], i["zugriff"], i["zeit"]), ([64, 32], 5000, 6000))
        self.assertEqual(self.tue("info", pfade=[self.schreibe("i/t.txt", "x")]), 0)
        self.assertEqual(self.feld("info")[0]["masse"], [])

    def test_orte_zaehlt_den_papierkorb(self):
        with mock.patch.object(D, "geraeteliste", lambda: []), mock.patch.object(D, "einhaengungen", lambda: []):
            self.assertEqual(self.tue("orte"), 0)
            self.assertEqual({z["abschnitt"]: z["orte"] for z in self.zeilen}["papierkorb"], [{"anzahl": 0}])
            for n in ("eins", "zwei"):
                self.schreibe(".local/share/Trash/files/" + n)
            self.assertEqual(self.tue("orte"), 0)
            self.assertEqual({z["abschnitt"]: z["orte"] for z in self.zeilen}["papierkorb"], [{"anzahl": 2}])


class Terminalfarben(unittest.TestCase):
    def test_farben(self):
        with open(os.path.join(WURZEL, "orchard/terminal/farben.json"), encoding="utf-8") as f:
            liste = json.load(f)
        self.assertGreaterEqual(len(liste), 8)
        self.assertEqual(len({s["id"] for s in liste}), len(liste))
        self.assertEqual(liste[0]["id"], "orchard")
        for s in liste:
            self.assertTrue(s["de"] and s["en"], s["id"])
            self.assertTrue("dunkel" in s or "hell" in s, s["id"])
            for modus in ("dunkel", "hell"):
                f = s.get(modus)
                if f is None:
                    continue
                self.assertEqual(len(f["farben"]), 16, s["id"])
                self.assertTrue(all(re.fullmatch(r"#[0-9a-f]{6}", c) for c in [f["grund"], f["text"], *f["farben"]]), s["id"])
                self.assertGreater(kontrast(f["grund"], f["text"]), 7, (s["id"], modus))
                for i in [*range(1, 7), *range(9, 15)]:
                    self.assertGreater(kontrast(f["grund"], f["farben"][i]), 3, (s["id"], modus, i))


def kontrast(a, b):
    def hell(c):
        w = [int(c[i : i + 2], 16) / 255 for i in (1, 3, 5)]
        w = [v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4 for v in w]
        return 0.2126 * w[0] + 0.7152 * w[1] + 0.0722 * w[2]

    x, y = sorted((hell(a), hell(b)), reverse=True)
    return (x + 0.05) / (y + 0.05)


if __name__ == "__main__":
    unittest.main()
