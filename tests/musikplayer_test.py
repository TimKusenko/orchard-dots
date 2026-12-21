#!/usr/bin/env python3
"""Tests für bin/orchard-musik gegen eine Server-Attrappe auf 127.0.0.1 (Subsonic-JSON, erfundene Titel).
Nie ein echter Server. Mit --server <port> läuft nur die Attrappe (für Bilder in der Test-VM)."""
import hashlib
import http.server
import importlib.machinery
import importlib.util
import json
import os
import random
import shutil
import socket
import ssl
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from urllib.parse import parse_qs, urlsplit

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROGRAMM = WURZEL + "/bin/orchard-musik"
PASSWORT = "Gans-Geheim-4711"
NUTZER = "probe"

SILBEN = ["ka", "lo", "mi", "ra", "ve", "su", "no", "ti", "ba", "del", "mar", "fen", "ost", "lu", "ria", "zon"]
WOERTER = ["Nacht", "Licht", "Meer", "Wind", "Glas", "Feuer", "Stadt", "Sommer", "Nebel", "Stern", "Wellen", "Zeit", "Echo", "Garten", "Morgen", "Spur"]


def erfunden(r, n=2):
    return "".join(r.choice(SILBEN) for _ in range(n)).capitalize()


def katalog(anzahl=5000, seed=7):
    r = random.Random(seed)
    kuenstler = [{"id": f"ar{i}", "name": erfunden(r) + " " + erfunden(r, 3)} for i in range(60)]
    alben, lieder = [], []
    i = 0
    while len(lieder) < anzahl:
        k = kuenstler[i % len(kuenstler)]
        al = {"id": f"al{i}", "name": r.choice(WOERTER) + " " + r.choice(WOERTER).lower(), "artist": k["name"], "artistId": k["id"],
              "year": 1990 + r.randrange(35), "coverArt": f"al{i}", "created": f"20{10 + i % 15:02d}-0{1 + i % 9}-1{i % 9}T10:00:00Z",
              "playCount": r.randrange(0, 40)}
        n = min(12, anzahl - len(lieder))
        for t in range(n):
            lieder.append({"id": f"s{len(lieder)}", "title": r.choice(WOERTER) + " " + erfunden(r), "artist": k["name"], "artistId": k["id"],
                           "album": al["name"], "albumId": al["id"], "track": t + 1, "discNumber": 1, "year": al["year"],
                           "duration": 3, "coverArt": al["id"], "suffix": "mp3", "size": 0, "bitRate": 128, "playCount": r.randrange(0, 9),
                           "created": al["created"], "replayGain": {"trackGain": -6.5, "albumGain": -7.0}})
        al["songCount"], al["duration"] = n, 3 * n
        alben.append(al)
        i += 1
    for k in kuenstler:
        k["albumCount"] = sum(1 for a in alben if a["artistId"] == k["id"])
    return kuenstler, alben, lieder


