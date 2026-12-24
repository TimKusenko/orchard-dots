#!/usr/bin/env python3
"""Tests für bin/orchard-musik-netz und den Abgleich „Playlist aus Text" (bin/orchard-musik).
Nie ein echter Dienst: MusicBrainz, Cover Art Archive, Internet Archive und Jamendo sind eine Attrappe auf 127.0.0.1
mit erfundenen Antworten."""
import http.server
import importlib.machinery
import importlib.util
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from urllib.parse import parse_qs, urlsplit

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NETZ = WURZEL + "/bin/orchard-musik-netz"
MBID = "12345678-1234-1234-1234-1234567890ab"
JPEG = b"\xff\xd8\xff\xe0" + b"0" * 200
MP3 = b"ID3" + b"\0" * 2000


def musik_modul():
    lader = importlib.machinery.SourceFileLoader("orchard_musik_test", WURZEL + "/bin/orchard-musik")
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader("orchard_musik_test", lader))
    lader.exec_module(m)
    return m


class Attrappe(http.server.BaseHTTPRequestHandler):
    anfragen = []

    def log_message(self, *a):
        pass

    def antworte(self, daten, art="application/json", code=200):
        if isinstance(daten, (dict, list)):
            daten = json.dumps(daten).encode()
        self.send_response(code)
        self.send_header("Content-Type", art)
        self.send_header("Content-Length", str(len(daten)))
        self.end_headers()
        self.wfile.write(daten)

    def do_GET(self):
        u = urlsplit(self.path)
        q = parse_qs(u.query)
        Attrappe.anfragen.append((time.time(), u.path, self.headers.get("User-Agent")))
        if u.path == "/ws/2/release/":
            self.antworte({"releases": [{"id": MBID, "title": "Stille Wasser", "score": 100, "date": "2001-05-02", "country": "DE", "track-count": 2,
                                         "artist-credit": [{"name": "Mira Sand"}]},
                                        {"id": "kaputt", "title": "Ohne Kennung"}]})
        elif u.path == f"/ws/2/release/{MBID}":
            self.antworte({"title": "Stille Wasser", "date": "2001-05-02", "artist-credit": [{"name": "Mira Sand"}],
                           "media": [{"position": 1, "tracks": [{"position": 1, "title": "Morgenlicht"}, {"position": 2, "title": "Abendrot"}]}]})
        elif u.path == f"/release/{MBID}/front-500":
            self.antworte(JPEG, "image/jpeg")
        elif u.path == "/advancedsearch.php":
            self.antworte({"response": {"docs": [
                {"identifier": "frei-1", "title": "Freies Album", "creator": "Ole Wind", "licenseurl": "https://creativecommons.org/licenses/by/4.0/", "year": "2019"},
                {"identifier": "unfrei", "title": "Alle Rechte", "licenseurl": "https://example.org/eula"},
                {"identifier": "../boese", "title": "Pfad", "licenseurl": "https://creativecommons.org/licenses/by/4.0/"}]}})
        elif u.path == "/metadata/frei-1":
            self.antworte({"metadata": {"title": "Freies Album", "creator": "Ole Wind", "licenseurl": "https://creativecommons.org/licenses/by/4.0/"},
                           "files": [{"name": "02 Zwei.mp3", "title": "Zwei", "track": "2", "size": str(len(MP3)), "length": "1:05"},
                                     {"name": "01 Eins.mp3", "title": "Eins", "track": "1", "size": str(len(MP3))},
                                     {"name": "01 Eins.ogg", "title": "Eins"},
                                     {"name": "01 Eins_sample.mp3"},
                                     {"name": "cover.jpg"},
                                     {"name": "sub/versteckt.mp3"}]})
        elif u.path == "/metadata/unfrei":
            self.antworte({"metadata": {"title": "Alle Rechte", "licenseurl": "https://example.org/eula"}, "files": [{"name": "a.mp3"}]})
        elif u.path.startswith("/download/frei-1/"):
            if "Zwei" in u.path:
                self.antworte(b"<html>kein Ton</html>", "text/html")
            else:
                self.antworte(MP3, "audio/mpeg")
        elif u.path == "/v3.0/tracks/":
            basis = f"http://127.0.0.1:{self.server.server_port}"
            self.antworte({"results": [
                {"id": "77", "name": "Wolke", "artist_name": "Kai Berg", "album_name": "Himmel", "duration": 60,
                 "audiodownload": basis + "/jamendo/77.mp3", "license_ccurl": "https://creativecommons.org/licenses/by-sa/3.0/"},
                {"id": "78", "name": "Gesperrt", "artist_name": "X", "audiodownload": basis + "/jamendo/78.mp3", "license_ccurl": ""},
                {"id": "79", "name": "Unsicher", "artist_name": "X", "audiodownload": "http://example.org/79.mp3",
                 "license_ccurl": "https://creativecommons.org/licenses/by/3.0/"}],
                "client": q.get("client_id", [""])[0]})
        elif u.path.startswith("/jamendo/"):
            self.antworte(MP3, "audio/mpeg")
        else:
            self.antworte({"fehlt": True}, code=404)


