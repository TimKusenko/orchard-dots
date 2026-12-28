#!/usr/bin/env python3
"""Tests für bin/orchard-spotify und die Spotify-Anbindung in bin/orchard-musik.
Nie das echte Spotify: Konto-Server und Web API sind eine Attrappe auf 127.0.0.1 mit erfundenen Antworten,
spotifyd ist ein kleines Skript, Tokens sind erfunden. Mit --server <port> läuft nur die Attrappe (Bilder in der VM)."""
import asyncio
import base64
import hashlib
import http.server
import importlib.machinery
import importlib.util
import json
import os
import shutil
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import urllib.request
from urllib.parse import parse_qs, urlencode, urlsplit

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLIENT = "0123456789abcdef0123456789abcdef"
GERAET_NAME = "Orchard"
BILD_BASIS = ""  # --server: Cover vom eigenen Rechner statt i.scdn.co


def bild(n):
    if BILD_BASIS:
        return [{"url": f"{BILD_BASIS}{n}.png", "width": 300, "height": 300}]
    return [{"url": f"https://i.scdn.co/image/ab67{n}640", "width": 640, "height": 640},
            {"url": f"https://i.scdn.co/image/ab67{n}300", "width": 300, "height": 300}]


def png(name, g=96):
    """Kleiner Farbverlauf als PNG (für Bilder in der VM)."""
    import struct
    import zlib
    h = int(hashlib.sha1(name.encode()).hexdigest()[:6], 16)
    a, b = ((h >> 16) & 255, (h >> 8) & 255, h & 255), ((h * 7 >> 16) & 255, 60, 140)
    zeilen = b"".join(b"\0" + bytes(int(a[c] + (b[c] - a[c]) * (x + y) / (2 * g)) for x in range(g) for c in range(3)) for y in range(g))

    def stueck(art, d):
        return struct.pack(">I", len(d)) + art + d + struct.pack(">I", zlib.crc32(art + d) & 0xffffffff)
    return b"\x89PNG\r\n\x1a\n" + stueck(b"IHDR", struct.pack(">IIBBBBB", g, g, 8, 2, 0, 0, 0)) + stueck(b"IDAT", zlib.compress(zeilen)) + stueck(b"IEND", b"")


def lied(i, name, kuenstler="Mira Sand", kid="mira1", album="Stille Wasser", aid="alb1"):
    return {"type": "track", "id": i, "name": name, "duration_ms": 201000, "track_number": 1, "disc_number": 1, "explicit": False,
            "artists": [{"id": kid, "name": kuenstler}], "album": {"id": aid, "name": album, "release_date": "2021-05-02", "images": bild(aid)}}


