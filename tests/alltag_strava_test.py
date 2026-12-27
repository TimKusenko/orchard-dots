"""Prüft die Strava-Anbindung von bin/orchard-alltag gegen eine Attrappe auf 127.0.0.1 (kein echtes Netz).
Der „Browser“ ist ein Skript, das die Freigabe abnickt; orchard-geheim ist eine Attrappe, die in Dateien ablegt."""
import base64
import hashlib
import http.server
import json
import os
import shutil
import socket
import subprocess
import tempfile
import threading
import time
import unittest
import urllib.parse

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-alltag")
CID = "12345"
SECRET = "0123456789abcdef0123456789abcdef01234567"

GEHEIM = r'''#!/bin/sh
d="$HOME/geheim"; mkdir -p "$d"; echo "$@" >>"$d/argv"
case "$1" in
  setze) cat >"$d/$2" ;;
  lies) [ -f "$d/$2" ] && cat "$d/$2" ;;
  da) [ -f "$d/$2" ] ;;
  loesche) rm -f "$d/$2" ;;
esac
'''
# Der „Browser“: fragt bei der Attrappe nach (Nutzer stimmt zu oder lehnt ab) und ruft dann die Rücksprung-Adresse auf.
BROWSER = r'''#!/usr/bin/env python3
import json, os, sys, urllib.parse, urllib.request
u = sys.argv[1]
q = dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(u).query))
with open(os.path.join(os.environ["HOME"], "browser.log"), "a") as f:
    f.write(u + "\n")
o = json.loads(urllib.request.urlopen(os.environ["ORCHARD_STRAVA_KONTO"] + "/oauth/authorize?" + urllib.parse.urlencode(q)).read())
antwort = {"state": q["state"]}
antwort.update(o)
urllib.request.urlopen(q["redirect_uri"] + "?" + urllib.parse.urlencode(antwort)).read()
'''


class Attrappe(http.server.BaseHTTPRequestHandler):
    zustand = {}

    def log_message(self, *_):
        pass

    def antwort(self, status, o):
        roh = json.dumps(o).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(roh)))
        self.end_headers()
        self.wfile.write(roh)

    def do_GET(self):
        z = self.zustand
        u = urllib.parse.urlsplit(self.path)
        q = dict(urllib.parse.parse_qsl(u.query))
        z.setdefault("anfragen", []).append(("GET", u.path, q, self.headers.get("Authorization", "")))
        if u.path == "/oauth/authorize":
            if z.get("ablehnen"):
                return self.antwort(200, {"error": "access_denied"})
            assert q["client_id"] == CID and q["code_challenge_method"] == "S256" and "activity:read_all" in q["scope"]
            z["challenge"] = q["code_challenge"]
            return self.antwort(200, {"code": "code-1", "scope": "read,activity:read_all"})
        if u.path == "/api/v3/athlete/activities":
            if self.headers.get("Authorization") != "Bearer " + z.get("access", "-"):
                return self.antwort(401, {"message": "Authorization Error"})
            if z.get("grenze"):
                return self.antwort(429, {"message": "Rate Limit Exceeded"})
            seite = int(q.get("page", 1))
            alle = [a for a in z.get("aktivitaeten", []) if a["_t"] > int(q.get("after", 0))]
            n = int(q.get("per_page", 30))
            teil = alle[(seite - 1) * n:seite * n]
            return self.antwort(200, [{k: v for k, v in a.items() if k != "_t"} for a in teil])
        self.antwort(404, {})

    def do_POST(self):
        z = self.zustand
        f = dict(urllib.parse.parse_qsl(self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()))
        z.setdefault("anfragen", []).append(("POST", self.path, f, ""))
        if self.path == "/oauth/token":
            if f.get("client_id") != CID or f.get("client_secret") != SECRET:
                return self.antwort(401, {"message": "Bad Request", "errors": [{"field": "client_secret"}]})
            if f["grant_type"] == "authorization_code":
                pruef = base64.urlsafe_b64encode(hashlib.sha256(f["code_verifier"].encode()).digest()).rstrip(b"=").decode()
                if f.get("code") != "code-1" or pruef != z.get("challenge"):
                    return self.antwort(400, {"message": "Bad Request"})
                z["access"], z["refresh"] = "zugang-1", "erneuern-1"
                return self.antwort(200, {"token_type": "Bearer", "access_token": "zugang-1", "refresh_token": "erneuern-1",
                                          "expires_at": int(time.time()) + z.get("dauer", 21600), "athlete": {"firstname": "Test", "lastname": "Mensch"}})
            if f["grant_type"] == "refresh_token":
                if f.get("refresh_token") != z.get("refresh"):
                    return self.antwort(400, {"message": "Bad Request"})
                n = int(z["refresh"].split("-")[1]) + 1
                z["access"], z["refresh"] = f"zugang-{n}", f"erneuern-{n}"
                return self.antwort(200, {"access_token": z["access"], "refresh_token": z["refresh"], "expires_at": int(time.time()) + 21600})
        if self.path == "/oauth/deauthorize":
            z["zurueck"] = f.get("access_token")
            return self.antwort(200, {"access_token": f.get("access_token")})
        self.antwort(404, {})


