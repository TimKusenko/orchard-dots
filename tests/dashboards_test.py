#!/usr/bin/env python3
"""Tests für bin/orchard-geschaeft-dashboards. Aufruf über tests/dashboards_test.sh.
Alle Dienste sind ein lokaler Fake-Server auf 127.0.0.1; es geht nichts ins Netz."""

import http.server
import importlib.machinery
import importlib.util
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HELFER = ROOT / "bin/orchard-geschaeft-dashboards"
sys.dont_write_bytecode = True
os.environ["ORCHARD_LANG"] = "de"
_lader = importlib.machinery.SourceFileLoader("dashboards", str(HELFER))
g = importlib.util.module_from_spec(importlib.util.spec_from_loader("dashboards", _lader))
_lader.exec_module(g)

TOKEN = "test-token-123"
GESEHEN = []  # (Pfad, Kopfzeilen) jeder Anfrage

GRAFANA_DB = {"meta": {"url": "/d/abc/server"}, "dashboard": {"title": "Server", "panels": [
    {"type": "stat", "title": "CPU", "targets": [{"refId": "A", "expr": "cpu"}], "datasource": {"uid": "p1"}, "fieldConfig": {"defaults": {"unit": "percent"}}},
    {"type": "row", "title": "Reihe", "panels": [{"type": "stat", "title": "RAM", "targets": [{"refId": "B", "expr": "ram"}], "fieldConfig": {"defaults": {"unit": "bytes"}}}]},
    {"type": "text", "title": "Nur Text"},
    {"type": "stat", "title": "Kaputt", "targets": [{"refId": "C", "expr": "kaputt"}]}]}}


class Fake(http.server.BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def antworte(self, code, o):
        roh = json.dumps(o).encode() if not isinstance(o, bytes) else o
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(roh)))
        self.end_headers()
        self.wfile.write(roh)

    def do_GET(self):
        GESEHEN.append((self.path, dict(self.headers)))
        p = self.path
        auth = self.headers.get("Authorization", "")
        if p.startswith("/grafana/"):
            if auth != "Bearer " + TOKEN:
                return self.antworte(401, {"message": "Unauthorized"})
            if p.startswith("/grafana/api/search"):
                return self.antworte(200, [{"uid": "abc", "title": "Server", "folderTitle": "Allgemein"}, {"uid": "def", "title": "Netz"}])
            if p == "/grafana/api/dashboards/uid/abc":
                return self.antworte(200, GRAFANA_DB)
            if p.startswith("/grafana/api/alertmanager/"):
                return self.antworte(200, [{"labels": {"alertname": "a"}}, {"labels": {"alertname": "b"}}])
        if p == "/kuma/api/status-page/haus":
            return self.antworte(200, {"config": {"title": "Status"}, "publicGroupList": [
                {"name": "Web", "monitorList": [{"id": 1, "name": "Seite"}, {"id": 2, "name": "Shop"}]},
                {"name": "Intern", "monitorList": [{"id": 3, "name": "Datenbank"}]}]})
        if p == "/kuma/api/status-page/heartbeat/haus":
            return self.antworte(200, {"heartbeatList": {"1": [{"status": 0, "ping": 50}, {"status": 1, "ping": 42, "msg": ""}], "2": [{"status": 0, "ping": None, "msg": "Zeitüberschreitung"}], "3": [{"status": 3}]},
                                       "uptimeList": {"1_24": 0.9987, "2_24": 0.5}})
        if p.startswith("/ninja/api/v1/invoices"):
            if self.headers.get("X-API-TOKEN") != TOKEN:
                return self.antworte(403, {"message": "Invalid token"})
            if "client_status=overdue" in p:
                return self.antworte(200, {"data": [{"balance": 100.5}]})
            return self.antworte(200, {"data": [{"balance": 100.5}, {"balance": "49.50"}, {"balance": 0}]})
        if p.startswith("/firefly/api/v1/summary/basic"):
            if auth != "Bearer " + TOKEN:
                return self.antworte(401, {})
            return self.antworte(200, {"balance-in-EUR": {"monetary_value": "1234.56", "currency_symbol": "€"}, "spent-in-EUR": {"monetary_value": -300.25, "currency_symbol": "€"},
                                       "earned-in-EUR": {"monetary_value": 900, "currency_symbol": "€"}})
        if p == "/json/zahlen":
            if self.headers.get("X-Key") != "geheim":
                return self.antworte(401, {})
            return self.antworte(200, {"summe": {"monat": 4200}, "liste": [{"b": 1}, {"b": 2.5}], "namen": ["a", "b", "c"]})
        if p == "/json/offen":
            return self.antworte(200, {"wert": "17,5"})
        if p == "/umleitung":
            self.send_response(302)
            self.send_header("Location", "/json/offen")
            self.end_headers()
            return None
        if p == "/kein-json":
            return self.antworte(200, b"<html>nein</html>")
        return self.antworte(404, {})

    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        daten = json.loads(self.rfile.read(n))
        GESEHEN.append((self.path, dict(self.headers), daten))
        if self.path == "/grafana/api/ds/query" and self.headers.get("Authorization") == "Bearer " + TOKEN:
            q = daten["queries"][0]
            if q.get("expr") == "kaputt":
                return self.antworte(400, {"message": "bad"})
            wert = {"cpu": [12.0, 37.5], "ram": [1e9, None]}[q["expr"]]
            return self.antworte(200, {"results": {q["refId"]: {"frames": [{"data": {"values": [[1, 2], wert]}}]}}})
        return self.antworte(404, {})


