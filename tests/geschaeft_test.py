#!/usr/bin/env python3
"""Tests für bin/orchard-geschaeft. Aufruf über tests/geschaeft_test.sh."""

import http.server
import importlib.machinery
import importlib.util
import json
import os
import random
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import zipfile
from concurrent.futures import ThreadPoolExecutor
from fractions import Fraction
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HELFER = ROOT / "bin/orchard-geschaeft"
ECHTES_TYPST = shutil.which("typst")

sys.dont_write_bytecode = True
os.environ["ORCHARD_LANG"] = "de"
_lader = importlib.machinery.SourceFileLoader("geschaeft", str(HELFER))
g = importlib.util.module_from_spec(importlib.util.spec_from_loader("geschaeft", _lader))
_lader.exec_module(g)

ATTRAPPEN = {
    # Das „PDF" enthält die übergebenen Daten, damit die Tests hineinsehen können.
    "typst": """#!/bin/sh
echo "$@" >>"$HOME/typst.log"
[ -f "$HOME/typst-kaputt" ] && { echo kaputt >&2; exit 1; }
for a in "$@"; do ziel="$a"; done
{ echo "%PDF-attrappe"; cat "$(dirname "$ziel")/daten.json"; } >"$ziel"
""",
    # Protokolliert Ziel und Befehl; die Datei ssh-<Wort> bestimmt den Exit-Code, ssh-langsam die Wartezeit.
    "ssh": """#!/bin/sh
while [ "$1" != "--" ]; do printf '%s ' "$1" >>"$HOME/ssh-optionen"; shift; done
shift
echo "$1|$#|$2" >>"$HOME/ssh.log"
case "$2" in
  "sh -c "*) printf 'Willkommen\\nplatte 93\\nlaufzeit 86400\\nupdates 4\\n'; exit "$(cat "$HOME/ssh-lage" 2>/dev/null || echo 0)" ;;
esac
wort="${2%% *}"
printf 'Ausgabe von %s \\033[31mrot\\033[0m äöü\\n' "$wort"
[ -f "$HOME/ssh-viel" ] && awk 'BEGIN { for (i = 0; i < 40000; i++) print "Zeile " i }'
[ "$(cat "$HOME/ssh-langsam" 2>/dev/null)" = "$wort" ] && sleep 30
exit "$(cat "$HOME/ssh-$wort" 2>/dev/null || echo 0)"
""",
    "xdg-open": '#!/bin/sh\necho "open $*" >>"$HOME/xdg.log"\n',
    "xdg-email": '#!/bin/sh\nfor a in "$@"; do printf "%s\\n" "[$a]" >>"$HOME/mail.log"; done\n',
}
FIRMA = {"name": "Muster GmbH", "inhaber": "Erika Muster", "strasse": "Musterweg 1", "plz": "12345", "ort": "Musterstadt", "steuernummer": "12/345/67890",
         "iban": "DE89 3704 0044 0532 0130 00", "email": "kontakt@example.com"}
KUNDE = {"name": "Beispiel AG", "strasse": "Beispielallee 2", "plz": "54321", "ort": "Beispielhausen", "email": "kunde@example.com"}