def freier_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class Strava(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="alltag-strava-")
        self.heim = os.path.join(self.tmp, "heim")
        os.makedirs(self.heim + "/bin")
        for name, text in (("orchard-geheim", GEHEIM), ("xdg-open", BROWSER)):
            with open(os.path.join(self.heim, "bin", name), "w") as f:
                f.write(text)
            os.chmod(os.path.join(self.heim, "bin", name), 0o755)
        Attrappe.zustand = {"aktivitaeten": [
            {"_t": 1772470800, "id": 111, "name": "Morgenlauf", "sport_type": "Run", "type": "Run", "start_date": "2026-03-02T17:00:00Z",
             "distance": 10000.0, "moving_time": 3000, "elapsed_time": 3100, "total_elevation_gain": 85.0, "average_heartrate": 151.2},
            {"_t": 1772557200, "id": 222, "name": "Pendeln", "sport_type": "Ride", "start_date": "2026-03-03T17:00:00Z",
             "distance": 15000.0, "moving_time": 2700, "kilojoules": 420.0}]}
        self.srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Attrappe)
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()
        basis = f"http://127.0.0.1:{self.srv.server_address[1]}"
        self.env = dict(os.environ, HOME=self.heim, XDG_DATA_HOME=self.heim + "/.local/share", XDG_CONFIG_HOME=self.heim + "/.config",
                        ORCHARD_LANG="de", TZ="Europe/Berlin", ORCHARD_STRAVA_KONTO=basis, ORCHARD_STRAVA_API=basis + "/api/v3",
                        ORCHARD_GEHEIM=self.heim + "/bin/orchard-geheim", PATH=self.heim + "/bin:" + os.environ.get("PATH", "/usr/bin:/bin"))

    def tearDown(self):
        self.srv.shutdown()
        self.srv.server_close()
        shutil.rmtree(self.tmp, ignore_errors=True)

    def ruf(self, befehl, auftrag=None):
        p = subprocess.run([HELFER, befehl, "-"], input=json.dumps(auftrag or {}), capture_output=True, text=True, env=self.env, timeout=60)
        zeilen = [json.loads(z) for z in p.stdout.splitlines() if z.strip()]
        self.assertTrue(zeilen, p.stderr)
        return zeilen[-1]

    def geheim(self, name):
        p = os.path.join(self.heim, "geheim", name)
        if not os.path.exists(p):
            return None
        with open(p) as f:
            return json.load(f)

    def verbinde(self):
        return self.ruf("strava_verbinde", {"clientId": CID, "clientSecret": SECRET, "port": freier_port(), "frist": 20})

    def test_verbinden_abgleichen_trennen(self):
        self.assertEqual(self.ruf("strava_status")["verbunden"], False)
        e = self.verbinde()
        self.assertTrue(e.get("ok"), e)
        self.assertEqual(e["athlet"], "Test M.")
        with open(os.path.join(self.heim, "browser.log")) as f:
            adresse = f.read()
        self.assertIn("code_challenge=", adresse)
        self.assertIn("redirect_uri=http%3A%2F%2F127.0.0.1%3A", adresse)
        self.assertNotIn(SECRET, adresse)
        self.assertEqual(self.geheim("alltag-strava-app"), {"client": CID, "secret": SECRET})
        self.assertEqual(self.geheim("alltag-strava")["refresh"], "erneuern-1")
        st = self.ruf("strava_status")
        self.assertEqual((st["verbunden"], st["clientId"], st["athlet"]), (True, CID, "Test M."))
        self.assertNotIn("secret", json.dumps(st).lower().replace("clientid", ""))
        e = self.ruf("strava_abgleich")
        self.assertEqual((e.get("ok"), e.get("neu"), e.get("anzahl")), (True, 2, 2), e)
        tr = {t["titel"]: t for t in self.ruf("trainings")["trainings"]}
        self.assertEqual((tr["Morgenlauf"]["art"], tr["Morgenlauf"]["distanz"], tr["Morgenlauf"]["dauer"], tr["Morgenlauf"]["puls"], tr["Morgenlauf"]["hoehe"]),
                         ("laufen", 10000, 3000, 151, 85))
        self.assertEqual(tr["Morgenlauf"]["beginn"], "2026-03-02T18:00:00+01:00")
        self.assertEqual((tr["Pendeln"]["art"], tr["Pendeln"]["energie"]), ("rad", 420))
        # Zweiter Abgleich holt ab dem neuesten Training (mit einem Tag Überlappung), nichts doppelt
        self.ruf("strava_abgleich")
        holen = [a for a in Attrappe.zustand["anfragen"] if a[1] == "/api/v3/athlete/activities"]
        self.assertEqual(holen[0][2]["after"], "0")
        self.assertEqual(holen[-1][2]["after"], str(1772557200 - 86400))
        self.assertEqual(len(self.ruf("trainings")["trainings"]), 2)
        # Fällig erst nach 6 Stunden
        self.assertTrue(self.ruf("strava_abgleich", {"wennFaellig": True}).get("uebersprungen"))
        # Kein Geheimnis als Argument, keins in eigenen Dateien
        with open(os.path.join(self.heim, "geheim", "argv")) as f:
            self.assertNotIn(SECRET, f.read())
        for wurzel, _o, dateien in os.walk(os.path.join(self.heim, ".local/share/orchard")):
            for n in dateien:
                with open(os.path.join(wurzel, n), "rb") as f:
                    roh = f.read()
                self.assertNotIn(SECRET.encode(), roh, n)
                self.assertNotIn(b"erneuern-", roh, n)
        e = self.ruf("strava_trenne")
        self.assertTrue(e.get("zurueckgezogen"), e)
        self.assertEqual(Attrappe.zustand["zurueck"], "zugang-1")
        self.assertIsNone(self.geheim("alltag-strava"))
        self.assertIsNotNone(self.geheim("alltag-strava-app"))  # App bleibt für ein neues Verbinden
        self.assertEqual(len(self.ruf("trainings")["trainings"]), 2)  # Trainings bleiben, bis man sie löscht
        self.ruf("strava_trenne", {"app": True})
        self.assertIsNone(self.geheim("alltag-strava-app"))

    def test_abgelaufener_zugang_wird_erneuert_und_getauscht(self):
        Attrappe.zustand["dauer"] = -10
        self.assertTrue(self.verbinde().get("ok"))
        self.assertTrue(self.ruf("strava_abgleich").get("ok"))
        self.assertEqual(self.geheim("alltag-strava")["refresh"], "erneuern-2")  # immer den neuesten Erneuerungs-Token
        self.assertEqual(self.geheim("alltag-strava")["access"], "zugang-2")

    def test_abgelehnt_und_falsche_eingaben(self):
        Attrappe.zustand["ablehnen"] = True
        e = self.verbinde()
        self.assertIn("abgelehnt", e.get("fehler", ""))
        self.assertIsNone(self.geheim("alltag-strava-app"))
        e = self.ruf("strava_verbinde", {"clientId": "abc", "clientSecret": SECRET})
        self.assertEqual(e.get("art"), "eingabe")
        e = self.ruf("strava_verbinde", {"clientId": CID, "clientSecret": "kurz"})
        self.assertEqual(e.get("art"), "eingabe")
        self.assertEqual(self.ruf("strava_abgleich").get("art"), "anmeldung")

    def test_grenze_und_zurueckgezogen(self):
        self.assertTrue(self.verbinde().get("ok"))
        Attrappe.zustand["grenze"] = True
        self.assertEqual(self.ruf("strava_abgleich").get("art"), "grenze")
        Attrappe.zustand["grenze"] = False
        # Freigabe auf strava.com zurückgezogen: Erneuern scheitert → Zugang weg, klare Meldung
        Attrappe.zustand["refresh"] = "ungültig"
        tok = self.geheim("alltag-strava")
        tok["bis"] = 0
        with open(os.path.join(self.heim, "geheim", "alltag-strava"), "w") as f:
            json.dump(tok, f)
        e = self.ruf("strava_abgleich")
        self.assertEqual(e.get("art"), "anmeldung", e)
        self.assertIsNone(self.geheim("alltag-strava"))


if __name__ == "__main__":
    unittest.main()