class Server:
    def __enter__(self):
        self.s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Fake)
        self.url = f"http://127.0.0.1:{self.s.server_address[1]}"
        threading.Thread(target=self.s.serve_forever, daemon=True).start()
        return self

    def __exit__(self, *_):
        self.s.shutdown()
        self.s.server_close()


class Basis(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)
        self.stubs = self.home / "stubs"
        self.stubs.mkdir()
        self.env = {"HOME": str(self.home), "PATH": f"{self.stubs}:/usr/bin:/bin", "ORCHARD_LANG": "de", "LC_ALL": "C.UTF-8"}
        self.server = Server().__enter__()
        GESEHEN.clear()

    def tearDown(self):
        self.server.__exit__()
        self.tmp.cleanup()

    def ruf(self, befehl, daten=None, ok=True, args=()):
        r = subprocess.run([sys.executable, str(HELFER), befehl, *args], input=json.dumps(daten or {}), capture_output=True, text=True, env=self.env, timeout=60)
        o = json.loads(r.stdout.strip().splitlines()[-1])
        if ok:
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        else:
            self.assertNotEqual(r.returncode, 0, r.stdout)
        return o

    def neu(self, d, schluessel=None):
        e = {"dashboard": d}
        if schluessel is not None:
            e["schluessel"] = schluessel
        return self.ruf("speichern", e)["id"]