class Basis(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name) / "heim"
        self.stubs = Path(self.tmp.name) / "stubs"
        self.home.mkdir()
        self.stubs.mkdir()
        for name, inhalt in ATTRAPPEN.items():
            (self.stubs / name).write_text(inhalt, encoding="utf-8")
            (self.stubs / name).chmod(0o755)
        self.env = {"HOME": str(self.home), "PATH": f"{self.stubs}:/usr/bin:/bin", "ORCHARD_LANG": "de", "ORCHARD_HEUTE": "2026-06-15", "LC_ALL": "C.UTF-8"}
        self.basis = self.home / ".local/share/orchard"
        self.db = self.basis / "geschaeft.db"

    def tearDown(self):
        self.tmp.cleanup()

    def roh(self, befehl, d=None, **env):
        return subprocess.run([sys.executable, str(HELFER), befehl], input=json.dumps(d or {}), capture_output=True, text=True, encoding="utf-8", timeout=60, env={**self.env, **env})

    def ruf(self, befehl, d=None, **env):
        r = self.roh(befehl, d, **env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return json.loads(r.stdout.splitlines()[-1])

    def fehler(self, befehl, d=None, **env):
        r = self.roh(befehl, d, **env)
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertNotIn("Traceback", r.stderr)
        o = json.loads(r.stdout.splitlines()[-1])
        self.assertTrue(o["fehler"] and o["error"])
        return o

    def firma(self, **mehr):
        self.ruf("firma-speichern", {"firma": {**FIRMA, **mehr}})

    def kunde(self, **mehr):
        return self.ruf("kunde-speichern", {"kunde": {**KUNDE, **mehr}})["id"]

    def entwurf(self, kunde, positionen=None, **mehr):
        p = positionen or [{"text": "Webseite", "einheit": "Std.", "menge": "10", "preis": "80,00", "satz": 19}]
        return self.ruf("beleg-speichern", {"beleg": {"art": "rechnung", "kunde_id": kunde, "leistung_von": "01.06.2026", "positionen": p, **mehr}})["id"]

    def rechnung(self, kunde=None, positionen=None, **mehr):
        nr = self.entwurf(kunde or self.kunde(), positionen, **mehr)
        return nr, self.ruf("beleg-ausstellen", {"id": nr})["nummer"]

    def sql(self, befehl, *werte):
        con = sqlite3.connect(self.db)
        try:
            with con:
                return con.execute(befehl, werte).fetchall()
        finally:
            con.close()


class Rechnen(unittest.TestCase):
    def test_runden(self):
        self.assertEqual([g.runde(g.Decimal(x)) for x in ("0.5", "1.5", "2.5", "-0.5", "-2.5", "2.4999")], [1, 2, 3, -1, -3, 2])
        # 0,125 Std. × 100,20 € = 12,525 € → 12,53 €
        self.assertEqual(g.summen([{"menge_milli": 125, "preis_cent": 10020, "satz": 19}], False)["netto_cent"], 1253)

    def test_gemischte_saetze(self):
        s = g.summen([{"menge_milli": 1000, "preis_cent": 10005, "satz": 19}, {"menge_milli": 3000, "preis_cent": 333, "satz": 7},
                      {"menge_milli": 1000, "preis_cent": 5000, "satz": 0}, {"menge_milli": 2000, "preis_cent": 1, "satz": 19}], False)
        self.assertEqual(s["saetze"], [{"satz": 19, "netto_cent": 10007, "steuer_cent": 1901}, {"satz": 7, "netto_cent": 999, "steuer_cent": 70}, {"satz": 0, "netto_cent": 5000, "steuer_cent": 0}])
        self.assertEqual((s["netto_cent"], s["steuer_cent"], s["brutto_cent"]), (16006, 1971, 17977))
        self.assertEqual(g.summen([{"menge_milli": 1000, "preis_cent": 10005, "satz": 19}], True)["brutto_cent"], 10005)

    def test_zufall_gegen_brueche(self):
        z = random.Random(1)

        def genau(b):
            return (1 if b >= 0 else -1) * int(abs(b) + Fraction(1, 2))

        for _ in range(3000):
            pos = [{"menge_milli": z.randint(1, 20000), "preis_cent": z.randint(-500, 99999), "satz": z.choice((19, 7, 0))} for _ in range(z.randint(1, 6))]
            s = g.summen(pos, False)
            je = {}
            for p in pos:
                je[p["satz"]] = je.get(p["satz"], 0) + genau(Fraction(p["menge_milli"] * p["preis_cent"], 1000))
            self.assertEqual(s["brutto_cent"], sum(n + genau(Fraction(n * satz, 100)) for satz, n in je.items()))
            # Die Stornorechnung hebt immer auf den Cent auf.
            self.assertEqual(g.summen([{**p, "menge_milli": -p["menge_milli"]} for p in pos], False)["brutto_cent"], -s["brutto_cent"])

    def test_zahlen_lesen(self):
        gut = {"1.234,56": 123456, "1234,5": 123450, "1234.56": 123456, "1,234.56": 123456, "0,01": 1, "-12,30": -1230, "1 000,00 €": 100000, "1.234.567": 123456700, "5": 500}
        self.assertEqual({k: g.cent(k) for k in gut}, gut)
        for s in ("", "abc", "1,234", "1.234", "1,2,3", "1e5", "NaN", "--1", "12.34,56", "99999999999"):
            with self.assertRaises(g.Fehler, msg=s):
                g.cent(s)
        self.assertEqual([g.milli(x) for x in ("1,5", "0.125", "3")], [1500, 125, 3000])
        for s in ("0", "-1", "1,2345", "1.500"):
            with self.assertRaises(g.Fehler, msg=s):
                g.milli(s)
        g.DEUTSCH = False
        try:
            self.assertEqual([g.milli(x) for x in ("1.125", "1,5")], [1125, 1500])
            self.assertEqual(g.milli(g.pos_feld({"menge_milli": 1125, "preis_cent": 1})["menge"]), 1125)
            for s in ("1,125",):
                with self.assertRaises(g.Fehler, msg=s):
                    g.milli(s)
            with self.assertRaises(g.Fehler):
                g.cent("1.125")
        finally:
            g.DEUTSCH = True

    def test_monate(self):
        self.assertEqual([g.monate_weiter("2026-01-31", n) for n in (1, 2, 13)], ["2026-02-28", "2026-03-31", "2027-02-28"])
        self.assertEqual(g.monate_weiter("2024-02-29", 12), "2025-02-28")

    def test_geldtext(self):
        self.assertEqual([g.geld_de(c) for c in (0, 5, 123456789, -1230)], ["0,00 €", "0,05 €", "1.234.567,89 €", "−12,30 €"])


class Belege(Basis):
    def test_ohne_daten(self):
        self.assertEqual(self.ruf("kurz"), {"offen_cent": 0, "ueberfaellig": 0, "wartungen_faellig": 0, "warnungen": [], "aufgaben_faellig": 0, "mahnbar": 0, "zeit_laeuft": None})
        self.ruf("ueberblick")
        self.assertFalse(self.basis.exists(), "Lesen legt nichts an")

    def test_ausstellen_und_zahlen(self):
        self.firma()
        nr, nummer = self.rechnung()
        self.assertEqual(nummer, "RE-2026-001")
        b = self.ruf("beleg", {"id": nr})["beleg"]
        self.assertEqual((b["netto_cent"], b["steuer_cent"], b["brutto_cent"], b["faellig_am"], b["zustand"]), (80000, 15200, 95200, "2026-06-29", "offen"))
        pdf = self.basis / "geschaeft/rechnungen/RE-2026-001.pdf"
        self.assertEqual(g.pruefsumme(pdf), self.sql("SELECT pdf_sha256 FROM belege")[0][0])
        self.assertEqual([oct(p.stat().st_mode & 0o777) for p in (self.db, pdf, pdf.parent, pdf.parent.parent)], ["0o600", "0o400", "0o700", "0o700"])
        self.assertEqual(self.ruf("zahlung", {"id": nr, "betrag": "400,00"}), {"ok": True, "offen_cent": 55200, "zustand": "teilbezahlt"})
        self.assertIn("mehr als offen", self.fehler("zahlung", {"id": nr, "betrag": "552,01"})["fehler"])
        self.assertEqual(self.ruf("kurz", ORCHARD_HEUTE="2026-06-29")["ueberfaellig"], 0)
        k = self.ruf("kurz", ORCHARD_HEUTE="2026-06-30")
        self.assertEqual((k["offen_cent"], k["ueberfaellig"]), (55200, 1))
        self.assertEqual(self.ruf("zahlung", {"id": nr, "betrag": "552"})["zustand"], "bezahlt")
        self.ruf("zahlung", {"id": nr, "betrag": "-552", "notiz": "Tippfehler"})
        self.fehler("zahlung", {"id": nr, "betrag": "-400,01"})
        self.assertEqual(self.ruf("kurz")["offen_cent"], 55200)
        # Einnahmen ohne Steuer: Die Anteile der Teilzahlungen ergeben zusammen genau die Steuer.
        self.ruf("zahlung", {"id": nr, "betrag": "552"})
        s = self.ruf("ueberblick")["summe"]
        self.assertEqual((s["einnahmen_cent"], s["ust_cent"]), (80000, 15200))

    def test_unveraenderlich(self):
        self.firma()
        k = self.kunde()
        nr, _ = self.rechnung(k)
        self.ruf("zahlung", {"id": nr, "betrag": "10"})
        zweite = self.entwurf(k)
        vorher = "\n".join(self._auszug())
        self.fehler("beleg-speichern", {"beleg": {"id": nr, "kunde_id": k, "positionen": []}})
        self.fehler("beleg-loeschen", {"id": nr})
        self.fehler("beleg-ausstellen", {"id": nr})
        for befehl in ("UPDATE belege SET brutto_cent = 1, netto_cent = 1, steuer_cent = 0 WHERE id = 1", "UPDATE belege SET status = 'entwurf' WHERE id = 1", "UPDATE belege SET titel = 'x' WHERE id = 1",
                       "DELETE FROM belege WHERE id = 1", "UPDATE positionen SET preis_cent = 1 WHERE beleg_id = 1", "DELETE FROM positionen WHERE beleg_id = 1",
                       "INSERT INTO positionen (beleg_id, pos, text, menge_milli, preis_cent, satz) VALUES (1, 2, 'x', 1, 1, 19)", "UPDATE positionen SET beleg_id = 1 WHERE beleg_id = 2", "UPDATE positionen SET beleg_id = 2 WHERE beleg_id = 1",
                       "INSERT OR REPLACE INTO belege (id, art, kunde_id, erstellt) VALUES (1, 'rechnung', 1, 'x')", "UPDATE OR REPLACE belege SET nummer = 'RE-2026-001' WHERE id = 2", "UPDATE OR REPLACE belege SET id = 1 WHERE id = 2",
                       "INSERT OR REPLACE INTO positionen (id, beleg_id, pos, text, menge_milli, preis_cent, satz) VALUES (1, 2, 1, 'x', 1, 1, 19)", "UPDATE OR REPLACE positionen SET id = 1 WHERE beleg_id = 2",
                       "INSERT INTO belege (art, status, nummer, kunde_id, erstellt) VALUES ('rechnung', 'ausgestellt', 'X', 1, 'x')",
                       "UPDATE zahlungen SET cent = 5", "DELETE FROM zahlungen", "INSERT OR REPLACE INTO zahlungen VALUES (1, 1, '2026-01-01', 5, '', 'x')", "UPDATE nummernkreis SET letzte = 0", "DELETE FROM nummernkreis",
                       "INSERT OR REPLACE INTO nummernkreis VALUES ('rechnung', 2026, 0)"):
            with self.assertRaises(sqlite3.IntegrityError, msg=befehl):
                self.sql(befehl)
        self.assertEqual("\n".join(self._auszug()), vorher)
        # Neue Firmen- und Kundendaten ändern die alte Rechnung nicht.
        self.firma(name="Neuer Name")
        self.ruf("kunde-speichern", {"kunde": {**KUNDE, "id": k, "name": "Umbenannt"}})
        self.assertEqual(self.ruf("beleg", {"id": nr})["beleg"]["empfaenger"]["name"], "Beispiel AG")
        self.assertTrue(self.ruf("kunde-loeschen", {"id": k})["archiviert"])
        self.ruf("beleg-loeschen", {"id": zweite})

    def _auszug(self):
        con = sqlite3.connect(self.db)
        try:
            return list(con.iterdump())
        finally:
            con.close()

    def test_veraendertes_pdf_faellt_auf(self):
        self.firma()
        nr, _ = self.rechnung()
        pdf = self.basis / "geschaeft/rechnungen/RE-2026-001.pdf"
        self.assertEqual(self.ruf("pdf", {"id": nr})["pfad"], str(pdf))
        pdf.chmod(0o600)
        pdf.write_bytes(b"%PDF gefaelscht")
        self.assertTrue(self.fehler("pdf", {"id": nr})["archiv"])
        pdf.unlink()
        self.assertTrue(self.fehler("pdf", {"id": nr})["archiv"])
        self.assertIn('"kopie": true', Path(self.ruf("pdf", {"id": nr, "kopie": True})["pfad"]).read_text(encoding="utf-8"))

    def test_gleichzeitig_ausstellen(self):
        self.firma()
        k = self.kunde()
        ids = [self.entwurf(k) for _ in range(6)]
        with ThreadPoolExecutor(12) as p:
            # Jeder Entwurf doppelt: genau einer von beiden gewinnt.
            erg = list(p.map(lambda nr: self.roh("beleg-ausstellen", {"id": nr}), ids + ids))
        nummern = sorted(json.loads(r.stdout)["nummer"] for r in erg if r.returncode == 0)
        self.assertEqual(nummern, [f"RE-2026-{n:03d}" for n in range(1, 7)])

    def test_fehlschlag_verbraucht_keine_nummer(self):
        self.firma()
        nr = self.entwurf(self.kunde())
        (self.home / "typst-kaputt").touch()
        self.assertIn("nichts ausgestellt", self.fehler("beleg-ausstellen", {"id": nr})["fehler"])
        (self.stubs / "typst").rename(self.stubs / "weg")
        self.assertIn("pacman -S typst", self.fehler("beleg-ausstellen", {"id": nr}, PATH=str(self.stubs))["fehler"])
        self.assertEqual(self.ruf("beleg", {"id": nr})["beleg"]["zustand"], "entwurf")
        (self.stubs / "weg").rename(self.stubs / "typst")
        (self.home / "typst-kaputt").unlink()
        # Ein PDF, das ein Absturz hinterlassen hat, wird aufgehoben und nicht überschrieben.
        rest = self.basis / "geschaeft/rechnungen/RE-2026-001.pdf"
        rest.write_text("Rest")
        self.assertIn("geändert", self.fehler("beleg-ausstellen", {"id": nr, "erwartet_cent": 1})["fehler"])
        self.assertEqual(self.ruf("beleg-ausstellen", {"id": nr, "erwartet_cent": 95200})["nummer"], "RE-2026-001")
        self.assertEqual([p.read_text() for p in rest.parent.glob("*.alt-*")], ["Rest"])

    def test_pflichtangaben(self):
        k = self.kunde(strasse="")
        nr = self.entwurf(k, leistung_von="")
        fehlt = {x["de"] for x in self.fehler("beleg-ausstellen", {"id": nr})["fehlt"]}
        self.assertEqual(fehlt, {"Dein Name oder Firmenname", "Deine vollständige Anschrift", "Vollständige Anschrift des Kunden", "Deine Steuernummer oder USt-IdNr.", "Zeitpunkt der Leistung"})
        self.firma()
        k = self.kunde()
        for pos, mehr in (([{"text": "", "menge": "1", "preis": "1"}], {}), ([{"text": "x", "menge": "1", "preis": "1", "satz": 0}], {}), ([{"text": "x", "menge": "1", "preis": "-1"}], {}), ([], {})):
            nr = self.entwurf(k, pos or None, **mehr) if pos else self.ruf("beleg-speichern", {"beleg": {"art": "rechnung", "kunde_id": k, "leistung_von": "2026-06-01", "positionen": []}})["id"]
            self.assertEqual(len(self.fehler("beleg-ausstellen", {"id": nr})["fehlt"]), 1)
        nr = self.entwurf(k, [{"text": "x", "menge": "1", "preis": "1", "satz": 0}], steuerhinweis="Steuerschuldnerschaft des Leistungsempfängers")
        self.ruf("beleg-ausstellen", {"id": nr})

    def test_kleinunternehmer(self):
        self.firma(kleinunternehmer=True)
        nr, _ = self.rechnung()
        self.assertEqual(self.ruf("beleg", {"id": nr})["beleg"]["brutto_cent"], 80000)
        pdf = (self.basis / "geschaeft/rechnungen/RE-2026-001.pdf").read_text(encoding="utf-8")
        self.assertIn("§ 19 UStG", pdf)
        self.assertNotIn("Umsatzsteuer 19", pdf)
        # Wechsel zur Regelbesteuerung: Das Storno der alten Rechnung bleibt ohne Steuer.
        self.firma(kleinunternehmer=False)
        s = self.ruf("storno", {"id": nr})["id"]
        self.assertEqual(self.ruf("beleg", {"id": s})["beleg"]["brutto_cent"], -80000)

    def test_storno(self):
        self.firma()
        nr, _ = self.rechnung(positionen=[{"text": "A", "menge": "0,333", "preis": "99,99", "satz": 19}, {"text": "B", "menge": "1,5", "preis": "3,33", "satz": 7}])
        b = self.ruf("beleg", {"id": nr})["beleg"]
        self.ruf("zahlung", {"id": nr, "betrag": "10"})
        s = self.ruf("storno", {"id": nr, "grund": "Falscher Betrag"})
        self.assertEqual(s["nummer"], "RE-2026-002")
        x = self.ruf("beleg", {"id": s["id"]})["beleg"]
        self.assertEqual([x[f] for f in ("netto_cent", "steuer_cent", "brutto_cent")], [-b[f] for f in ("netto_cent", "steuer_cent", "brutto_cent")])
        self.assertIn("schon storniert", self.fehler("storno", {"id": nr})["fehler"])
        self.fehler("storno", {"id": s["id"]})
        kurz = self.ruf("kurz")
        self.assertEqual((kurz["offen_cent"], kurz["warnungen"]), (0, ["RE-2026-001: 10,00 € zurückzahlen (storniert)"]))
        self.ruf("zahlung", {"id": nr, "betrag": "-10"})
        self.assertEqual(self.ruf("kurz")["warnungen"], [])
        self.assertEqual(self.ruf("beleg", {"id": nr})["beleg"]["zustand"], "storniert")

    def test_jahreswechsel_und_muster(self):
        self.firma()
        k = self.kunde()
        a, b = self.entwurf(k), self.entwurf(k)
        self.assertEqual(self.ruf("beleg-ausstellen", {"id": a}, ORCHARD_HEUTE="2026-12-31")["nummer"], "RE-2026-001")
        self.assertEqual(self.ruf("beleg-ausstellen", {"id": b}, ORCHARD_HEUTE="2027-01-01")["nummer"], "RE-2027-001")
        c = self.entwurf(k)
        self.assertIn("Uhr", self.fehler("beleg-ausstellen", {"id": c}, ORCHARD_HEUTE="2026-12-31")["fehler"])
        self.ruf("firma-speichern", {"firma": {"muster_rechnung": "{JJ}/{NNNN}"}, "naechste": {"rechnung": 42}}, ORCHARD_HEUTE="2027-01-01")
        self.assertEqual(self.ruf("beleg-ausstellen", {"id": c}, ORCHARD_HEUTE="2027-01-01")["nummer"], "27/0042")
        self.assertTrue((self.basis / "geschaeft/rechnungen/27-0042.pdf").exists())
        self.assertIn("mindestens 43", self.fehler("firma-speichern", {"naechste": {"rechnung": 5}}, ORCHARD_HEUTE="2027-01-01")["fehler"])
        for m in ("RE-{NNN}", "RE-{JJJJ}", "{JJJJ}{N}{N}", "AN-{JJJJ}-{N}", "#{JJJJ}{N}"):
            self.fehler("firma-speichern", {"firma": {"muster_rechnung": m}})
        self.fehler("firma-speichern", {"firma": {"iban": "DE89 3704 0044 0532 0130 01"}})

    def test_angebot_wird_rechnung(self):
        self.firma()
        k = self.kunde()
        a = self.ruf("beleg-speichern", {"beleg": {"art": "angebot", "kunde_id": k, "gueltig_bis": "2026-07-01", "positionen": [{"text": "x", "menge": "2", "preis": "50"}]}})["id"]
        self.fehler("umwandeln", {"id": a})
        self.assertEqual(self.ruf("beleg-ausstellen", {"id": a})["nummer"], "AN-2026-001")
        self.assertEqual(self.ruf("beleg", {"id": a}, ORCHARD_HEUTE="2026-07-02")["beleg"]["zustand"], "abgelaufen")
        r = self.ruf("umwandeln", {"id": a})["id"]
        self.fehler("umwandeln", {"id": a})
        o = self.ruf("beleg", {"id": r})
        self.assertEqual((o["beleg"]["zustand"], o["summen"]["brutto_cent"]), ("entwurf", 11900))
        self.assertEqual(self.ruf("beleg", {"id": a})["beleg"]["zustand"], "angenommen")
        self.assertEqual(self.ruf("kurz")["offen_cent"], 0, "Angebote sind keine Forderung")

    def test_wiederkehrend(self):
        self.firma()
        v = self.ruf("vertrag-speichern", {"vertrag": {"kunde_id": self.kunde(), "titel": "Wartung", "monate": 1, "naechste": "31.01.2026", "positionen": [{"text": "Pauschale", "menge": "1", "preis": "49,90"}]}})["id"]
        self.assertEqual(self.ruf("vertraege-entwerfen", {}, ORCHARD_HEUTE="2026-03-31")["neu"], 3)
        self.assertEqual(self.ruf("vertraege-entwerfen", {}, ORCHARD_HEUTE="2026-03-31")["neu"], 0)
        self.assertEqual(self.sql("SELECT status, leistung_von, leistung_bis FROM belege ORDER BY id"), [("entwurf", "2026-01-31", "2026-02-27"), ("entwurf", "2026-02-28", "2026-03-30"), ("entwurf", "2026-03-31", "2026-04-29")])
        self.assertEqual(self.ruf("vertraege")["vertraege"][0]["naechste"], "2026-04-30")
        self.ruf("vertrag-loeschen", {"id": v})

    def test_sonderzeichen(self):
        boese = '#eval("1") $x$ *fett* _k_ <a> @b `c` \\ "; DROP TABLE belege; -- =1+1 äöüß € 🍏'
        self.firma(name=boese)
        nr, _ = self.rechnung(self.kunde(name=boese), [{"text": boese + "\nzweite Zeile", "menge": "1", "preis": "1"}], titel=boese)
        roh = (self.basis / "geschaeft/rechnungen/RE-2026-001.pdf").read_text(encoding="utf-8").split("\n", 1)[1]
        d = json.loads(roh)
        self.assertEqual((d["an"][0], d["betreff"], d["positionen"][0]["text"]), (boese, boese, boese + "\nzweite Zeile"))
        log = (self.home / "typst.log").read_text(encoding="utf-8")
        self.assertNotIn("DROP", log, "Nutzertext steht nie in den Argumenten")
        self.assertEqual(len(self.ruf("suche", {"text": "DROP äöüß"})["treffer"]), 2)
        self.ruf("mail", {"id": nr})
        for _ in range(50):
            if (self.home / "mail.log").exists():
                break
            time.sleep(0.05)
        self.assertIn("[kunde@example.com]", (self.home / "mail.log").read_text(encoding="utf-8"))
        self.fehler("kunde-speichern", {"kunde": {**KUNDE, "email": "--attach=/etc/passwd@example.com"}})

    @unittest.skipUnless(ECHTES_TYPST, "typst ist nicht installiert")
    def test_echtes_typst(self):
        (self.stubs / "typst").unlink()
        (self.stubs / "typst").symlink_to(ECHTES_TYPST)
        boese = '#panic("x") $x$ *f* _k_ <a> @b `c` \\ #read("/etc/passwd") = // /* äöüß'
        self.firma(name=boese, kleinunternehmer=False)
        nr, _ = self.rechnung(self.kunde(name=boese), [{"text": boese, "menge": "1", "preis": "1", "satz": s} for s in (19, 7)], einleitung=boese, schluss=boese)
        self.assertTrue((self.basis / "geschaeft/rechnungen/RE-2026-001.pdf").read_bytes().startswith(b"%PDF"))
        if shutil.which("pdftotext"):
            t = subprocess.run(["pdftotext", "-layout", str(self.basis / "geschaeft/rechnungen/RE-2026-001.pdf"), "-"], capture_output=True, text=True, timeout=20).stdout
            self.assertIn('#panic("x") $x$ *f* _k_ <a> @b `c`', t)
        self.ruf("storno", {"id": nr})


class Ausgaben(Basis):
    def test_ausgabe(self):
        self.firma()
        beleg = self.home / "Beleg ä #1.PDF"
        beleg.write_bytes(b"%PDF 1")
        a = {"datum": "2026-06-01", "text": "Server", "lieferant": "Beispiel Hosting", "brutto": "11,90", "vorsteuer": "1,90", "quelle": str(beleg)}
        self.ruf("ausgabe-speichern", {"ausgabe": a})
        nr = self.ruf("ausgabe-speichern", {"ausgabe": a})["id"]
        self.assertEqual(sorted(p.name for p in (self.basis / "geschaeft/belege").iterdir()), ["2026-06-01-Beleg-ä-1-2.PDF", "2026-06-01-Beleg-ä-1.PDF"])
        self.assertTrue(beleg.exists())
        s = self.ruf("ueberblick")["summe"]
        self.assertEqual((s["ausgaben_cent"], s["vorsteuer_cent"], s["gewinn_cent"]), (2000, 380, -2000))
        self.assertEqual([self.ruf("vorsteuer", {"brutto": b, "satz": s})["vorsteuer"] for b, s in (("11,90", 19), ("10,00", 19), ("32,10", 7), ("5", 0))], ["1,90", "1,60", "2,10", "0,00"])
        self.fehler("ausgabe-speichern", {"ausgabe": {**a, "vorsteuer": "5"}})
        self.assertEqual(len(list((self.basis / "geschaeft/belege").iterdir())), 2, "Nach einem Fehler bleibt keine Kopie liegen")
        self.ruf("ausgabe-loeschen", {"id": nr})
        self.assertEqual(self.ruf("ueberblick")["summe"]["ausgaben_cent"], 1000)
        self.assertEqual(len(list((self.basis / "geschaeft/belege").iterdir())), 2)


class Sicherungen(Basis):
    def ordner(self):
        return self.basis / "geschaeft/sicherungen"

    def test_taeglich_und_dreissig(self):
        self.firma()
        self.assertEqual(list(self.ordner().iterdir()), [])
        for i in range(1, 29):
            (self.ordner() / f"geschaeft-2025-02-{i:02d}.db").touch()
        for tag in ("2026-06-16", "2026-06-17", "2026-06-18"):
            for _ in range(2):
                self.ruf("kunde-speichern", {"kunde": {**KUNDE, "name": tag}}, ORCHARD_HEUTE=tag)
        namen = sorted(p.name for p in self.ordner().iterdir())
        self.assertEqual((len(namen), namen[0], namen[-1]), (30, "geschaeft-2025-02-02.db", "geschaeft-2026-06-18.db"))
        # Die Liste sortiert nach dem Namen: Die Dateizeit stimmt nach einem Umzug nicht mehr.
        os.utime(self.ordner() / namen[0])
        os.utime(self.ordner() / namen[-1], (1, 1))
        self.assertEqual([x["name"] for x in self.ruf("sicherungen")["sicherungen"]], namen[::-1])
        # Der Stand ist der vor der ersten Änderung des Tages.
        con = sqlite3.connect(self.ordner() / "geschaeft-2026-06-17.db")
        self.assertEqual(con.execute("SELECT COUNT(*) FROM kunden").fetchone()[0], 2)
        con.close()

    def test_einspielen_vergibt_keine_nummer_doppelt(self):
        self.firma()
        k = self.kunde()
        self.rechnung(k)
        self.ruf("kunde-speichern", {"kunde": KUNDE}, ORCHARD_HEUTE="2026-06-16")
        spaet = self.entwurf(k)
        self.ruf("beleg-ausstellen", {"id": spaet}, ORCHARD_HEUTE="2026-06-16")
        datei = str(self.ordner() / "geschaeft-2026-06-16.db")
        p = self.ruf("sicherung-pruefen", {"datei": datei})
        self.assertEqual((p["belege"], p["fehlen"]), (1, ["RE-2026-002"]))
        self.ruf("einspielen", {"datei": datei})
        self.assertEqual(len(self.ruf("belege")["belege"]), 1)
        self.assertEqual(len(list(self.ordner().glob("vor-einspielen-*.db"))), 1)
        nr = self.entwurf(k)
        self.assertEqual(self.ruf("beleg-ausstellen", {"id": nr}, ORCHARD_HEUTE="2026-06-16")["nummer"], "RE-2026-003")
        self.assertEqual(oct(self.db.stat().st_mode & 0o777), "0o600")

    def test_kaputte_datenbank(self):
        self.firma()
        self.rechnung()
        self.ruf("kunde-speichern", {"kunde": KUNDE}, ORCHARD_HEUTE="2026-06-16")
        gut = self.ordner() / "geschaeft-2026-06-16.db"
        muell = b"kein SQLite " * 500
        self.db.write_bytes(muell)
        for e in ("-wal", "-shm"):
            Path(f"{self.db}{e}").unlink(missing_ok=True)
        for befehl, d in (("kurz", {}), ("kunde-speichern", {"kunde": KUNDE}), ("export", {})):
            self.assertTrue(self.fehler(befehl, d).get("kaputt"))
        self.assertEqual(self.db.read_bytes(), muell, "Nichts überschrieben")
        self.assertIsNone(self.ruf("sicherung-pruefen", {"datei": str(gut)})["fehlen"])
        self.ruf("einspielen", {"datei": str(gut)})
        self.assertEqual(len(self.ruf("belege")["belege"]), 1)
        self.assertEqual([p.read_bytes() for p in self.ordner().glob("beschaedigt-*.db.alt")], [muell])
        # Fehlt die Datei ganz, beginnt die Zählung nicht still von vorn.
        self.db.unlink()
        self.assertTrue(self.fehler("firma")["kaputt"])
        self.assertTrue(self.fehler("kunde-speichern", {"kunde": KUNDE})["kaputt"])
        # Beschädigte Seite mitten in der Datei: keine Sicherung davon, keine Änderung.
        self.ruf("einspielen", {"datei": str(gut)})
        roh = bytearray(self.db.read_bytes())
        for i in range(4096, len(roh), 4096):
            roh[i:i + 64] = b"\xff" * 64
        self.db.write_bytes(roh)
        self.assertTrue(self.fehler("kunde-speichern", {"kunde": KUNDE}, ORCHARD_HEUTE="2026-06-20").get("kaputt"))
        self.assertFalse((self.ordner() / "geschaeft-2026-06-20.db").exists())

    def test_fremde_datei(self):
        self.firma()
        fremd = self.home / "fremd.db"
        con = sqlite3.connect(fremd)
        con.execute("CREATE TABLE x (y)")
        con.commit()
        con.close()
        (self.home / "x.txt").write_text("Hallo")
        for d in (fremd, self.home / "x.txt", self.home / "fehlt.db"):
            self.fehler("einspielen", {"datei": str(d)})
        self.assertEqual(self.ruf("firma")["firma"]["name"], "Muster GmbH")

    def test_export_und_zurueck(self):
        self.firma()
        nr, _ = self.rechnung(self.kunde(name="=cmd()"))
        self.ruf("storno", {"id": nr})
        (self.home / "Dokumente").mkdir()
        pfad = self.ruf("export")["pfad"]
        self.assertTrue(pfad.startswith(str(self.home / "Dokumente")))
        self.assertEqual(oct(os.stat(pfad).st_mode & 0o777), "0o600")
        with zipfile.ZipFile(pfad) as z:
            self.assertLessEqual({"geschaeft.db", "rechnungen.csv", "kunden.csv", "ausgaben.csv", "zahlungen.csv", "rechnungen/RE-2026-001.pdf"}, set(z.namelist()))
            csv = z.read("rechnungen.csv").decode("utf-8-sig")
            self.assertIn(";'=cmd();", csv)
            self.assertIn(";952,00;", csv)
            self.assertIn(";-952,00;", csv)
        # Ein böser Pfad im Archiv landet nirgends.
        with zipfile.ZipFile(pfad, "a") as z:
            z.writestr("rechnungen/../../../boese.txt", "x")
            z.writestr("../boese.txt", "x")
        shutil.rmtree(self.basis)
        self.ruf("einspielen", {"datei": pfad})
        self.assertEqual(self.ruf("pdf", {"id": nr})["pfad"], str(self.basis / "geschaeft/rechnungen/RE-2026-001.pdf"))
        self.assertEqual(list(Path(self.tmp.name).rglob("boese.txt")), [])
        self.assertEqual(self.rechnung()[1], "RE-2026-003")

    def test_neuere_version(self):
        self.firma()
        self.sql("PRAGMA user_version = 99")
        self.assertIn("neueren", self.fehler("firma")["fehler"])


class Wartung(Basis):
    PLAN = {"ssh": "kunde1", "sicherung": "backup --alles; echo 'ä b'", "aktualisierung": "upgrade -y", "pruefung": "check", "rueckweg": "restore"}

    def system(self, **mehr):
        return self.ruf("system-speichern", {"system": {"name": "Testserver", "art": "Server", "intervall_tage": 30, **self.PLAN, **mehr}})["id"]

    def lauf(self, nr, befehl="wartung", plan=None, **mehr):
        return self.ruf(befehl, {"system": nr, "bestaetigt": plan or self.PLAN, **mehr})["lauf"]

    def ergebnis(self, lauf):
        r = self.roh("lauf-folgen", {"id": lauf})
        self.assertEqual(r.returncode, 0, r.stdout)
        zeilen = [json.loads(z) for z in r.stdout.splitlines()]
        return zeilen[-1]["fertig"], "".join(z.get("ausgabe", "") for z in zeilen)

    def befehle(self):
        p = self.home / "ssh.log"
        return [z.split("|", 2)[2] for z in p.read_text(encoding="utf-8").splitlines()] if p.exists() else []

    def setze(self, wort, code):
        (self.home / f"ssh-{wort}").write_text(str(code))

    def test_alles_gut(self):
        nr = self.system()
        self.assertEqual(self.ruf("kurz")["wartungen_faellig"], 1)
        e, _ = self.ergebnis(self.lauf(nr))
        self.assertEqual((e["status"], [s["name"] for s in e["schritte"]]), ("ok", ["sicherung", "aktualisierung", "pruefung"]))
        self.assertEqual(self.befehle(), [self.PLAN[x] for x in ("sicherung", "aktualisierung", "pruefung")])
        self.assertTrue(all(z.startswith("kunde1|2|") for z in (self.home / "ssh.log").read_text(encoding="utf-8").splitlines()), "Der Befehl ist genau ein Argument")
        optionen = (self.home / "ssh-optionen").read_text()
        for o in ("BatchMode=yes", "ConnectTimeout=", "StrictHostKeyChecking=yes"):
            self.assertIn(o, optionen)
        self.assertIn("rot äöü", e["ausgabe"])
        self.assertNotIn("\x1b", e["ausgabe"])
        self.assertEqual(self.ruf("kurz")["wartungen_faellig"], 0)
        self.assertEqual(self.ruf("kurz", ORCHARD_HEUTE="2026-07-15")["wartungen_faellig"], 1)
        self.firma()
        b = Path(self.ruf("bericht", {"id": e["id"], "bemerkung": "Alles gut"})["pfad"]).read_text(encoding="utf-8")
        self.assertIn("Alle Schritte waren erfolgreich", b)
        self.assertNotIn("backup", b, "Befehle und Ausgaben gehören nicht in den Bericht")

    def test_sicherung_scheitert(self):
        nr = self.system()
        for code in (1, 255):
            self.setze("backup", code)
            e, _ = self.ergebnis(self.lauf(nr))
            self.assertEqual(e["status"], "sicherung_fehler")
        self.assertEqual(self.befehle(), [self.PLAN["sicherung"]] * 2, "Nach der gescheiterten Sicherung kommt nichts mehr")
        self.assertIn("Update nicht gestartet", self.ruf("kurz")["warnungen"][0])
        self.setze("backup", 0)
        self.assertEqual(self.ergebnis(self.lauf(nr))[0]["status"], "ok")
        self.assertEqual(self.ruf("kurz")["warnungen"], [])

    def test_update_scheitert(self):
        nr = self.system()
        self.setze("upgrade", 1)
        e, _ = self.ergebnis(self.lauf(nr))
        self.assertEqual((e["status"], self.befehle()[-1]), ("update_fehler", "upgrade -y"))
        # Erst klären, sonst würde der kaputte Stand die gute Sicherung ersetzen.
        self.assertIn("nicht geklärt", self.fehler("wartung", {"system": nr, "bestaetigt": self.PLAN})["fehler"])
        self.ruf("lauf-erledigt", {"id": e["id"]})
        self.setze("upgrade", 255)
        self.assertEqual(self.ergebnis(self.lauf(nr))[0]["status"], "unklar")

    def test_pruefung_scheitert_und_rueckweg(self):
        nr = self.system()
        self.setze("check", 1)
        e, _ = self.ergebnis(self.lauf(nr))
        self.assertEqual(e["status"], "pruefung_fehler")
        self.assertNotIn("restore", self.befehle(), "Der Rückweg startet nie von selbst")
        self.fehler("rueckweg", {"system": nr, "bezug": e["id"], "bestaetigt": {}})
        self.setze("restore", 1)
        r, _ = self.ergebnis(self.lauf(nr, "rueckweg", bezug=e["id"]))
        self.assertEqual(r["status"], "rueckweg_fehler")
        self.assertEqual(len(self.ruf("kurz")["warnungen"]), 2)
        self.setze("restore", 0)
        self.setze("check", 0)
        r, _ = self.ergebnis(self.lauf(nr, "rueckweg", bezug=e["id"]))
        self.assertEqual((r["status"], self.ruf("kurz")["warnungen"]), ("ok", []))
        self.assertEqual(self.ruf("kurz")["wartungen_faellig"], 1, "Zurückgerollt ist nicht gewartet")

    def test_ohne_sicherung_kein_update(self):
        for s in ("", "  \n", "# kommt noch", "true"):
            self.assertIn("Ohne Sicherungsbefehl", self.fehler("system-speichern", {"system": {"name": "x", **self.PLAN, "sicherung": s}})["fehler"])
        nr = self.system()
        # Auch wenn die Datenbank von Hand geändert wurde.
        self.sql("UPDATE systeme SET sicherung = '# leer'")
        self.assertIn("Ohne Sicherungsbefehl", self.fehler("wartung", {"system": nr, "bestaetigt": {**self.PLAN, "sicherung": "# leer"}})["fehler"])
        self.assertEqual(self.befehle(), [])

    def test_nur_was_bestaetigt_wurde(self):
        nr = self.system()
        for anders in ({}, {**self.PLAN, "aktualisierung": "etwas anderes"}, {**self.PLAN, "ssh": "kunde2"}):
            self.assertIn("geändert", self.fehler("wartung", {"system": nr, "bestaetigt": anders})["fehler"])
        self.assertEqual(self.befehle(), [])
        for alias in ("-oProxyCommand=x", "a b", "a;b", "$(x)"):
            self.fehler("system-speichern", {"system": {"name": "x", "ssh": alias}})

    def warte_auf(self, wort):
        for _ in range(100):
            if any(b.startswith(wort) for b in self.befehle()):
                return
            time.sleep(0.05)
        self.fail(f"{wort} lief nie an")

    def test_abbruch(self):
        nr = self.system()
        (self.home / "ssh-langsam").write_text("upgrade")
        lauf = self.lauf(nr)
        self.warte_auf("upgrade")
        self.assertIn("läuft schon", self.fehler("wartung", {"system": nr, "bestaetigt": self.PLAN})["fehler"])
        self.fehler("einspielen", {"datei": str(self.db)})
        self.assertEqual(self.ruf("lauf", {"id": lauf})["lauf"]["status"], "laeuft")
        self.ruf("lauf-abbrechen", {"id": lauf})
        e, _ = self.ergebnis(lauf)
        self.assertEqual((e["status"], e["schritt"]), ("unklar", "aktualisierung"))
        self.assertNotIn("check", self.befehle())
        self.assertIn("unklar, bitte prüfen", self.ruf("kurz")["warnungen"][0])

    def test_absturz(self):
        nr = self.system()
        (self.home / "ssh-langsam").write_text("backup")
        lauf = self.lauf(nr)
        self.warte_auf("backup")
        pid = int((self.basis / f"geschaeft/laeufe/system-{nr}.sperre").read_text())
        os.kill(pid, 9)
        for _ in range(60):
            if self.ruf("kurz")["warnungen"]:
                break
            time.sleep(0.05)
        self.assertEqual(self.ruf("lauf", {"id": lauf})["lauf"]["status"], "unklar")
        self.assertNotIn("upgrade -y", self.befehle())

    def test_viel_ausgabe(self):
        nr = self.system()
        (self.home / "ssh-viel").touch()
        e, live = self.ergebnis(self.lauf(nr))
        self.assertEqual(e["status"], "ok")
        self.assertLess(len(e["ausgabe"]), 250_000)
        self.assertIn("ausgelassen", e["ausgabe"])
        self.assertIn("Zeile 39999", e["ausgabe"])

    def test_pruefen_mit_webseite(self):
        class Seite(http.server.BaseHTTPRequestHandler):
            code = 200

            def do_GET(self):
                self.send_response(self.code)
                self.end_headers()

            def log_message(self, *_):
                pass

        with http.server.ThreadingHTTPServer(("127.0.0.1", 0), Seite) as s:
            threading.Thread(target=s.serve_forever, daemon=True).start()
            web = f"http://127.0.0.1:{s.server_port}/"
            nr = self.system(webadresse=web)
            z = self.ruf("system-pruefen", {"id": nr})["zustand"]
            self.assertEqual((z["web"]["ok"], z["ssh"], z["tls"]), (True, {"ok": True, "platte": 93, "laufzeit": 86400, "updates": 4}, None))
            self.assertEqual(self.ruf("kurz")["warnungen"], ["Testserver: Platte zu 93 % voll"])
            Seite.code = 500
            e, _ = self.ergebnis(self.lauf(nr))
            self.assertEqual((e["status"], e["schritte"][-1]["name"]), ("pruefung_fehler", "webseite"))
            s.shutdown()
        (self.home / "ssh-lage").write_text("255")
        z = self.ruf("system-pruefen", {"id": nr})["zustand"]
        self.assertEqual((z["web"]["ok"], z["ssh"]["ok"]), (False, False))
        for url in ("file:///etc/passwd", "ftp://example.com", "https://"):
            self.fehler("system-speichern", {"system": {"name": "x", "webadresse": url}})


class Arbeit(Basis):
    """Mahnungen, Aufgaben je Kunde und Zeiterfassung (Welle 10)."""

    def test_mahnstufen(self):
        self.firma()
        nr, nummer = self.rechnung()
        # Noch nicht fällig: kein Mahnen.
        self.assertIsNone(self.ruf("beleg", {"id": nr})["mahnen"])
        self.fehler("mahnung", {"id": nr})
        env = {"ORCHARD_HEUTE": "2026-07-10"}
        b = self.ruf("beleg", {"id": nr}, **env)
        self.assertEqual((b["beleg"]["zustand"], b["beleg"]["tage_ueber"], b["mahnen"]["stufe"], b["mahnen"]["jetzt"]), ("ueberfaellig", 11, 1, True))
        self.assertEqual(self.ruf("kurz", **env)["mahnbar"], 1)
        self.ruf("zahlung", {"id": nr, "betrag": "100,00", "datum": "01.07.2026"}, **env)
        m = self.ruf("mahnung", {"id": nr, "frist_tage": 7}, **env)
        self.assertEqual((m["stufe"], m["frist"]), (1, "2026-07-17"))
        pdf = json.loads(Path(m["pfad"]).read_text(encoding="utf-8").split("\n", 1)[1])
        self.assertEqual((pdf["titel"], pdf["gesamt"][1], pdf["betreff"]), ("Zahlungserinnerung", "852,00 €", f"zur Rechnung {nummer}"))
        self.assertIn("bis zum 17.07.2026", pdf["einleitung"])
        self.assertEqual(pdf["summe"], [["Rechnungsbetrag", "952,00 €"], ["Bereits bezahlt", "−100,00 €"]])
        # Die Frist läuft noch: die nächste Stufe gibt es erst danach.
        self.assertIn("17.07.2026", self.fehler("mahnung", {"id": nr}, **env)["fehler"])
        self.assertEqual(self.ruf("kurz", **env)["mahnbar"], 0)
        later = {"ORCHARD_HEUTE": "2026-07-20"}
        self.assertEqual(self.ruf("mahnung", {"id": nr}, **later)["stufe"], 2)
        pdf2 = json.loads(Path(self.ruf("mahnung-pdf", {"id": 2})["pfad"]).read_text(encoding="utf-8").split("\n", 1)[1])
        self.assertEqual(pdf2["titel"], "1. Mahnung")
        self.assertIn("Zahlungserinnerung vom 10.07.2026", pdf2["einleitung"])
        self.ruf("mahnung", {"id": nr}, ORCHARD_HEUTE="2026-08-15")
        self.fehler("mahnung", {"id": nr}, ORCHARD_HEUTE="2026-09-30")  # höchstens drei Stufen
        b = self.ruf("beleg", {"id": nr}, ORCHARD_HEUTE="2026-09-30")
        self.assertEqual(([x["stufe"] for x in b["mahnungen"]], b["beleg"]["mahnstufe"], b["mahnen"]), ([1, 2, 3], 3, None))
        # Unveränderlich, wie Belege – und geprüft beim Öffnen.
        with self.assertRaises(sqlite3.IntegrityError):
            self.sql("DELETE FROM mahnungen")
        with self.assertRaises(sqlite3.IntegrityError):
            self.sql("UPDATE mahnungen SET offen_cent = 1")
        self.ruf("mahnung-mail", {"id": 1})
        for _ in range(60):
            if "kunde@example.com" in ((self.home / "mail.log").read_text(encoding="utf-8") if (self.home / "mail.log").exists() else ""):
                break
            time.sleep(0.05)
        mail = (self.home / "mail.log").read_text(encoding="utf-8")
        self.assertIn("[Zahlungserinnerung zur Rechnung RE-2026-001]", mail)
        self.assertIn("[kunde@example.com]", mail)
        p = self.basis / "geschaeft/rechnungen" / f"{nummer}-Mahnung-1.pdf"
        p.chmod(0o600)
        p.write_text("verändert")
        self.fehler("mahnung-pdf", {"id": 1})
        # Bezahlt: kein Mahnen mehr.
        self.ruf("zahlung", {"id": nr, "betrag": "852,00"}, ORCHARD_HEUTE="2026-09-30")
        self.assertIsNone(self.ruf("beleg", {"id": nr}, ORCHARD_HEUTE="2026-09-30")["mahnen"])

    def test_mahnung_ohne_typst_nichts_gespeichert(self):
        self.firma()
        nr, _ = self.rechnung()
        (self.home / "typst-kaputt").write_text("1")
        self.fehler("mahnung", {"id": nr}, ORCHARD_HEUTE="2026-07-10")
        self.assertEqual(self.sql("SELECT COUNT(*) FROM mahnungen"), [(0,)])
        self.assertEqual([p.name for p in (self.basis / "geschaeft/rechnungen").iterdir() if "Mahnung" in p.name], [])

    def test_aufgaben(self):
        k = self.kunde()
        self.fehler("aufgabe-speichern", {"aufgabe": {"text": "  "}})
        self.fehler("aufgabe-speichern", {"aufgabe": {"text": "x", "kunde_id": 99}})
        a = self.ruf("aufgabe-speichern", {"aufgabe": {"text": "Texte für Startseite holen", "kunde_id": k, "faellig": "14.06.2026"}})["id"]
        self.ruf("aufgabe-speichern", {"aufgabe": {"text": "Steuer vorbereiten", "faellig": "30.06.2026"}})
        self.ruf("aufgabe-speichern", {"aufgabe": {"text": "Ohne Datum", "kunde_id": k}})
        alle_ = self.ruf("aufgaben")["aufgaben"]
        self.assertEqual([x["text"] for x in alle_], ["Texte für Startseite holen", "Steuer vorbereiten", "Ohne Datum"])
        self.assertEqual(alle_[0]["kunde"], "Beispiel AG")
        self.assertEqual(len(self.ruf("aufgaben", {"kunde_id": k})["aufgaben"]), 2)
        self.assertEqual(self.ruf("kurz")["aufgaben_faellig"], 1)
        u = self.ruf("ueberblick")
        self.assertEqual(([x["text"] for x in u["aufgaben"]], u["aufgaben_offen"]), (["Texte für Startseite holen"], 3))
        self.ruf("aufgabe-erledigt", {"id": a})
        self.assertEqual(len(self.ruf("aufgaben")["aufgaben"]), 2)
        self.assertEqual(self.ruf("aufgaben", {"erledigte": True})["aufgaben"][-1]["id"], a)
        self.assertEqual(self.ruf("kurz")["aufgaben_faellig"], 0)
        self.assertIn(a, [x["id"] for x in self.ruf("kunde", {"id": k})["aufgaben"]])  # gerade erledigt: noch zu sehen
        self.assertEqual(self.ruf("kunden")["kunden"][0]["aufgaben_offen"], 1)
        self.ruf("aufgabe-erledigt", {"id": a, "erledigt": False})
        self.assertEqual(len(self.ruf("aufgaben")["aufgaben"]), 3)
        self.assertEqual([x["art"] for x in self.ruf("suche", {"text": "startseite"})["treffer"]], ["aufgabe"])
        self.ruf("aufgabe-loeschen", {"id": a})
        self.fehler("aufgabe-loeschen", {"id": a})
        # Der Kunde hat noch Aufgaben: entfernen archiviert ihn nur.
        self.assertTrue(self.ruf("kunde-loeschen", {"id": k})["archiviert"])

    def test_dauer(self):
        self.assertEqual([g.dauer(x) for x in ("1:30", "1,5", "90 min", "45m", "2", "0:05", "1.25")], [90, 90, 90, 45, 120, 5, 75])
        for x in ("", "0", "abc", "1:75", "999:00", "-1"):
            with self.assertRaises(g.Fehler, msg=x):
                g.dauer(x)

    def test_stoppuhr_und_abrechnen(self):
        self.firma()
        k, k2 = self.kunde(), self.kunde(name="Zweite GmbH")
        self.fehler("zeit-stopp")
        self.ruf("zeit-start", {"kunde_id": k, "text": "Entwurf Startseite"}, ORCHARD_JETZT="2026-06-15T09:00:00")
        z = self.ruf("zeiten", ORCHARD_JETZT="2026-06-15T09:40:00")
        self.assertEqual((z["laeuft"]["kunde"], z["laeuft"]["bisher_minuten"], z["zeiten"]), ("Beispiel AG", 40, []))
        self.assertEqual(self.ruf("kurz", ORCHARD_JETZT="2026-06-15T09:40:00")["zeit_laeuft"], {"kunde": "Beispiel AG", "minuten": 40})
        # Neuer Start hält die laufende an: es läuft immer höchstens eine.
        r = self.ruf("zeit-start", {"kunde_id": k2}, ORCHARD_JETZT="2026-06-15T10:00:00")
        self.assertEqual(r["angehalten"], 1)
        self.assertEqual(self.ruf("zeit-stopp", {}, ORCHARD_JETZT="2026-06-15T10:00:20")["minuten"], 1)
        with self.assertRaises(sqlite3.IntegrityError):
            self.sql("INSERT INTO zeiten (kunde_id, beginn, erstellt) VALUES (1, 'a', 'b'), (1, 'c', 'd')")
        self.ruf("zeit-speichern", {"zeit": {"kunde_id": k, "text": "Fotos", "datum": "12.06.2026", "dauer": "1:10"}})
        self.fehler("zeit-speichern", {"zeit": {"kunde_id": k, "dauer": "lange"}})
        z = self.ruf("zeiten", {"kunde_id": k})
        self.assertEqual([(x["text"], x["minuten"]) for x in z["zeiten"]], [("Entwurf Startseite", 60), ("Fotos", 70)])
        self.assertEqual(z["offen"], [{"kunde_id": k, "kunde": "Beispiel AG", "minuten": 130, "anzahl": 2}])
        self.assertEqual(self.ruf("kunde", {"id": k})["zahlen"]["offen_minuten"], 130)
        self.fehler("zeiten-abrechnen", {"kunde_id": k, "stundensatz": "0"})
        self.fehler("zeiten-abrechnen", {"kunde_id": 99, "stundensatz": "80"})
        nr = self.ruf("zeiten-abrechnen", {"kunde_id": k, "stundensatz": "80,00", "takt": 15})["id"]
        b = self.ruf("beleg", {"id": nr})
        # 70 min → 75 min = 1,25 Std.; 60 min bleiben 1 Std.
        self.assertEqual([(p["text"], p["menge"], p["preis"]) for p in b["positionen"]], [("12.06.2026: Fotos", "1,25", "80,00"), ("15.06.2026: Entwurf Startseite", "1", "80,00")])
        self.assertEqual((b["beleg"]["leistung_von"], b["beleg"]["leistung_bis"], b["zeiten"]["n"]), ("2026-06-12", "2026-06-15", 2))
        self.assertEqual(self.ruf("zeiten", {"kunde_id": k})["offen"], [])
        self.fehler("zeiten-abrechnen", {"kunde_id": k, "stundensatz": "80"})
        eine = self.ruf("zeiten", {"kunde_id": k, "abgerechnete": True})["zeiten"][0]
        self.fehler("zeit-loeschen", {"id": eine["id"]})
        self.fehler("zeit-speichern", {"zeit": {"id": eine["id"], "kunde_id": k, "dauer": "2"}})
        # Entwurf gelöscht: die Zeiten sind wieder offen.
        self.ruf("beleg-loeschen", {"id": nr})
        self.assertEqual(self.ruf("zeiten", {"kunde_id": k})["offen"][0]["minuten"], 130)
        nr = self.ruf("zeiten-abrechnen", {"kunde_id": k, "stundensatz": "80"})["id"]
        self.ruf("beleg-ausstellen", {"id": nr})
        self.assertEqual(self.ruf("zeiten", {"kunde_id": k, "abgerechnete": True})["zeiten"][0]["nummer"], "RE-2026-001")
        self.ruf("zeit-loeschen", {"id": self.ruf("zeiten", {"kunde_id": k2})["zeiten"][0]["id"]})

    def test_ueberblick_vorjahr_und_kurz_bleibt(self):
        self.firma()
        k = self.kunde()
        e = self.entwurf(k)
        self.ruf("beleg-ausstellen", {"id": e}, ORCHARD_HEUTE="2025-03-01")
        self.ruf("zahlung", {"id": e, "betrag": "952,00", "datum": "05.03.2025"}, ORCHARD_HEUTE="2025-03-10")
        u = self.ruf("ueberblick")
        self.assertEqual((u["vorjahr"], u["bis_monat"], u["vergleich"]["einnahmen_cent"]), ({"einnahmen_cent": 80000, "gewinn_cent": 80000}, 6, 0))
        self.assertIsNone(self.ruf("ueberblick", {"jahr": 2025})["vorjahr"])
        # Die Felder, die Lagebild und Briefing lesen, bleiben gleich.
        kurz = self.ruf("kurz")
        self.assertLessEqual({"offen_cent", "ueberfaellig", "wartungen_faellig", "warnungen"}, set(kurz))
        kd = self.ruf("kunden")["kunden"][0]
        self.assertEqual((kd["umsatz_jahr_cent"], self.ruf("kunde", {"id": k})["zahlen"]["umsatz_cent"]), (0, 95200))

    def test_alte_datenbank_wird_umgebaut(self):
        self.firma()
        con = sqlite3.connect(self.db)
        con.executescript("DROP TABLE aufgaben; DROP TABLE zeiten; DROP TABLE mahnungen; PRAGMA user_version = 1;")
        con.close()
        self.ruf("aufgabe-speichern", {"aufgabe": {"text": "Nach dem Umbau"}})
        self.assertEqual(self.sql("PRAGMA user_version"), [(2,)])
        self.assertTrue(any(p.name.startswith("vor-umbau-") for p in (self.basis / "geschaeft/sicherungen").iterdir()))


class Regeln(unittest.TestCase):
    def test_oberflaeche(self):
        """Die Oberfläche ruft nur Befehle auf, die es gibt."""
        # Die Dashboard-Dateien rufen orchard-geschaeft-dashboards; die prüft tests/dashboards_test.py.
        qml = [ROOT / "orchard/geschaeft.qml", *(p for p in (ROOT / "orchard/apps/geschaeft").glob("*.qml") if not p.name.startswith("Dashboard"))]
        benutzt = {m for p in qml for m in re.findall(r'(?<!Dashboards\.)(?:tue|hole|befehl)\("([a-z-]+)"', p.read_text(encoding="utf-8"))}
        self.assertTrue(benutzt)
        self.assertEqual(benutzt - set(g.BEFEHLE_CLI), set())


if __name__ == "__main__":
    unittest.main(verbosity=1)