class Test(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Attrappe)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.basis = f"http://127.0.0.1:{cls.server.server_port}"

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()

    def setUp(self):
        self.t = tempfile.mkdtemp()
        self.heim = os.path.join(self.t, "heim")
        self.musik = os.path.join(self.heim, "Musik")
        os.makedirs(self.musik)
        os.makedirs(os.path.join(self.heim, ".config", "orchard"))
        with open(os.path.join(self.heim, ".config", "orchard", "einstellungen.json"), "w") as f:
            json.dump({"musik": {"ordner": self.musik}}, f)
        Attrappe.anfragen = []

    def tearDown(self):
        shutil.rmtree(self.t, ignore_errors=True)

    def netz(self, befehl, auftrag, takt="0"):
        umg = dict(os.environ, HOME=self.heim, XDG_CONFIG_HOME="", XDG_DATA_HOME="", XDG_CACHE_HOME="", XDG_RUNTIME_DIR=self.t,
                   ORCHARD_MB_BASIS=self.basis, ORCHARD_CAA_BASIS=self.basis, ORCHARD_IA_BASIS=self.basis, ORCHARD_JAMENDO_BASIS=self.basis,
                   ORCHARD_NETZ_TAKT=takt, PYTHONDONTWRITEBYTECODE="1")
        p = subprocess.run([NETZ, befehl, "-"], input=json.dumps(auftrag), capture_output=True, text=True, env=umg, timeout=60)
        zeilen = [json.loads(z) for z in p.stdout.splitlines() if z.strip()]
        return p.returncode, zeilen

    def fehler(self, zeilen):
        return next((z for z in zeilen if "fehler" in z), None)

    # --- MusicBrainz ---
    def test_suche_mit_user_agent(self):
        rc, z = self.netz("mb-suche", {"album": "Stille Wasser", "kuenstler": "Mira Sand"})
        self.assertEqual(rc, 0)
        self.assertEqual([v["mbid"] for v in z[0]["vorschlaege"]], [MBID])  # die Antwort ohne gültige Kennung fällt weg
        self.assertEqual(Attrappe.anfragen[0][2], "Orchard/1.0")

    def test_ohne_album_kein_netz(self):
        rc, z = self.netz("mb-suche", {"album": " "})
        self.assertEqual(rc, 1)
        self.assertIsNotNone(self.fehler(z))
        self.assertEqual(Attrappe.anfragen, [])

    def test_hoechstens_eine_anfrage_je_sekunde(self):
        self.netz("mb-suche", {"album": "A"}, takt="1.0")
        self.netz("mb-suche", {"album": "B"}, takt="1.0")
        zeiten = [a[0] for a in Attrappe.anfragen]
        self.assertEqual(len(zeiten), 2)
        self.assertGreaterEqual(zeiten[1] - zeiten[0], 0.9)

    def test_nur_https(self):
        umg = dict(os.environ, HOME=self.heim, ORCHARD_MB_BASIS="http://example.org", XDG_RUNTIME_DIR=self.t, PYTHONDONTWRITEBYTECODE="1")
        p = subprocess.run([NETZ, "mb-suche", "-"], input='{"album":"x"}', capture_output=True, text=True, env=umg, timeout=30)
        self.assertEqual(p.returncode, 1)
        self.assertIn("https", p.stdout)

    def mediathek(self):
        daten = os.path.join(self.heim, ".local", "share", "orchard", "musik")
        os.makedirs(daten)
        album = os.path.join(self.musik, "Mira Sand", "Stille")
        os.makedirs(album)
        pfade = []
        for nr in (1, 2):
            p = os.path.join(album, f"0{nr}.mp3")
            subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-f", "lavfi", "-i", "sine=frequency=440:duration=1", "-metadata", f"title=Spur {nr}", p],
                           check=True, timeout=60)
            pfade.append(p)
        with open(os.path.join(album, "cover.png"), "wb") as f:
            f.write(b"\x89PNG alt")
        d = sqlite3.connect(os.path.join(daten, "mediathek.db"))
        d.execute("CREATE TABLE titel(id TEXT, pfad TEXT, nr INT, scheibe INT, titel TEXT, kuenstler TEXT, album TEXT, jahr INT, album_id TEXT, quelle TEXT)")
        for nr, p in enumerate(pfade, 1):
            d.execute("INSERT INTO titel VALUES(?,?,?,?,?,?,?,?,?,?)", (f"t{nr}", p, nr, 1, f"Spur {nr}", "Mira Sand", "Stille", 0, "a1", "lokal"))
        d.execute("INSERT INTO titel VALUES('s1','x',1,1,'Fern','K','Fern',0,'a2','server')")
        d.commit()
        d.close()
        return album, pfade

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "braucht ffmpeg")
    def test_vorschau_und_nachtragen(self):
        album, pfade = self.mediathek()
        rc, z = self.netz("mb-vorschau", {"album_id": "a1", "mbid": MBID})
        self.assertEqual(rc, 0, z)
        v = z[0]["vorschau"]
        self.assertEqual((v["album"]["neu"], v["jahr"]["neu"], [t["neu"] for t in v["titel"]]), ("Stille Wasser", "2001", ["Morgenlicht", "Abendrot"]))
        rc, z = self.netz("nachtragen", {"album_id": "a1", "mbid": MBID, "cover": True})
        self.assertEqual(rc, 0, z)
        self.assertEqual(z[-1]["ergebnis"], {"geschrieben": 2, "fehler": [], "cover": True})
        p = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format_tags=title,album", "-of", "json", pfade[0]], capture_output=True, text=True)
        tags = {k.lower(): v for k, v in json.loads(p.stdout)["format"]["tags"].items()}
        self.assertEqual((tags["title"], tags["album"]), ("Morgenlicht", "Stille Wasser"))
        with open(os.path.join(album, "cover.jpg"), "rb") as f:
            self.assertEqual(f.read(), JPEG)
        self.assertTrue(os.path.exists(os.path.join(album, "cover-alt.png")))  # das alte Cover bleibt erhalten
        self.assertEqual(sorted(n for n in os.listdir(album) if n.startswith(".orchard")), [])

    def test_nur_lokale_alben(self):
        self.mediathek()
        rc, z = self.netz("mb-vorschau", {"album_id": "a2", "mbid": MBID})
        self.assertEqual(rc, 1)
        self.assertIn("diesem Computer", self.fehler(z)["fehler"])

    # --- Internet Archive ---
    def test_ia_nur_frei_lizenziert(self):
        rc, z = self.netz("ia-suche", {"q": "frei"})
        self.assertEqual(rc, 0)
        self.assertEqual([t["kennung"] for t in z[0]["treffer"]], ["frei-1"])
        rc, z = self.netz("ia-dateien", {"kennung": "unfrei"})
        self.assertEqual(rc, 1)
        rc, z = self.netz("ia-dateien", {"kennung": "../boese"})
        self.assertEqual(rc, 1)

    def test_ia_dateien_und_laden(self):
        rc, z = self.netz("ia-dateien", {"kennung": "frei-1"})
        self.assertEqual(rc, 0)
        e = z[0]["eintrag"]
        # mp3 vor ogg, ohne Hörproben, Bilder und Unterordner, nach Titelnummer
        self.assertEqual([f["name"] for f in e["dateien"]], ["01 Eins.mp3", "02 Zwei.mp3"])
        self.assertEqual(e["dateien"][1]["dauer"], 65.0)
        rc, z = self.netz("ia-laden", {"kennung": "frei-1", "dateien": ["01 Eins.mp3"]})
        self.assertEqual(rc, 0, z)
        ordner = os.path.join(self.musik, "Internet Archive", "Freies Album")
        self.assertEqual(sorted(os.listdir(ordner)), ["01 Eins.mp3", "LIZENZ.txt"])
        with open(os.path.join(ordner, "LIZENZ.txt")) as f:
            self.assertIn("creativecommons.org", f.read())
        # Was keine Audiodatei ist, bleibt draußen – ohne Reste.
        rc, z = self.netz("ia-laden", {"kennung": "frei-1", "dateien": ["02 Zwei.mp3"]})
        self.assertEqual(rc, 1)
        self.assertEqual(sorted(os.listdir(ordner)), ["01 Eins.mp3", "LIZENZ.txt"])
        # Schon da: nichts doppelt
        rc, z = self.netz("ia-laden", {"kennung": "frei-1", "dateien": ["01 Eins.mp3"]})
        self.assertEqual(z[-1]["ergebnis"]["neu"], 0)

    # --- Jamendo ---
    def test_jamendo_braucht_kennung(self):
        rc, z = self.netz("jamendo-suche", {"q": "wolke", "kennung": ""})
        self.assertEqual(rc, 1)
        self.assertIn("Client-ID", self.fehler(z)["fehler"])
        self.assertEqual(Attrappe.anfragen, [])

    def test_jamendo_suche_und_laden(self):
        rc, z = self.netz("jamendo-suche", {"q": "wolke", "kennung": "abc123"})
        self.assertEqual(rc, 0)
        self.assertEqual([t["titel"] for t in z[0]["treffer"]], ["Wolke"])  # ohne Lizenz und ohne https fällt weg
        fremd = dict(z[0]["treffer"][0], titel="Fremd", adresse="https://example.org/fremd.mp3")
        ohne = dict(z[0]["treffer"][0], titel="Ohne Lizenz", lizenz="")
        rc, z = self.netz("jamendo-laden", {"kennung": "abc123", "titel": z[0]["treffer"] + [fremd, ohne]})
        self.assertEqual(z[-1]["ergebnis"]["neu"], 1, z)
        ordner = os.path.join(self.musik, "Jamendo", "Kai Berg", "Himmel")
        # Nur von Jamendo (hier: der Attrappe) und nur frei lizenziert; die fremde Adresse wird gar nicht erst gefragt.
        self.assertEqual(sorted(os.listdir(ordner)), ["LIZENZ.txt", "Wolke.mp3"])
        self.assertFalse(any("fremd" in a[1] for a in Attrappe.anfragen))


class Abgleich(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.m = musik_modul()
        cls.titel = [{"id": "1", "titel": "Morgenlicht", "kuenstler": "Mira Sand"},
                     {"id": "2", "titel": "Abendrot", "kuenstler": "Kai Berg"},
                     {"id": "3", "titel": "Abendrot", "kuenstler": "Ole Wind"},
                     {"id": "4", "titel": "Über den Wolken (Live)", "kuenstler": "Ole Wind"}]

    def test_kuenstler_titel_und_umgekehrt(self):
        g, f = self.m.abgleichen(["Kai Berg – Abendrot", "Abendrot - Ole Wind"], self.titel)
        self.assertEqual([i for _, i in g], ["2", "3"])
        self.assertEqual(f, [])

    def test_nur_titel_unscharf_und_nummern(self):
        g, f = self.m.abgleichen(["1. morgenlicht", "/home/x/Musik/04 - Ueber den Wolken.mp3", "# Kommentar", "", "Gibt es nicht – Niemand"], self.titel)
        self.assertEqual([i for _, i in g], ["1", "4"])
        self.assertEqual(f, ["Gibt es nicht – Niemand"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