class Speichern(Basis):
    def test_schluessel_getrennt_und_0600(self):
        nr = self.neu({"art": "grafana", "name": "Grafana", "adresse": self.server.url + "/grafana/", "uid": "abc"}, TOKEN)
        liste = self.home / ".config/orchard/dashboards.json"
        geheim = self.home / ".config/orchard/dashboards-schluessel.json"
        self.assertNotIn(TOKEN, liste.read_text())
        self.assertEqual(json.loads(geheim.read_text())[nr], TOKEN)
        self.assertEqual(stat.S_IMODE(geheim.stat().st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(liste.stat().st_mode), 0o600)
        o = self.ruf("liste")
        self.assertNotIn(TOKEN, json.dumps(o))
        self.assertTrue(o["dashboards"][0]["hat_schluessel"])
        self.assertEqual(o["dashboards"][0]["adresse"], self.server.url + "/grafana")  # ohne Schrägstrich am Ende

    def test_bearbeiten_behaelt_schluessel(self):
        nr = self.neu({"art": "grafana", "name": "G", "adresse": self.server.url + "/grafana", "uid": "abc"}, TOKEN)
        self.ruf("speichern", {"dashboard": {"id": nr, "art": "grafana", "name": "Neu", "adresse": self.server.url + "/grafana", "uid": "abc"}})
        self.assertEqual(self.ruf("liste")["dashboards"][0]["name"], "Neu")
        self.assertTrue(self.ruf("abfragen", {"id": nr})["ok"])
        self.ruf("speichern", {"dashboard": {"id": nr, "art": "grafana", "name": "Neu", "adresse": self.server.url + "/grafana"}, "schluessel": ""})
        self.assertFalse(self.ruf("liste")["dashboards"][0]["hat_schluessel"])

    def test_falsche_eingaben(self):
        for d in ({"art": "x", "adresse": "https://example.com"}, {"art": "web", "adresse": "ftp://example.com"}, {"art": "web", "adresse": "file:///etc/passwd"},
                  {"art": "uptime", "adresse": "https://example.com", "seite": "../x"}, {"art": "finanz", "adresse": "https://example.com", "quelle": "json", "feld": ""},
                  {"art": "finanz", "adresse": "https://example.com", "quelle": "json", "feld": "a", "kopf": "X: y"}):
            self.assertIn("fehler", self.ruf("speichern", {"dashboard": d}, ok=False), d)
        self.assertIn("fehler", self.ruf("speichern", {"dashboard": {"id": "gibtsnicht", "art": "web", "adresse": "https://example.com"}}, ok=False))
        self.assertIn("fehler", self.ruf("speichern", {"dashboard": {"art": "web", "adresse": "https://example.com"}, "schluessel": "a\nb"}, ok=False))

    def test_web_starter_und_loeschen(self):
        (self.stubs / "chromium").write_text("#!/bin/sh\nprintf '%s\\n' \"$@\" >\"$HOME/browser.log\"\n")
        (self.stubs / "chromium").chmod(0o755)
        nr = self.neu({"art": "web", "name": "Mein Board", "adresse": "https://board.example.com/sicht/eins"})
        desktop = self.home / f".local/share/applications/orchard-dashboard-{nr}.desktop"
        symbol = self.home / f".local/share/icons/hicolor/scalable/apps/orchard-dashboard-{nr}.svg"
        inhalt = desktop.read_text()
        self.assertIn("Name=Mein Board", inhalt)
        self.assertIn(f"Exec=orchard-geschaeft-dashboards oeffnen {nr}", inhalt)
        self.assertIn(f"Icon=orchard-dashboard-{nr}", inhalt)
        self.assertIn("StartupWMClass=chrome-board.example.com__sicht_eins-Default", inhalt)
        self.assertIn(">M</text>", symbol.read_text())
        # Öffnen über die .desktop-Zeile (Argument statt stdin)
        r = subprocess.run([sys.executable, str(HELFER), "oeffnen", nr], capture_output=True, text=True, env=self.env, timeout=30, stdin=subprocess.DEVNULL)
        self.assertEqual(r.returncode, 0, r.stdout)
        for _ in range(50):
            if (self.home / "browser.log").exists():
                break
            threading.Event().wait(0.1)
        log = (self.home / "browser.log").read_text().splitlines()
        self.assertIn("--app=https://board.example.com/sicht/eins", log)
        self.assertIn(f"--user-data-dir={self.home}/.local/share/orchard/dashboards/profil-{nr}", log)
        self.assertTrue((self.home / f".local/share/orchard/dashboards/profil-{nr}").is_dir())
        # Fremde Links werden nicht geöffnet, eigene Unterseiten schon.
        (self.home / "browser.log").unlink()
        self.ruf("oeffnen", {"id": nr, "link": "https://anders.example.com/x"})
        for _ in range(50):
            if (self.home / "browser.log").exists():
                break
            threading.Event().wait(0.1)
        self.assertIn("--app=https://board.example.com/sicht/eins", (self.home / "browser.log").read_text())
        # Aus dem Dock nehmen entfernt den Starter.
        self.ruf("speichern", {"dashboard": {"id": nr, "art": "web", "name": "Mein Board", "adresse": "https://board.example.com/sicht/eins", "dock": False}})
        self.assertFalse(desktop.exists())
        self.assertFalse(symbol.exists())
        self.ruf("loeschen", {"id": nr})
        self.assertEqual(self.ruf("liste")["dashboards"], [])
        self.assertFalse((self.home / f".local/share/orchard/dashboards/profil-{nr}").exists())

    def test_firefox_wenn_kein_chromium(self):
        (self.stubs / "firefox").write_text("#!/bin/sh\nprintf '%s\\n' \"$@\" >\"$HOME/browser.log\"\n")
        (self.stubs / "firefox").chmod(0o755)
        nr = self.neu({"art": "web", "name": "Board", "adresse": "https://board.example.com"})
        self.assertIn(f"StartupWMClass=orchard-dashboard-{nr}", (self.home / f".local/share/applications/orchard-dashboard-{nr}.desktop").read_text())
        self.assertEqual(self.ruf("oeffnen", {"id": nr})["browser"], "firefox")
        for _ in range(50):
            if (self.home / "browser.log").exists():
                break
            threading.Event().wait(0.1)
        log = (self.home / "browser.log").read_text().splitlines()
        self.assertIn("--kiosk", log)
        self.assertIn(f"orchard-dashboard-{nr}", log)

    def test_kein_browser(self):
        nr = self.neu({"art": "web", "name": "Board", "adresse": "https://board.example.com"})
        self.assertIn("Browser", self.ruf("oeffnen", {"id": nr}, ok=False)["fehler"])

    def test_reihenfolge(self):
        a = self.neu({"art": "web", "name": "A", "adresse": "https://a.example.com", "dock": False})
        b = self.neu({"art": "web", "name": "B", "adresse": "https://b.example.com", "dock": False})
        self.ruf("reihenfolge", {"ids": [b, a]})
        self.assertEqual([d["name"] for d in self.ruf("liste")["dashboards"]], ["B", "A"])


class Abfragen(Basis):
    def test_grafana(self):
        nr = self.neu({"art": "grafana", "name": "G", "adresse": self.server.url + "/grafana", "uid": "abc"}, TOKEN)
        o = self.ruf("abfragen", {"id": nr})
        self.assertEqual(o["titel"], "Server")
        self.assertEqual(o["link"], self.server.url + "/grafana/d/abc/server")
        self.assertEqual([(p["titel"], p["wert"], p["einheit"]) for p in o["panels"]], [("CPU", 37.5, "%"), ("RAM", 1e9, "B"), ("Kaputt", None, "")])
        self.assertEqual(o["alarme"], 2)
        # Die Abfrage geht mit Datenquelle des Panels an /api/ds/query.
        post = [x for x in GESEHEN if len(x) == 3]
        self.assertTrue(any(x[2]["queries"][0].get("datasource") == {"uid": "p1"} for x in post))

    def test_grafana_ohne_uid_listet_dashboards(self):
        o = self.ruf("grafana-dashboards", {"dashboard": {"art": "grafana", "adresse": self.server.url + "/grafana"}, "schluessel": TOKEN})
        self.assertEqual([d["uid"] for d in o["dashboards"]], ["abc", "def"])
        self.assertIn("Schlüssel", self.ruf("grafana-dashboards", {"dashboard": {"art": "grafana", "adresse": self.server.url + "/grafana"}, "schluessel": "falsch"}, ok=False)["fehler"])

    def test_uptime(self):
        nr = self.neu({"art": "uptime", "name": "Kuma", "adresse": self.server.url + "/kuma", "seite": "haus"})
        o = self.ruf("abfragen", {"id": nr})
        self.assertEqual([(m["name"], m["zustand"], m["anteil"]) for m in o["monitore"]], [("Seite", "hoch", 99.87), ("Shop", "runter", 50.0), ("Datenbank", "wartung", None)])
        self.assertEqual((o["hoch"], o["runter"]), (1, 1))
        self.assertEqual(o["monitore"][0]["ping"], 42)
        self.assertEqual(o["monitore"][1]["meldung"], "Zeitüberschreitung")

    def test_invoice_ninja(self):
        nr = self.neu({"art": "finanz", "name": "Ninja", "adresse": self.server.url + "/ninja", "quelle": "invoiceninja"}, TOKEN)
        o = self.ruf("abfragen", {"id": nr})
        self.assertEqual((o["wert"], o["einheit"], o["anzahl"]), (150.0, "€", 3))
        self.assertIn("X-Requested-With", GESEHEN[-1][1])
        nr2 = self.neu({"art": "finanz", "name": "Ninja", "adresse": self.server.url + "/ninja", "quelle": "invoiceninja", "kennzahl": "ueberfaellig"}, TOKEN)
        self.assertEqual(self.ruf("abfragen", {"id": nr2})["wert"], 100.5)
        nr3 = self.neu({"art": "finanz", "name": "Ninja", "adresse": self.server.url + "/ninja", "quelle": "invoiceninja"}, "falsch")
        self.assertIn("Zugang abgelehnt", self.ruf("abfragen", {"id": nr3}, ok=False)["fehler"])

    def test_firefly(self):
        for kennzahl, wert in (("kontostand", 1234.56), ("ausgaben", -300.25), ("einnahmen", 900.0)):
            nr = self.neu({"art": "finanz", "adresse": self.server.url + "/firefly", "quelle": "firefly", "kennzahl": kennzahl}, TOKEN)
            o = self.ruf("abfragen", {"id": nr})
            self.assertEqual((o["wert"], o["einheit"]), (wert, "€"), kennzahl)
        nr = self.neu({"art": "finanz", "adresse": self.server.url + "/firefly", "quelle": "firefly", "kennzahl": "vermoegen"}, TOKEN)
        self.assertIn("Kennzahl", self.ruf("abfragen", {"id": nr}, ok=False)["fehler"])

    def test_json_allgemein(self):
        d = {"art": "finanz", "adresse": self.server.url + "/json/zahlen", "quelle": "json", "kopf": "X-Key", "einheit": "€"}
        for feld, wert in (("summe.monat", 4200.0), ("liste[].b", 3.5), ("namen[]", 3.0), ("liste.1.b", 2.5)):
            o = self.ruf("abfragen", {"dashboard": {**d, "feld": feld}, "schluessel": "geheim"})
            self.assertEqual(o["wert"], wert, feld)
        self.assertIn("gibt es in der Antwort nicht", self.ruf("abfragen", {"dashboard": {**d, "feld": "fehlt.da"}, "schluessel": "geheim"}, ok=False)["fehler"])
        self.assertIn("keine Zahl", self.ruf("abfragen", {"dashboard": {**d, "feld": "summe"}, "schluessel": "geheim"}, ok=False)["fehler"])
        self.assertEqual(self.ruf("abfragen", {"dashboard": {**d, "adresse": self.server.url + "/json/offen", "feld": "wert"}})["wert"], 17.5)

    def test_schluessel_nicht_bei_umleitung(self):
        d = {"art": "finanz", "adresse": self.server.url + "/umleitung", "quelle": "json", "feld": "wert"}
        self.assertEqual(self.ruf("abfragen", {"dashboard": d, "schluessel": "geheim"})["wert"], 17.5)
        ziel = [x for x in GESEHEN if x[0] == "/json/offen"][-1]
        self.assertNotIn("Authorization", ziel[1])
        self.assertEqual([x for x in GESEHEN if x[0] == "/umleitung"][-1][1].get("Authorization"), "Bearer geheim")

    def test_fehler_verstaendlich(self):
        d = {"art": "finanz", "quelle": "json", "feld": "a"}
        self.assertIn("kein JSON", self.ruf("abfragen", {"dashboard": {**d, "adresse": self.server.url + "/kein-json"}}, ok=False)["fehler"])
        self.assertIn("404", self.ruf("abfragen", {"dashboard": {**d, "adresse": self.server.url + "/gibtsnicht"}}, ok=False)["fehler"])
        self.assertIn("Keine Verbindung", self.ruf("abfragen", {"dashboard": {**d, "adresse": "http://127.0.0.1:9"}}, ok=False)["fehler"])

    def test_kennzahlen_fuer_ueberblick(self):
        self.neu({"art": "finanz", "name": "Offen", "adresse": self.server.url + "/ninja", "quelle": "invoiceninja"}, TOKEN)
        self.neu({"art": "uptime", "name": "Kuma", "adresse": self.server.url + "/kuma", "seite": "haus"})
        self.neu({"art": "finanz", "name": "Kaputt", "adresse": self.server.url + "/gibtsnicht", "quelle": "json", "feld": "a"})
        self.neu({"art": "finanz", "name": "Versteckt", "adresse": self.server.url + "/json/offen", "quelle": "json", "feld": "wert", "ueberblick": False})
        self.neu({"art": "web", "name": "Web", "adresse": "https://example.com", "dock": False})
        o = self.ruf("kennzahlen")
        namen = {k["name"]: k for k in o["kennzahlen"]}
        self.assertEqual(set(namen), {"Offen", "Kuma", "Kaputt"})
        self.assertEqual(namen["Offen"]["wert"], 150.0)
        self.assertEqual(namen["Kuma"]["runter"], 1)
        self.assertFalse(namen["Kaputt"]["ok"])
        self.assertIn("error", namen["Kaputt"])


class Regeln(unittest.TestCase):
    def test_feldpfad(self):
        o = {"a": [{"b": 1}, {"b": "2,5"}], "c": {"d": [3, 4]}, "e": "x"}
        self.assertEqual(g.feldpfad(o, "a[].b"), 3.5)
        self.assertEqual(g.feldpfad(o, "c.d[]"), 7.0)
        self.assertEqual(g.feldpfad(o, "c.d.-1"), 4.0)
        self.assertEqual(g.feldpfad({"l": []}, "l[]"), 0.0)
        with self.assertRaises(g.Fehler):
            g.feldpfad(o, "e")
        with self.assertRaises(g.Fehler):
            g.feldpfad(o, "x.y")

    def test_fensterklasse(self):
        self.assertEqual(g.fensterklasse({"id": "1", "adresse": "https://h.example.com"}, "chromium"), "chrome-h.example.com__-Default")
        self.assertEqual(g.fensterklasse({"id": "1", "adresse": "https://h.example.com:8443/a/b"}, "brave"), "chrome-h.example.com__a_b-Default")
        self.assertEqual(g.fensterklasse({"id": "7", "adresse": "https://h.example.com"}, "firefox"), "orchard-dashboard-7")

    def test_symbol_ohne_einschleusen(self):
        s = g.symbol_svg({"id": "ab", "name": "<b>"})
        self.assertIn(">B</text>", s)
        self.assertNotIn("<b>", s)

    def test_oberflaeche(self):
        """Die Oberfläche ruft nur Befehle auf, die es gibt."""
        qml = [*(ROOT / "orchard/apps/geschaeft").glob("Dashboard*.qml"), ROOT / "orchard/apps/geschaeft/Ueberblick.qml"]
        benutzt = {m for p in qml for m in re.findall(r'(?:Dashboards\.tue|Dashboards\.befehl)\("([a-z-]+)"', p.read_text(encoding="utf-8"))}
        self.assertGreaterEqual(len(benutzt), 6)
        self.assertEqual(benutzt - set(g.BEFEHLE), set())

    def test_vorgaben_vorhanden(self):
        """Jede Einstellung, die Dashboards und Anmeldung lesen, hat eine Vorgabe in standard.json."""
        vorgaben = json.loads((ROOT / "orchard/standard.json").read_text(encoding="utf-8"))
        dateien = [*(ROOT / "orchard/apps/geschaeft").glob("Dashboard*.qml"), ROOT / "orchard/module/sperre/Sperransicht.qml", ROOT / "orchard/dienste/Login.qml"]
        namen = {m for p in dateien for m in re.findall(r'Einstellungen\.wert\("((?:anmeldung|geschaeft|sperre)\.[A-Za-z]+)"', p.read_text(encoding="utf-8"))}
        self.assertIn("anmeldung.unschaerfe", namen)
        for n in namen:
            gruppe, schluessel = n.split(".")
            self.assertIn(schluessel, vorgaben[gruppe], n)
        self.assertEqual(g.einstellung.__name__, "einstellung")

    def test_keine_schreibenden_anfragen(self):
        # Nur GET – außer der Grafana-Abfrage, die bei Grafana nur liest (/api/ds/query).
        quelle = HELFER.read_text(encoding="utf-8")
        self.assertNotIn("method=", quelle)
        self.assertEqual(quelle.count('{"queries": '), 1)


if __name__ == "__main__":
    gruppe = sys.argv.pop(1) if len(sys.argv) > 1 else None
    if gruppe:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(globals()[gruppe])
        sys.exit(0 if unittest.TextTestRunner(verbosity=1).run(suite).wasSuccessful() else 1)
    unittest.main()