class Attrappe(http.server.BaseHTTPRequestHandler):
    """Konto-Server (/authorize, /api/token) und Web API (/v1/…)."""
    aufrufe = []
    herausforderung = {}
    tokens = {}
    erneuert = 0
    takt = 0  # so viele Antworten 429
    abgelaufen = 0  # so viele Antworten 401
    spielt = {"an": False, "titel": None, "geraet": ""}
    flagge = ""
    # In der Bibliothek gespeichert (Herz an); PUT/DELETE /me/library ändern das.
    GEMERKT = frozenset({"spotify:track:trk1", "spotify:track:trk2", "spotify:album:alb1"})
    gemerkt = set(GEMERKT)
    merkliste_kaputt = False
    pause_kaputt = False  # Spotify hängt: Pause antwortet mit 502
    spielen_haengt = 0.0  # Sekunden, die „Abspielen“ auf eine Antwort warten lässt
    spielen_tut_nichts = False  # … und danach spielt trotzdem nichts

    def log_message(self, *a):
        pass

    def antworte(self, o, code=200, kopf=None):
        daten = b"" if o is None else json.dumps(o).encode()
        self.send_response(code)
        for k, v in (kopf or {}).items():
            self.send_header(k, v)
        if daten:
            self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(daten)))
        self.end_headers()
        self.wfile.write(daten)

    def koerper(self):
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n).decode() if n else ""

    def do_GET(self):
        self.fertig("GET")

    def do_PUT(self):
        self.fertig("PUT")

    def do_POST(self):
        self.fertig("POST")

    def do_DELETE(self):
        self.fertig("DELETE")

    def fertig(self, m):
        u = urlsplit(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        k = self.koerper()
        Attrappe.aufrufe.append((m, u.path, q, k, self.headers.get("Authorization", "")))
        if u.path.startswith("/img/"):
            daten = png(u.path)
            self.send_response(200)
            self.send_header("Content-Type", "image/png")
            self.send_header("Content-Length", str(len(daten)))
            self.end_headers()
            self.wfile.write(daten)
            return
        if u.path == "/authorize":
            Attrappe.herausforderung[q["state"]] = q["code_challenge"]
            ziel = q["redirect_uri"] + "?" + urlencode({"code": "kode-" + q["state"], "state": q["state"]})
            self.send_response(302)
            self.send_header("Location", ziel)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        if u.path == "/api/token":
            f = {a: b[0] for a, b in parse_qs(k).items()}
            if f.get("client_id") != CLIENT:
                return self.antworte({"error": "invalid_client"}, 400)
            if f.get("grant_type") == "authorization_code":
                zustand = f["code"][5:]
                soll = Attrappe.herausforderung.get(zustand)
                ist = base64.urlsafe_b64encode(hashlib.sha256(f["code_verifier"].encode()).digest()).rstrip(b"=").decode()
                if soll != ist:
                    return self.antworte({"error": "invalid_grant", "error_description": "code_verifier"}, 400)
                Attrappe.tokens = {"access": "zugang-1", "refresh": "erneuern-1"}
                return self.antworte({"access_token": "zugang-1", "refresh_token": "erneuern-1", "expires_in": 3600, "token_type": "Bearer"})
            if f.get("grant_type") == "refresh_token":
                if f.get("refresh_token") != Attrappe.tokens.get("refresh"):
                    return self.antworte({"error": "invalid_grant"}, 400)
                Attrappe.erneuert += 1
                n = Attrappe.erneuert + 1
                Attrappe.tokens = {"access": f"zugang-{n}", "refresh": f"erneuern-{n}"}
                return self.antworte({"access_token": f"zugang-{n}", "refresh_token": f"erneuern-{n}", "expires_in": 3600})
            return self.antworte({"error": "unsupported_grant_type"}, 400)
        if not u.path.startswith("/v1/"):
            return self.antworte(None, 404)
        if self.headers.get("Authorization") != "Bearer " + Attrappe.tokens.get("access", "-"):
            return self.antworte({"error": {"status": 401, "message": "The access token expired"}}, 401)
        if Attrappe.abgelaufen:
            Attrappe.abgelaufen -= 1
            return self.antworte({"error": {"status": 401, "message": "The access token expired"}}, 401)
        if Attrappe.takt:
            Attrappe.takt -= 1
            return self.antworte({"error": {"status": 429, "message": "API rate limit exceeded"}}, 429, {"Retry-After": "7"})
        p = u.path[3:]
        if p == "/me":
            return self.antworte({"id": "probe", "display_name": "Probe Nutzer", "product": "premium", "images": []})
        if p == "/search":
            if int(q.get("limit", 20)) > 10:
                return self.antworte({"error": {"status": 400, "message": "Invalid limit"}}, 400)
            if q.get("q", "").startswith("artist:"):
                return self.antworte({"tracks": {"items": [lied("trk1", "Morgenlicht"), lied("trk9", "Fremd", "Jemand", "xx9")]}})
            antwort = {"tracks": {"items": [lied("trk1", "Morgenlicht"), lied("trk2", "Abendrot"), {"type": "track", "id": "../böse"}]},
                       "albums": {"items": [{"id": "alb1", "name": "Stille Wasser", "album_type": "album", "release_date": "2021",
                                             "total_tracks": 2, "artists": [{"id": "mira1", "name": "Mira Sand"}], "images": bild("alb1")}]},
                       "artists": {"items": [{"id": "mira1", "name": "Mira Sand", "images": bild("mira1")}]},
                       "playlists": {"items": [None, {"id": "pl1", "name": "Für unterwegs", "owner": {"display_name": "Probe"},
                                                      "images": bild("pl1"), "items": {"total": 3}}]}}
            if q.get("best_match") == "true":
                antwort["best_match"] = {"items": [{"type": "artist", "id": "mira1", "name": "Mira Sand", "images": bild("mira1")}]}
            return self.antworte(antwort)
        if p == "/albums/alb1":
            return self.antworte({"id": "alb1", "name": "Stille Wasser", "album_type": "album", "release_date": "2021-05-02", "label": "Sandlabel",
                                  "total_tracks": 2, "artists": [{"id": "mira1", "name": "Mira Sand"}], "images": bild("alb1"),
                                  "tracks": {"items": [{"type": "track", "id": "trk1", "name": "Morgenlicht", "duration_ms": 200000, "track_number": 1,
                                                        "artists": [{"id": "mira1", "name": "Mira Sand"}]},
                                                       {"type": "track", "id": "trk2", "name": "Abendrot", "duration_ms": 100000, "track_number": 2,
                                                        "artists": [{"id": "mira1", "name": "Mira Sand"}]}], "next": None}})
        if p == "/artists/mira1":
            return self.antworte({"id": "mira1", "name": "Mira Sand", "images": bild("mira1"), "followers": {"total": 1234}})
        if p == "/artists/mira1/albums":
            return self.antworte({"items": [{"id": "alb1", "name": "Stille Wasser", "album_type": "album", "artists": [{"id": "mira1", "name": "Mira Sand"}]},
                                            {"id": "sng1", "name": "Einzeln", "album_type": "single", "artists": [{"id": "mira1", "name": "Mira Sand"}]}]})
        if p == "/playlists/pl1":
            return self.antworte({"id": "pl1", "name": "Für unterwegs", "owner": {"display_name": "Probe"}, "images": bild("pl1"), "items": {"total": 60}})
        if p == "/playlists/pl1/items":
            von = int(q.get("offset", 0))
            alle = [{"item": lied(f"pt{i}", f"Lied {i}")} for i in range(60)]
            return self.antworte({"items": alle[von:von + 50], "next": "weiter" if von + 50 < 60 else None, "total": 60})
        if p == "/me/playlists":
            namen = ["Für unterwegs", "Sonntagmorgen", "Laufen", "Konzentration", "Neu entdeckt", "Sommerabend"]
            return self.antworte({"items": [{"id": f"pl{i + 1}", "name": n, "owner": {"display_name": "Probe"}, "images": bild(f"pl{i + 1}"),
                                             "items": {"total": 20 + i}} for i, n in enumerate(namen)], "next": None, "total": len(namen)})
        if p == "/me/albums":
            namen = [("Stille Wasser", "Mira Sand"), ("Nordlicht", "Ole Brand"), ("Glasstadt", "Tessa Vogt"), ("Kreise", "Juna Pohl"), ("Echo", "Ben Falk")]
            return self.antworte({"items": [{"album": {"id": f"alb{i + 1}", "name": n, "album_type": "album", "release_date": "2020", "images": bild(f"alb{i + 1}"),
                                                       "artists": [{"id": f"k{i}", "name": k}]}} for i, (n, k) in enumerate(namen)], "next": None, "total": 5})
        if p == "/me/player/recently-played":
            return self.antworte({"items": [{"track": lied("trk1", "Morgenlicht")}, {"track": lied("trk3", "Weite", "Ole Brand", "k1", "Nordlicht", "alb2")}]})
        if p == "/me/tracks":
            lieder = [lied("trk1", "Morgenlicht"), lied("trk2", "Abendrot"), lied("trk3", "Weite", "Ole Brand", "k1", "Nordlicht", "alb2"),
                      lied("trk4", "Spiegel", "Tessa Vogt", "k2", "Glasstadt", "alb3")]
            return self.antworte({"items": [{"track": t} for t in lieder], "next": None, "total": len(lieder)})
        if p == "/me/library" and m in ("PUT", "DELETE"):
            for u in q.get("uris", "").split(","):
                (Attrappe.gemerkt.add if m == "PUT" else Attrappe.gemerkt.discard)(u)
            return self.antworte(None, 200)
        if p == "/me/library/contains":
            uris = q.get("uris", "").split(",")
            if Attrappe.merkliste_kaputt:
                return self.antworte({"error": {"status": 500, "message": "Server error"}}, 500)
            if len(uris) > 40:
                return self.antworte({"error": {"status": 400, "message": "Too many ids"}}, 400)
            return self.antworte([u in Attrappe.gemerkt for u in uris])
        if p == "/me/player/devices":
            g = [{"id": "handy1", "name": "Telefon", "type": "Smartphone", "is_active": False, "volume_percent": 50}]
            if Attrappe.flagge and os.path.exists(Attrappe.flagge):
                g.append({"id": "orch1", "name": GERAET_NAME, "type": "Computer", "is_active": Attrappe.spielt["geraet"] == "orch1", "volume_percent": 80})
            return self.antworte({"devices": g})
        if p == "/me/player/play" and m == "PUT":
            if q.get("device_id") == "orch1" and not os.path.exists(Attrappe.flagge):
                return self.antworte({"error": {"status": 404, "message": "Device not found", "reason": "NO_ACTIVE_DEVICE"}}, 404)
            o = json.loads(k) if k else {}
            uris = o.get("uris") or []
            pos = (o.get("offset") or {}).get("position", 0)
            if o.get("context_uri", "").startswith("spotify:album:alb1"):
                uris, pos = ["spotify:track:trk1"], 0
            if not Attrappe.spielen_tut_nichts:
                if uris:
                    tid = uris[pos].split(":")[-1]
                    Attrappe.spielt["titel"] = lied(tid, "Morgenlicht" if tid == "trk1" else "Abendrot")
                Attrappe.spielt["an"] = True
                Attrappe.spielt["geraet"] = q.get("device_id") or Attrappe.spielt["geraet"]
            if Attrappe.spielen_haengt:
                time.sleep(Attrappe.spielen_haengt)
            return self.antworte(None, 204)
        if p == "/me/player/pause":
            if Attrappe.pause_kaputt:
                return self.antworte({"error": {"status": 502, "message": "Bad gateway"}}, 502)
            Attrappe.spielt["an"] = False
            return self.antworte(None, 204)
        if p in ("/me/player/next", "/me/player/previous", "/me/player/seek", "/me/player/volume", "/me/player/shuffle", "/me/player/repeat",
                 "/me/player/queue") and m in ("POST", "PUT"):
            if p == "/me/player/next":
                Attrappe.spielt["titel"] = lied("trk2", "Abendrot")
            return self.antworte(None, 204)
        if p == "/me/player" and m == "PUT":
            Attrappe.spielt["geraet"] = json.loads(k)["device_ids"][0]
            return self.antworte(None, 204)
        if p == "/me/player" and m == "GET":
            if not Attrappe.spielt["titel"]:
                return self.antworte(None, 204)
            g = Attrappe.spielt["geraet"]
            return self.antworte({"is_playing": Attrappe.spielt["an"], "progress_ms": 12000, "shuffle_state": False, "repeat_state": "off",
                                  "item": Attrappe.spielt["titel"], "device": {"id": g, "name": GERAET_NAME if g == "orch1" else "Telefon",
                                                                               "type": "Computer", "volume_percent": 64}})
        if p == "/me/player/queue" and m == "GET":
            return self.antworte({"currently_playing": Attrappe.spielt["titel"], "queue": [lied("trk2", "Abendrot")]})
        return self.antworte({"error": {"status": 404, "message": "Not found"}}, 404)


def starte_attrappe(port=0):
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", port), Attrappe)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


def lade(pfad, name):
    lader = importlib.machinery.SourceFileLoader(name, pfad)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, lader))
    lader.exec_module(m)
    return m