class Attrappe:
    def __init__(self, ordner, anzahl=5000, tls=False, port=0):
        self.ordner = ordner
        self.kuenstler, self.alben, self.lieder = katalog(anzahl)
        self.nach_id = {s["id"]: s for s in self.lieder}
        self.stern = {"s1", "s5", "al2"}
        self.listen = {"pl1": {"name": "Für unterwegs", "lieder": ["s1", "s2", "s3", "s40"]}}
        self.aufrufe = []
        self.weg = False
        self.abbruch = 0  # so viele Downloads brechen nach der Hälfte ab
        self.umleiten = ""
        self.ton = ordner + "/ton.mp3"
        self.bild = ordner + "/cover.png"
        if not os.path.exists(self.ton):
            subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-f", "lavfi", "-i", "sine=frequency=440:duration=3", "-b:a", "128k", self.ton], check=True)
            subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-f", "lavfi", "-i", "color=c=0x3a6ea5:s=64x64", "-frames:v", "1", self.bild], check=True)
        with open(self.ton, "rb") as f:
            self.ton_daten = f.read()
        # Zwölf Farbverläufe als Cover, damit Ansichten nach etwas aussehen.
        self.bilder = []
        farben = ["e76f51 264653", "f4a261 2a9d8f", "8338ec 3a86ff", "ff006e fb5607", "06d6a0 118ab2", "ffd166 ef476f",
                  "6d597a e56b6f", "355070 eaac8b", "b5179e 4361ee", "52b788 081c15", "f72585 7209b7", "fca311 14213d"]
        for i, f in enumerate(farben):
            p = f"{ordner}/cover{i}.png"
            if not os.path.exists(p):
                a, b = f.split()
                subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-f", "lavfi", "-i", f"gradients=s=300x300:c0=0x{a}:c1=0x{b}:x0=0:y0=0:x1=300:y1=300:seed={i}",
                                "-frames:v", "1", p], check=False)
            self.bilder.append(p if os.path.exists(p) else self.bild)
        for s in self.lieder:
            s["size"] = len(self.ton_daten)
        a = self

        class H(http.server.BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def log_message(self, *x):
                pass

            def do_GET(self):
                a.anfrage(self)

        self.srv = http.server.ThreadingHTTPServer(("127.0.0.1", port), H)
        self.srv.daemon_threads = True
        if tls:
            subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=127.0.0.1",
                            "-keyout", ordner + "/k.pem", "-out", ordner + "/c.pem"], capture_output=True, check=True)
            ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            ctx.load_cert_chain(ordner + "/c.pem", ordner + "/k.pem")
            self.srv.socket = ctx.wrap_socket(self.srv.socket, server_side=True)
        self.port = self.srv.server_address[1]
        self.adresse = ("https" if tls else "http") + f"://127.0.0.1:{self.port}"
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()

    def antwort(self, h, o, status=200):
        roh = json.dumps({"subsonic-response": {"status": "ok", "version": "1.16.1", "type": "attrappe", "serverVersion": "0.1", "openSubsonic": True, **o}}).encode()
        h.send_response(status)
        h.send_header("Content-Type", "application/json")
        h.send_header("Content-Length", str(len(roh)))
        h.end_headers()
        h.wfile.write(roh)

    def fehler(self, h, code, text):
        roh = json.dumps({"subsonic-response": {"status": "failed", "version": "1.16.1", "error": {"code": code, "message": text}}}).encode()
        h.send_response(200)
        h.send_header("Content-Type", "application/json")
        h.send_header("Content-Length", str(len(roh)))
        h.end_headers()
        h.wfile.write(roh)

    def mit_stern(self, x):
        return dict(x, starred="2024-01-01T00:00:00Z") if x["id"] in self.stern else x

    def anfrage(self, h):
        if self.weg:
            h.connection.close()
            return
        t = urlsplit(h.path)
        q = {k: v[-1] for k, v in parse_qs(t.query).items()}
        qa = parse_qs(t.query)
        ep = t.path.rsplit("/", 1)[-1].removesuffix(".view")
        self.aufrufe.append((ep, q, dict(h.headers)))
        if self.umleiten and ep == "ping":
            h.send_response(302)
            h.send_header("Location", self.umleiten + h.path)
            h.send_header("Content-Length", "0")
            h.end_headers()
            return
        if not t.path.startswith("/rest/"):
            h.send_error(404)
            return
        if q.get("u") != NUTZER or q.get("t") != hashlib.md5((PASSWORT + q.get("s", "")).encode()).hexdigest():
            return self.fehler(h, 40, "Wrong username or password")
        if ep == "ping":
            return self.antwort(h, {})
        if ep == "getAlbumList2":
            von, n = int(q.get("offset", 0)), int(q.get("size", 10))
            return self.antwort(h, {"albumList2": {"album": [self.mit_stern(x) for x in self.alben[von:von + n]]}})
        if ep == "getArtists":
            return self.antwort(h, {"artists": {"index": [{"name": "A", "artist": self.kuenstler}]}})
        if ep == "search3":
            von, n = int(q.get("songOffset", 0)), int(q.get("songCount", 20))
            return self.antwort(h, {"searchResult3": {"song": [self.mit_stern(x) for x in self.lieder[von:von + n]]}})
        if ep == "getStarred2":
            return self.antwort(h, {"starred2": {"song": [self.nach_id[i] for i in self.stern if i in self.nach_id], "album": [x for x in self.alben if x["id"] in self.stern]}})
        if ep == "getPlaylists":
            return self.antwort(h, {"playlists": {"playlist": [{"id": k, "name": v["name"], "songCount": len(v["lieder"])} for k, v in self.listen.items()]}})
        if ep == "getPlaylist":
            l = self.listen.get(q.get("id"))
            return self.antwort(h, {"playlist": {"id": q.get("id"), "name": l["name"], "entry": [self.nach_id[i] for i in l["lieder"]]}}) if l else self.fehler(h, 70, "nf")
        if ep in ("star", "unstar"):
            for k in ("id", "albumId", "artistId"):
                for i in qa.get(k, []):
                    (self.stern.add if ep == "star" else self.stern.discard)(i)
            return self.antwort(h, {})
        if ep in ("setRating", "scrobble"):
            return self.antwort(h, {})
        if ep == "createPlaylist":
            pid = q.get("playlistId") or f"pl{len(self.listen) + 1}"
            self.listen[pid] = {"name": q.get("name") or self.listen.get(pid, {}).get("name", "?"), "lieder": qa.get("songId", [])}
            return self.antwort(h, {"playlist": {"id": pid}})
        if ep == "updatePlaylist":
            l = self.listen[q["playlistId"]]
            for i in sorted((int(x) for x in qa.get("songIndexToRemove", [])), reverse=True):
                l["lieder"].pop(i)
            l["lieder"] += qa.get("songIdToAdd", [])
            if q.get("name"):
                l["name"] = q["name"]
            return self.antwort(h, {})
        if ep == "deletePlaylist":
            self.listen.pop(q.get("id"), None)
            return self.antwort(h, {})
        if ep == "getLyricsBySongId":
            return self.antwort(h, {"lyricsList": {"structuredLyrics": [{"synced": True, "line": [{"start": 0, "value": "Erste Zeile"}, {"start": 1500, "value": "Zweite <b>Zeile</b>"}]}]}})
        if ep == "getCoverArt":
            n = int("".join(c for c in q.get("id", "0") if c.isdigit()) or 0)
            with open(self.bilder[n % len(self.bilder)] if self.bilder else self.bild, "rb") as f:
                roh = f.read()
            h.send_response(200)
            h.send_header("Content-Type", "image/png")
            h.send_header("Content-Length", str(len(roh)))
            h.end_headers()
            h.wfile.write(roh)
            return
        if ep in ("stream", "download"):
            roh = self.ton_daten
            start = 0
            if h.headers.get("Range"):
                start = int(h.headers["Range"].split("=")[1].split("-")[0])
            teil = roh[start:]
            h.send_response(206 if start else 200)
            h.send_header("Content-Type", "audio/mpeg")
            h.send_header("Content-Length", str(len(teil)))
            h.send_header("Accept-Ranges", "bytes")
            if start:
                h.send_header("Content-Range", f"bytes {start}-{len(roh) - 1}/{len(roh)}")
            h.end_headers()
            if self.abbruch > 0 and ep == "download":
                self.abbruch -= 1
                h.wfile.write(teil[:len(teil) // 2])
                h.wfile.flush()
                h.connection.shutdown(socket.SHUT_RDWR)
                return
            h.wfile.write(teil)
            return
        return self.fehler(h, 70, "unknown")


def lade_modul():
    lader = importlib.machinery.SourceFileLoader("orchard_musik", PROGRAMM)
    spec = importlib.util.spec_from_loader("orchard_musik", lader)
    m = importlib.util.module_from_spec(spec)
    lader.exec_module(m)
    return m


class Probe(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="musik-test-")
        heim = cls.tmp + "/heim"
        os.makedirs(heim + "/bin")
        os.makedirs(heim + "/Music")
        # Geheimnis-Attrappe: Datei statt systemd-creds
        with open(heim + "/bin/orchard-geheim", "w") as f:
            f.write('#!/bin/sh\nd="$HOME/geheim"; mkdir -p "$d"; case $1 in setze) cat >"$d/$2";; lies) cat "$d/$2" 2>/dev/null || exit 1;; da) [ -f "$d/$2" ];; loesche) rm -f "$d/$2";; esac\n')
        os.chmod(heim + "/bin/orchard-geheim", 0o755)
        os.environ.update(HOME=heim, XDG_CONFIG_HOME=heim + "/.config", XDG_STATE_HOME=heim + "/.local/state", XDG_DATA_HOME=heim + "/.local/share",
                          XDG_CACHE_HOME=heim + "/.cache", XDG_RUNTIME_DIR=cls.tmp + "/lauf", ORCHARD_GEHEIM=heim + "/bin/orchard-geheim", ORCHARD_LANG="de")
        os.makedirs(cls.tmp + "/lauf", mode=0o700)
        os.makedirs(heim + "/.config/orchard")
        with open(heim + "/.config/orchard/einstellungen.json", "w") as f:
            json.dump({"musik": {"ordner": heim + "/Music", "platz": 1}}, f)
        cls.heim = heim
        cls.srv = Attrappe(cls.tmp)
        cls.mod = lade_modul()

    @classmethod
    def tearDownClass(cls):
        cls.srv.srv.shutdown()
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def dienst(self):
        d = self.mod.Dienst()
        d.quellen, d.radio = [], []
        return d

    def server_quelle(self, d, **mehr):
        a = {"art": "server", "adresse": self.srv.adresse, "benutzer": NUTZER, "passwort": PASSWORT, "name": "Zuhause", **mehr}
        d.arbeit.submit = lambda f, *x: None  # Abgleich hier von Hand
        return d.b_quelle_speichere(a)["id"]

    def test_1_falsches_passwort_und_kein_server(self):
        d = self.dienst()
        with self.assertRaises(self.mod.Fehler) as e:
            d.b_pruefe({"adresse": self.srv.adresse, "benutzer": NUTZER, "passwort": "falsch"})
        self.assertEqual(e.exception.art, "passwort")
        with self.assertRaises(self.mod.Fehler) as e:
            d.b_pruefe({"adresse": "http://127.0.0.1:9", "benutzer": NUTZER, "passwort": "x"})
        self.assertEqual(e.exception.art, "netz")
        with self.assertRaises(self.mod.Fehler) as e:
            d.b_pruefe({"adresse": "ftp://x", "benutzer": NUTZER, "passwort": "x"})
        self.assertEqual(e.exception.art, "adresse")
        o = d.b_pruefe({"adresse": self.srv.adresse, "benutzer": NUTZER, "passwort": PASSWORT})
        self.assertTrue(o["ok"] and o["unsicher"])

    def test_2_passwort_nie_im_klartext(self):
        d = self.dienst()
        qid = self.server_quelle(d)
        roh = open(self.heim + "/.config/orchard/musik.json").read()
        self.assertNotIn(PASSWORT, roh)
        self.assertEqual(open(self.heim + "/geheim/musik-" + qid).read(), PASSWORT)
        # Kein Aufruf trägt das Passwort selbst, nur Token und Salz
        self.assertTrue(all(PASSWORT not in json.dumps(q) for _, q, _ in self.srv.aufrufe))

    def test_3_abgleich_5000_titel_schnell(self):
        d = self.dienst()
        qid = self.server_quelle(d)
        t = time.monotonic()
        d.abgleich(qid)
        dauer = time.monotonic() - t
        n = d.m.eins("SELECT count(*) n FROM titel WHERE quelle=?", qid)["n"]
        self.assertEqual(n, 5000)
        self.assertLess(dauer, 60)
        t = time.monotonic()
        seite = d.b_liste({"art": "titel", "von": 4900, "anzahl": 100})
        such = d.b_suche({"q": "nacht"})
        self.assertLess(time.monotonic() - t, 1.0)
        self.assertEqual(seite["gesamt"], 5000)
        self.assertTrue(such["titel"])
        self.assertEqual(d.m.eins("SELECT favorit FROM titel WHERE id=?", qid + ":s1")["favorit"], 1)
        st = d.b_start({})
        self.assertTrue(st["neu"] and st["favoriten"])
        al = d.b_album({"id": qid + ":al0"})
        self.assertEqual(len(al["titel"]), 12)
        self.assertEqual(d.b_listeninhalt({"id": qid + ":pl1"})["anzahl"], 4)
        lt = d.b_liedtext({"id": qid + ":s3"})
        self.assertTrue(lt["synchron"])
        self.assertEqual(lt["zeilen"][1]["text"], "Zweite <b>Zeile</b>")  # bleibt Text, die Oberfläche zeigt nur PlainText
        Probe.qid = qid
        Probe.d = d

    def test_4_laden_mit_abbruch_und_fortsetzen(self):
        d, qid = Probe.d, Probe.qid
        self.srv.abbruch = 1
        d.b_laden({"art": "album", "id": qid + ":al1"})
        threading.Thread(target=d.lader, daemon=True).start()
        d.laden_weckruf.set()
        ende = time.time() + 40
        while time.time() < ende and d.m.eins("SELECT count(*) n FROM offline WHERE zustand='da'")["n"] < 12:
            time.sleep(0.2)
        self.assertEqual(d.m.eins("SELECT count(*) n FROM offline WHERE zustand='da'")["n"], 12)
        bereiche = [k.get("Range") for ep, _, k in self.srv.aufrufe if ep == "download" and k.get("Range")]
        self.assertTrue(bereiche, "nach dem Abbruch wird an derselben Stelle weitergeladen")
        for r in d.m.alle("SELECT datei FROM offline"):
            self.assertTrue(os.path.getsize(r["datei"]) == len(self.srv.ton_daten))
            self.assertIn("/Orchard Offline/Zuhause/", r["datei"])
        st = d.laden_stand()
        self.assertGreater(st["belegt"], 0)
        # Ohne Netz: nur Heruntergeladenes zählt, klar erkennbar
        d.setze_online(qid, False, {"art": "netz"})
        self.assertEqual(d.b_liste({"art": "alben"})["gesamt"], 1)
        self.assertFalse(any(z["spielbar"] for z in d.b_album({"id": qid + ":al0"})["titel"]))
        self.assertTrue(all(z["spielbar"] for z in d.b_album({"id": qid + ":al1"})["titel"]))
        d.setze_online(qid, True)
        d.b_offline_loesche({"art": "album", "id": qid + ":al1"})
        self.assertEqual(d.m.eins("SELECT count(*) n FROM offline")["n"], 0)
        self.assertFalse(os.path.exists(self.heim + "/Music/Orchard Offline/Zuhause"))

    def test_5_server_weg(self):
        d, qid = Probe.d, Probe.qid
        self.srv.weg = True
        try:
            d.abgleich(qid)
            self.assertFalse(d.online(qid))
            self.assertEqual(d.zustand[qid]["fehler"]["art"], "netz")
        finally:
            self.srv.weg = False
        d.abgleich(qid)
        self.assertTrue(d.online(qid))

    def test_6_dateinamen_saeubern(self):
        s = self.mod.sauber
        self.assertEqual(s(".."), "Unbenannt")
        self.assertEqual(s("../../etc/passwd"), "-..-etc-passwd")
        self.assertEqual(s(".versteckt"), "versteckt")
        self.assertEqual(s("a\x00b\nc"), "a-b-c")
        self.assertNotIn("/", s("AC/DC"))
        d = Probe.d
        t = dict(d.m.eins("SELECT * FROM titel WHERE id=?", Probe.qid + ":s0"), titel="../../böse", album="..", kuenstler="/etc")
        p = d.ziel_datei(t)
        self.assertTrue(p.startswith(self.heim + "/Music/Orchard Offline/"))

    def test_7_weiterleitung_ohne_zugangsdaten(self):
        fremd = Attrappe(self.tmp, anzahl=10)
        self.srv.umleiten = fremd.adresse
        try:
            with self.assertRaises(self.mod.Fehler) as e:
                self.mod.Server({"adresse": self.srv.adresse, "benutzer": NUTZER}, PASSWORT).rufe("ping")
            self.assertEqual(e.exception.art, "weiterleitung")
            self.assertEqual(fremd.aufrufe, [])
            # Medien dürfen folgen, aber ohne Token
            s = self.mod.Server({"adresse": self.srv.adresse, "benutzer": NUTZER}, PASSWORT)
            c, a = s.oeffne(s.adresse("ping"), roh=True)
            c.close()
            self.assertTrue(fremd.aufrufe)
            self.assertNotIn("t", fremd.aufrufe[0][1])
            self.assertNotIn("u", fremd.aufrufe[0][1])
        finally:
            self.srv.umleiten = ""
            fremd.srv.shutdown()

    def test_8_zertifikat(self):
        os.makedirs(self.tmp + "/tls", exist_ok=True)
        tls = Attrappe(self.tmp + "/tls", anzahl=10, tls=True)
        try:
            with self.assertRaises(self.mod.Fehler) as e:
                self.mod.Server({"adresse": tls.adresse, "benutzer": NUTZER}, PASSWORT).rufe("ping")
            self.assertEqual(e.exception.art, "zertifikat")
            fp = e.exception.mehr["fingerabdruck"]
            self.assertEqual(len(fp), 95)
            self.assertEqual(tls.aufrufe, [], "vor der Prüfung wird nichts gesendet")
            self.mod.Server({"adresse": tls.adresse, "benutzer": NUTZER, "vertrauen": fp}, PASSWORT).rufe("ping")
            with self.assertRaises(self.mod.Fehler):
                self.mod.Server({"adresse": tls.adresse, "benutzer": NUTZER, "vertrauen": "AA:" + fp[3:]}, PASSWORT).rufe("ping")
        finally:
            tls.srv.shutdown()

    def test_9_weitergabe_und_wiedergabe(self):
        d = Probe.d
        d.weitergabe()
        url = d.adresse_fuer(Probe.qid + ":s7")
        self.assertTrue(url.startswith("http://127.0.0.1:"))
        self.assertNotIn(NUTZER, url)
        import urllib.request
        roh = urllib.request.urlopen(url, timeout=10).read()
        self.assertEqual(roh, self.srv.ton_daten)
        with self.assertRaises(Exception):
            urllib.request.urlopen(url.replace(d.schluessel, "falsch"), timeout=5)
        bild = urllib.request.urlopen(f"http://127.0.0.1:{d.port}/{d.schluessel}/c/" + "s%3A" + Probe.qid + "%3Aal3?g=300", timeout=10).read()
        self.assertTrue(bild.startswith(b"\x89PNG"))


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--server":
        a = Attrappe(tempfile.mkdtemp(prefix="attrappe-"), int(sys.argv[3]) if len(sys.argv) > 3 else 5000, port=int(sys.argv[2]))
        print("Attrappe auf", a.adresse, flush=True)
        threading.Event().wait()
    unittest.main(verbosity=2)