class Probe(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="spotify-test-")
        heim = cls.tmp + "/heim"
        os.makedirs(heim + "/bin")
        os.makedirs(heim + "/.config/orchard")
        with open(heim + "/bin/orchard-geheim", "w") as f:
            f.write('#!/bin/sh\nd="$HOME/geheim"; mkdir -p "$d"; case $1 in setze) cat >"$d/$2";; lies) cat "$d/$2" 2>/dev/null || exit 1;; da) [ -f "$d/$2" ];; loesche) rm -f "$d/$2";; esac\n')
        cls.flagge = cls.tmp + "/spotifyd-laeuft"
        # spotifyd-Attrappe: merkt sich Aufruf und Anmeldedatei, meldet sich als Gerät, bis sie beendet wird.
        with open(heim + "/bin/spotifyd", "w") as f:
            f.write(f'''#!/usr/bin/env python3
import json, os, signal, sys, time
a = sys.argv[1:]
c = a[a.index("--cache-path") + 1]
if a and a[0] == "authenticate":
    print("Browse to: https://accounts.spotify.com/authorize?client_id=probe&state=x", flush=True)
    os.makedirs(c + "/oauth", exist_ok=True)
    open(c + "/oauth/credentials.json", "w").write('{{"username":"probe","auth_type":1,"auth_data":"ZXJmdW5kZW4="}}')
    sys.exit(0)
d = c + "/oauth/credentials.json"
json.dump({{"argv": a, "anmeldung": open(d).read(), "modus": oct(os.stat(d).st_mode & 0o777)}}, open("{cls.tmp}/spotifyd.json", "w"))
open("{cls.flagge}", "w").close()
def ende(*_):
    os.unlink("{cls.flagge}")
    sys.exit(0)
signal.signal(signal.SIGTERM, ende)
while True:
    time.sleep(0.2)
''')
        for n in ("orchard-geheim", "spotifyd"):
            os.chmod(heim + "/bin/" + n, 0o755)
        cls.srv = starte_attrappe()
        port = cls.srv.server_address[1]
        Attrappe.flagge = cls.flagge
        cls.empfang = port + 1 if port < 65000 else port - 1000
        os.environ.update(HOME=heim, XDG_CONFIG_HOME=heim + "/.config", XDG_STATE_HOME=heim + "/.local/state", XDG_DATA_HOME=heim + "/.local/share",
                          XDG_CACHE_HOME=heim + "/.cache", XDG_RUNTIME_DIR=cls.tmp + "/lauf", ORCHARD_GEHEIM=heim + "/bin/orchard-geheim",
                          ORCHARD_SPOTIFYD=heim + "/bin/spotifyd", ORCHARD_SPOTIFY_API=f"http://127.0.0.1:{port}/v1",
                          ORCHARD_SPOTIFY_KONTO=f"http://127.0.0.1:{port}", ORCHARD_LANG="de")
        os.makedirs(cls.tmp + "/lauf", mode=0o700)
        with open(heim + "/.config/orchard/einstellungen.json", "w") as f:
            json.dump({"spotify": {"clientId": CLIENT, "port": cls.empfang}, "musik": {"ordner": heim + "/Music"}}, f)
        cls.heim = heim
        cls.sp = lade(WURZEL + "/bin/orchard-spotify", "orchard_spotify_test")

    @classmethod
    def tearDownClass(cls):
        cls.srv.shutdown()
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def browser(self, adresse):
        """Statt eines Browsers: Freigabe abholen und der Weiterleitung zum Empfänger folgen."""
        threading.Thread(target=lambda: urllib.request.urlopen(adresse, timeout=10).read(), daemon=True).start()

    def angemeldet(self):
        z = self.sp.Zugang()
        if not z.da():
            self.sp.anmelden(CLIENT, z, oeffnen=self.browser, frist=10)
        return z

    def test_1_client_id_und_adressen(self):
        for falsch in ("", "abc", "0123456789abcdeg0123456789abcdef", CLIENT + "0", "../" + CLIENT[3:], CLIENT[:31]):
            with self.assertRaises(self.sp.Fehler):
                self.sp.client_id_pruefen(falsch)
        self.assertEqual(self.sp.client_id_pruefen(" " + CLIENT + "\n"), CLIENT)
        # Eingefügt mit Leerzeichen, Anführungszeichen, unsichtbaren Zeichen, Großbuchstaben oder in mehr Text
        for eingefuegt in (CLIENT[:16] + " " + CLIENT[16:], "„" + CLIENT + "“", CLIENT + "\u200b", CLIENT.upper(), "Client ID: " + CLIENT):
            self.assertEqual(self.sp.client_id_pruefen(eingefuegt), CLIENT, repr(eingefuegt))
        self.assertTrue(self.sp.erlaubt("https://api.spotify.com/v1/me"))
        for unsicher in ("http://api.spotify.com/v1", "http://localhost:1/x", "file:///etc/passwd", "ftp://127.0.0.1/"):
            self.assertFalse(self.sp.erlaubt(unsicher), unsicher)
        self.assertEqual(self.sp.lang("sp:t:trk1"), ("spotify:track:trk1", "trk1"))
        for falsch in ("sp:t:../x", "sp:x:abc", "spotify:track:abc", ""):
            with self.assertRaises(self.sp.Fehler):
                self.sp.lang(falsch)

    def test_2_pkce_anmeldung_und_token_nur_verschluesselt(self):
        z = self.sp.Zugang()
        self.assertTrue(self.sp.anmelden(CLIENT, z, oeffnen=self.browser, frist=10))
        auth = [a for a in Attrappe.aufrufe if a[1] == "/authorize"][-1][2]
        self.assertEqual(auth["code_challenge_method"], "S256")
        self.assertEqual(auth["redirect_uri"], f"http://127.0.0.1:{self.empfang}/callback")
        self.assertIn("user-modify-playback-state", auth["scope"])
        self.assertNotIn("code_verifier", auth)
        gespeichert = json.load(open(self.heim + "/geheim/spotify-zugang"))
        self.assertEqual(gespeichert["refresh"], "erneuern-1")
        # Nirgends sonst ein Token: weder in Einstellungen noch in anderen Dateien unter ~/.config, ~/.local, ~/.cache
        for wurzel, _, dateien in os.walk(self.heim):
            if "/geheim" in wurzel or "/bin" in wurzel:
                continue
            for d in dateien:
                inhalt = open(os.path.join(wurzel, d), "rb").read()
                self.assertNotIn(b"erneuern-1", inhalt, d)
                self.assertNotIn(b"zugang-1", inhalt, d)

    def test_3_falscher_zustand_wird_abgewiesen(self):
        z = self.sp.Zugang()

        def boeser_browser(adresse):
            ziel = f"http://127.0.0.1:{self.empfang}/callback?code=x&state=falsch"
            threading.Thread(target=lambda: self.assertRaises(Exception, urllib.request.urlopen, ziel, None, 5), daemon=True).start()
        with self.assertRaises(self.sp.Fehler) as e:
            self.sp.anmelden(CLIENT, z, oeffnen=boeser_browser, frist=2)
        self.assertEqual(e.exception.art, "anmeldung")

    def test_4_erneuern_401_und_takt(self):
        z = self.angemeldet()
        api = self.sp.Spotify(z)
        z.daten["bis"] = 0  # abgelaufen: vorher erneuern
        vorher = Attrappe.erneuert
        self.assertEqual(api.ich()["name"], "Probe Nutzer")
        self.assertEqual(Attrappe.erneuert, vorher + 1)
        self.assertEqual(json.load(open(self.heim + "/geheim/spotify-zugang"))["refresh"], Attrappe.tokens["refresh"])
        Attrappe.abgelaufen = 1  # 401 mitten drin: einmal erneuern und wiederholen
        self.assertTrue(api.ich()["premium"])
        self.assertEqual(Attrappe.erneuert, vorher + 2)
        Attrappe.takt = 1
        with self.assertRaises(self.sp.Fehler) as e:
            api.ich()
        self.assertEqual((e.exception.art, e.exception.mehr["warten"]), ("takt", 7))
        n = len(Attrappe.aufrufe)
        with self.assertRaises(self.sp.Fehler):
            api.ich()  # in der Pause gar nicht erst fragen
        self.assertEqual(len(Attrappe.aufrufe), n)
        z.gesperrt_bis = 0

    def test_5_suche_und_ansichten(self):
        api = self.sp.Spotify(self.angemeldet())
        o = api.suche("mira")
        self.assertEqual(Attrappe.aufrufe[-1][2]["limit"], "10")
        self.assertEqual([t["id"] for t in o["titel"]], ["sp:t:trk1", "sp:t:trk2"])  # „../böse“ fällt weg
        t = o["titel"][0]
        self.assertEqual((t["quelle"], t["kuenstler"], t["album_id"], t["jahr"], t["dauer"]), ("spotify", "Mira Sand", "sp:a:alb1", 2021, 201.0))
        self.assertTrue(t["cover"].startswith("u:https://i.scdn.co/") and t["cover"].endswith("300"))
        self.assertEqual(o["oben"]["art"], "kuenstler")
        self.assertEqual([p["id"] for p in o["listen"]], ["sp:l:pl1"])
        al = api.album("sp:a:alb1")
        self.assertEqual((al["anzahl"], al["dauer"], al["label"], al["titel"][1]["cover"]), (2, 300.0, "Sandlabel", al["cover"]))
        k = api.kuenstler("sp:k:mira1")
        self.assertEqual(([a["id"] for a in k["alben_liste"]], [a["id"] for a in k["singles"]]), (["sp:a:alb1"], ["sp:a:sng1"]))
        self.assertEqual([b["id"] for b in k["beliebt"]], ["sp:t:trk1"])  # fremde Künstler aus der Suche fallen weg
        l = api.liste("sp:l:pl1")
        self.assertEqual((l["anzahl"], l["titel"][59]["id"]), (60, "sp:t:pt59"))
        self.assertEqual(api.bibliothek("titel")["zeilen"][0]["favorit"], 1)
        api.merke(["sp:t:trk1"], True)
        self.assertEqual(Attrappe.aufrufe[-1][:3], ("PUT", "/v1/me/library", {"uris": "spotify:track:trk1"}))
        self.assertEqual(api.enthalten(["sp:t:trk1", "sp:a:alb1"]), [True, True])

    def test_5b_herz_auf_detailseiten(self):
        api = self.sp.Spotify(self.angemeldet())
        Attrappe.gemerkt = {"spotify:track:trk1", "spotify:album:alb1", "spotify:track:pt3", "spotify:track:pt45"}
        al = api.album("sp:a:alb1")
        self.assertEqual((al["favorit"], [t["favorit"] for t in al["titel"]]), (1, [1, 0]))
        k = api.kuenstler("sp:k:mira1")
        self.assertEqual((k["favorit"], [t["favorit"] for t in k["beliebt"]]), (0, [1]))
        l = api.liste("sp:l:pl1")  # 60 Titel: zwei Abfragen zu je höchstens 40
        self.assertEqual((l["favorit"], [t["id"] for t in l["titel"] if t["favorit"]]), (0, ["sp:t:pt3", "sp:t:pt45"]))
        self.assertEqual(api.bibliothek("zuletzt")["zeilen"][0]["favorit"], 1)
        # Eigene Änderung gilt sofort, auch wenn Spotify sie noch nicht meldet.
        api.merke(["sp:a:alb1"], False)
        Attrappe.gemerkt.add("spotify:album:alb1")
        self.assertEqual(api.album("sp:a:alb1")["favorit"], 0)
        api.merke(["sp:t:trk2"], True)
        Attrappe.gemerkt.discard("spotify:track:trk2")
        self.assertEqual([t["favorit"] for t in api.album("sp:a:alb1")["titel"]], [1, 1])
        # Klappt die Abfrage nicht, bleibt die Seite stehen (Herzen aus).
        Attrappe.merkliste_kaputt = True
        try:
            al = self.sp.Spotify(self.angemeldet()).album("sp:a:alb1")
        finally:
            Attrappe.merkliste_kaputt = False
            Attrappe.gemerkt = set(Attrappe.GEMERKT)
        self.assertEqual((al["anzahl"], al["favorit"], [t["favorit"] for t in al["titel"]]), (2, 0, [0, 0]))

    def test_6_geraet_freischalten_und_klartext_nur_zur_laufzeit(self):
        self.angemeldet()
        s = self.sp.Steuerung()
        self.assertTrue(s.geraet.anmelden(frist=10))
        self.assertFalse(os.path.exists(self.tmp + "/lauf/orchard-spotify/anmelden"))
        self.assertTrue(os.path.isfile(self.heim + "/geheim/spotify-geraet"))
        z = s.spiele(ids=["n:dz:1", "sp:t:trk1", "sp:t:trk2"], ab=2)
        self.assertEqual(z["titel"]["id"], "sp:t:trk2")
        info = json.load(open(self.tmp + "/spotifyd.json"))
        self.assertEqual(info["modus"], "0o600")
        self.assertIn("--disable-discovery", info["argv"])
        self.assertIn("--use-mpris", info["argv"])
        self.assertNotIn("zugang", " ".join(info["argv"]))
        play = [a for a in Attrappe.aufrufe if a[1] == "/v1/me/player/play"][-1]
        self.assertEqual(json.loads(play[3]), {"uris": ["spotify:track:trk1", "spotify:track:trk2"], "offset": {"position": 1}})
        self.assertEqual(play[2]["device_id"], "orch1")
        st = s.stand()
        self.assertTrue(st["laeuft"] and st["spotify"]["eigen"])
        self.assertEqual((st["titel"]["favorit"], st["lautstaerke"]), (1, 64))
        s.beenden()
        self.assertFalse(os.path.exists(self.tmp + "/lauf/orchard-spotify/cache"))  # Klartext wieder fort
        self.assertFalse(os.path.exists(self.flagge))

    def test_7_musikdienst_leitet_an_spotify(self):
        self.angemeldet()
        geheim = self.heim + "/geheim/spotify-geraet"
        if not os.path.exists(geheim):
            open(geheim, "w").write("{}")
        m = lade(WURZEL + "/bin/orchard-musik", "orchard_musik_spotify_test")
        d = m.Dienst()
        d.quellen, d.radio = [], []
        gesendet = []
        d.sende = gesendet.append
        d.sp_wache_starten = lambda: None
        schleife = asyncio.new_event_loop()
        d.schleife = schleife
        d.schleife_thread = threading.get_ident()
        try:
            o = schleife.run_until_complete(d.befehl({"b": "sp_suche", "q": "mira"}))
            self.assertEqual(o["titel"][0]["id"], "sp:t:trk1")
            o = schleife.run_until_complete(d.befehl({"b": "album", "id": "sp:a:alb1"}))
            self.assertEqual(o["name"], "Stille Wasser")
            self.assertEqual(schleife.run_until_complete(d.befehl({"b": "spiele", "art": "album", "id": "sp:a:alb1"})), {"ok": True})
            play = [a for a in Attrappe.aufrufe if a[1] == "/v1/me/player/play"][-1]
            self.assertEqual(json.loads(play[3])["context_uri"], "spotify:album:alb1")
            stand = [g for g in gesendet if g.get("e") == "stand"][-1]
            self.assertEqual((stand["titel"]["id"], stand["titel"]["quelle"], stand["anzahl"]), ("sp:t:trk1", "spotify", 1))
            schleife.run_until_complete(d.befehl({"b": "taste", "was": "weiter"}))
            self.assertIn(("POST", "/v1/me/player/next"), [a[:2] for a in Attrappe.aufrufe])
            self.assertEqual([g for g in gesendet if g.get("e") == "stand"][-1]["titel"]["id"], "sp:t:trk2")
            schleife.run_until_complete(d.befehl({"b": "lautstaerke", "w": 120}))
            self.assertEqual([a for a in Attrappe.aufrufe if a[1] == "/v1/me/player/volume"][-1][2]["volume_percent"], "100")
            q = schleife.run_until_complete(d.befehl({"b": "schlange"}))
            self.assertEqual([z["id"] for z in q["zeilen"]], ["sp:t:trk2", "sp:t:trk2"])
            o = schleife.run_until_complete(d.befehl({"b": "favorit", "id": "sp:t:trk2", "an": False}))
            self.assertEqual(Attrappe.aufrufe[-1][:2], ("DELETE", "/v1/me/library"))
            with self.assertRaises(m.Fehler) as e:
                schleife.run_until_complete(d.befehl({"b": "laden", "art": "album", "id": "sp:a:alb1"}))
            self.assertEqual(e.exception.art, "spotify_laden")
            o = schleife.run_until_complete(d.befehl({"b": "liedtext", "id": "sp:t:trk2"}))
            self.assertIn("zeilen", o)
            # Eigene Musik spielen: Spotify hält an und ist nicht mehr die Wiedergabe.
            schleife.run_until_complete(d.befehl({"b": "spiele", "titel": []}))
            self.assertFalse(d.sp_aktiv())
            self.assertIn(("PUT", "/v1/me/player/pause"), [a[:2] for a in Attrappe.aufrufe])
            g = schleife.run_until_complete(d.befehl({"b": "sp_geraete"}))
            self.assertEqual([x["id"] for x in g["liste"]][:1], ["dieser"])
            self.assertIn("handy1", [x["id"] for x in g["liste"]])
        finally:
            d.beenden = lambda: None
            if d._sp:
                d._sp.beenden()
            schleife.close()

    def dienst(self, name):
        """Musikdienst mit Schein-mpv: merkt sich, was mpv tun soll, statt es zu starten."""
        m = lade(WURZEL + "/bin/orchard-musik", name)
        d = m.Dienst()
        d.quellen, d.radio = [], []
        d.gesendet = []
        d.sende = d.gesendet.append
        d.sp_wache_starten = lambda: None
        d.mpv_befehle = []
        d.mpv_setze = lambda n, w: d.mpv_befehle.append((n, w))

        async def ruf(befehl):
            d.mpv_befehle.append(tuple(befehl))
            return {}
        d.mpv_ruf = ruf
        d.schleife = asyncio.new_event_loop()
        d.schleife_thread = threading.get_ident()
        return m, d

    def test_9_stopp_greift_immer(self):
        """Tim: „Musik läuft, ich kann sie nicht ausmachen, Dashboard zeigt nichts“ – Spotify galt noch als Wiedergabe,
        obwohl mpv spielte; Tasten gingen an Spotify, das Dashboard bekam „nichts“ gemeldet."""
        self.angemeldet()
        geheim = self.heim + "/geheim/spotify-geraet"
        if not os.path.exists(geheim):
            open(geheim, "w").write("{}")
        m, d = self.dienst("orchard_musik_stopp_test")
        s = d.spotify()
        lauf = d.schleife.run_until_complete
        try:
            # 1) Spotify „aktiv“, aber mpv ist hörbar: Pause hält mpv an, nicht Spotify; der Stand zeigt mpv.
            s.aktiv = True
            d.schlange, d.platz, d.laeuft, d.mpv_pause, d.mpv_leer = ["x1"], 0, True, False, False
            d.mpv_schreiber = object()
            lauf(d.befehl({"b": "taste", "was": "pause"}))
            self.assertFalse(d.sp_aktiv())
            self.assertIn(("pause", True), d.mpv_befehle)
            self.assertNotIn("spotify", [g for g in d.gesendet if g.get("e") == "stand"][-1])
            # 2) Gerät „Dieser Computer“ gewählt, während mpv spielt: mpv hält an.
            d.mpv_befehle.clear()
            d.laeuft = True
            lauf(d.befehl({"b": "sp_geraet", "id": "dieser"}))
            lauf(asyncio.sleep(0.05))  # aus_thread-Rückrufe laufen
            self.assertTrue(d.sp_aktiv())
            self.assertIn(("pause", True), d.mpv_befehle)
            self.assertFalse(d.laeuft)
            # 3) Spotify spielt hier, antwortet aber nicht auf Pause: spotifyd wird beendet – sicher still.
            lauf(d.befehl({"b": "spiele", "titel": ["sp:t:trk1"]}))
            self.assertTrue(s.geraet.laeuft())
            d.mpv_befehle.clear()
            Attrappe.pause_kaputt = True
            o = lauf(d.befehl({"b": "taste", "was": "stopp"}))
            self.assertEqual(o, {"ok": True})
            self.assertFalse(s.geraet.laeuft())
            self.assertIn(("pause", True), d.mpv_befehle)  # mpv bekommt Stopp immer mit
            # 4) Eigene Musik übernimmt, Spotify hängt: höchstens kurz warten, dann ist mpv dran.
            s.aktiv, s.z = True, {"laeuft": True}
            t = time.time()
            lauf(d.sp_abgeben(warten=0.5))
            self.assertLess(time.time() - t, 3)
            self.assertFalse(d.sp_aktiv())
        finally:
            Attrappe.pause_kaputt = False
            d.beenden = lambda: None
            s.beenden()
            d.schleife.close()

    def test_10_zeit_ist_nicht_kein_netz(self):
        """Tim: „keine Verbindung mit Spotify, obwohl Internet da war“ – eine zu lange Antwort ist kein fehlendes Netz."""
        stumm = socket.socket()
        stumm.bind(("127.0.0.1", 0))
        stumm.listen(1)
        try:
            with self.assertRaises(self.sp.Fehler) as e:
                self.sp.anfrage("GET", f"http://127.0.0.1:{stumm.getsockname()[1]}/x", frist=0.5)
            self.assertEqual(e.exception.art, "zeit")
        finally:
            stumm.close()
        frei = socket.socket()
        frei.bind(("127.0.0.1", 0))
        port = frei.getsockname()[1]
        frei.close()  # niemand hört zu: das ist „kein Netz“
        with self.assertRaises(self.sp.Fehler) as e:
            self.sp.anfrage("GET", f"http://127.0.0.1:{port}/x", frist=2)
        self.assertEqual(e.exception.art, "netz")

    def test_11_abspielen_holt_das_geraet_und_bestaetigt(self):
        self.angemeldet()
        geheim = self.heim + "/geheim/spotify-geraet"
        if not os.path.exists(geheim):
            open(geheim, "w").write("{}")
        s = self.sp.Steuerung()
        schritte = []
        s.schritt = lambda de, en: schritte.append(de)
        alt = self.sp.FRIST_SPIELEN
        try:
            Attrappe.spielt["geraet"] = "handy1"  # zuletzt lief es am Handy
            n = len(Attrappe.aufrufe)
            z = s.spiele(ids=["sp:t:trk1"])
            wege = [a[:2] for a in Attrappe.aufrufe[n:] if a[0] == "PUT"]
            self.assertLess(wege.index(("PUT", "/v1/me/player")), wege.index(("PUT", "/v1/me/player/play")))  # erst hierher holen
            self.assertTrue(z["laeuft"])
            self.assertTrue(any("startet" in x for x in schritte) and any("spielt gleich" in x for x in schritte))
            # Spotify lässt „Abspielen“ hängen, spielt aber: kein Fehler.
            self.sp.FRIST_SPIELEN = 0.5
            Attrappe.spielen_haengt = 1.5
            self.assertTrue(s.spiele(ids=["sp:t:trk2"])["laeuft"])
            # … und wenn danach nichts spielt: klarer Grund statt „kein Netz“.
            Attrappe.spielt["an"] = False
            Attrappe.spielen_tut_nichts = True
            with self.assertRaises(self.sp.Fehler) as e:
                s.spiele(ids=["sp:t:trk2"])
            self.assertEqual(e.exception.art, "geraet_still")
        finally:
            self.sp.FRIST_SPIELEN = alt
            Attrappe.spielen_haengt, Attrappe.spielen_tut_nichts = 0.0, False
            s.beenden()

    def test_12_grund_aus_dem_protokoll(self):
        g = self.sp.Geraet()
        os.makedirs(os.path.dirname(g.log), exist_ok=True)
        for zeile, art in (("[ERROR librespot_core::session] Authentication failed: BadCredentials", "geraet_anmeldung"),
                           ("[ERROR spotifyd] failed to open audio device: Connection refused (pulse)", "geraet_ton"),
                           ("[WARN librespot_core] dns error: failed to lookup address", "netz"),
                           ("[INFO spotifyd] alles gut", None)):
            with open(g.log, "w") as f:
                f.write("[INFO spotifyd] Loading config\n" + zeile + "\n")
            self.assertEqual((g.diagnose() or (None, None, None))[2], art, zeile)
        # spotifyd stirbt gleich nach dem Start: Grund aus dem Protokoll, nicht „Gerät fehlt“.
        g.prozess = subprocess.Popen(["true"])
        g.prozess.wait()
        with open(g.log, "w") as f:
            f.write("[ERROR librespot_core::session] Authentication failed: BadCredentials\n")
        with self.assertRaises(self.sp.Fehler) as e:
            g.finde(self.sp.Spotify(self.angemeldet()), warten=1)
        self.assertEqual(e.exception.art, "geraet_anmeldung")

    def test_13_freischalten_zeigt_den_link(self):
        g = self.sp.Geraet()
        links = []
        self.assertTrue(g.anmelden(frist=10, oeffnen=links.append))
        self.assertEqual(links, ["https://accounts.spotify.com/authorize?client_id=probe&state=x"])

    def test_14_erneut_nach_fehler(self):
        self.angemeldet()
        geheim = self.heim + "/geheim/spotify-geraet"
        if not os.path.exists(geheim):
            open(geheim, "w").write("{}")
        m, d = self.dienst("orchard_musik_erneut_test")
        lauf = d.schleife.run_until_complete
        alt = self.sp.FRIST_SPIELEN
        try:
            sp = m.spotify_modul()
            sp.FRIST_SPIELEN = 0.5
            Attrappe.spielt["an"] = False
            Attrappe.spielen_haengt, Attrappe.spielen_tut_nichts = 1.0, True
            o = lauf(d.befehl({"b": "spiele", "titel": ["sp:t:trk1"]}))
            self.assertEqual(o.get("art"), "spotify_geraet_still")
            meldung = [g for g in d.gesendet if g.get("e") == "meldung"][-1]
            self.assertEqual(meldung["aktion"], "nochmal")
            self.assertTrue(any(g.get("schritt") for g in d.gesendet if g.get("e") == "meldung"))  # Fortschritt kam an
            Attrappe.spielen_haengt, Attrappe.spielen_tut_nichts = 0.0, False
            self.assertEqual(lauf(d.befehl({"b": "sp_nochmal"})), {"ok": True})
            self.assertTrue(d.sp_aktiv())
            self.assertEqual([g for g in d.gesendet if g.get("e") == "meldung"][-1]["de"], "")  # Fortschritt weg
        finally:
            m.spotify_modul().FRIST_SPIELEN = alt
            Attrappe.spielen_haengt, Attrappe.spielen_tut_nichts = 0.0, False
            d.beenden = lambda: None
            if d._sp:
                d._sp.beenden()
            d.schleife.close()

    def test_8_befehlszeile(self):
        p = subprocess.run([WURZEL + "/bin/orchard-spotify"], capture_output=True, text=True)
        self.assertEqual(p.returncode, 64)
        p = subprocess.run([WURZEL + "/bin/orchard-spotify", "status"], capture_output=True, text=True)
        o = json.loads(p.stdout)
        self.assertTrue(o["clientId"])
        self.assertEqual(o["ruecksprung"], f"http://127.0.0.1:{self.empfang}/callback")


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--server":
        BILD_BASIS = f"http://127.0.0.1:{int(sys.argv[2])}/img/"
        starte_attrappe(int(sys.argv[2]))
        Attrappe.tokens = {"access": "zugang-vm", "refresh": "erneuern-vm"}
        Attrappe.flagge = sys.argv[3] if len(sys.argv) > 3 else ""
        while True:
            time.sleep(3600)
    unittest.main(verbosity=1)
