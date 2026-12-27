#!/usr/bin/env python3
"""Tests für die Suche über alles (orchard-musik-netz: Katalog, MusicBrainz, YouTube) und die Musik aus dem Netz im
Dienst orchard-musik (Merken, Abspielen über die Weitergabe, Liedtext, Laden). Nie ein echter Dienst: Deezer,
MusicBrainz, ListenBrainz und der Tonstrom sind eine Attrappe auf 127.0.0.1, yt-dlp und orchard-klang sind kleine
Skripte mit erfundenen Antworten."""
import http.server
import importlib.machinery
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest
import urllib.request
from urllib.parse import parse_qs, urlsplit

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NETZ = WURZEL + "/bin/orchard-musik-netz"
REL = "12345678-1234-1234-1234-1234567890ab"
REC = "abcdef01-2345-6789-abcd-ef0123456789"
TON = b"\x1aE\xdf\xa3" + bytes(range(256)) * 12000  # sieht aus wie WebM, ist erfunden; größer als zwei Stücke (je 1 MiB)
JPEG = b"\xff\xd8\xff\xe0" + b"0" * 300


def lade(name, pfad):
    lader = importlib.machinery.SourceFileLoader(name, pfad)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, lader))
    lader.exec_module(m)
    return m


class Attrappe(http.server.BaseHTTPRequestHandler):
    basis = ""
    deezer_kaputt = False
    anfragen = []
    stuecke = 0
    sperre_einmal = False  # nächstes Stück ab 1 MiB einmal mit 403 abweisen (abgelaufene Adresse)

    def log_message(self, *a):
        pass

    def antworte(self, daten, art="application/json", code=200, kopf=None):
        if isinstance(daten, (dict, list)):
            daten = json.dumps(daten).encode()
        self.send_response(code)
        self.send_header("Content-Type", art)
        self.send_header("Content-Length", str(len(daten)))
        for k, v in (kopf or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(daten)

    def bild(self, n):
        return f"{Attrappe.basis}/bild/{n}.jpg"

    def titel(self, i, name, kuenstler=("7", "Mira Sand"), album=("70", "Stille Wasser")):
        return {"id": i, "title": name, "duration": 184, "rank": 900000 - i, "isrc": f"DEXX2100000{i % 10}", "explicit_lyrics": False,
                "artist": {"id": kuenstler[0], "name": kuenstler[1], "picture_big": self.bild("k" + kuenstler[0])},
                "album": {"id": album[0], "title": album[1], "cover_big": self.bild("a" + album[0])}}

    def do_GET(self):
        u = urlsplit(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        Attrappe.anfragen.append(u.path)
        if u.path.startswith("/search") and Attrappe.deezer_kaputt:
            return self.antworte({"error": {"type": "Exception", "message": "Quota", "code": 4}})
        if u.path == "/search":
            if q.get("q") == "gibtsnicht":
                return self.antworte({"data": []})
            return self.antworte({"data": [self.titel(1, "Morgenlicht"), self.titel(2, "Abendrot"), self.titel(3, "Morgenlicht"),
                                           self.titel(4, "Fremdes Lied", ("8", "Ole Wind"), ("80", "Weit"))]})
        if u.path == "/search/artist":
            if q.get("q") == "gibtsnicht":
                return self.antworte({"data": []})
            return self.antworte({"data": [{"id": 9, "name": "Ganz Anders", "picture_big": self.bild("k9")},
                                           {"id": 7, "name": "Mira Sand", "picture_big": self.bild("k7"), "nb_album": 4, "nb_fan": 1200}]})
        if u.path == "/search/album":
            return self.antworte({"data": [{"id": 70, "title": "Stille Wasser", "cover_big": self.bild("a70"), "release_date": "2001-05-02",
                                            "artist": {"id": 7, "name": "Mira Sand"}, "record_type": "album"}]})
        if u.path == "/album/70":
            return self.antworte({"id": 70, "title": "Stille Wasser", "upc": "4000000000017", "label": "Leise Platten", "release_date": "2001-05-02",
                                  "cover_big": self.bild("a70"), "nb_tracks": 3, "duration": 552, "record_type": "album",
                                  "genres": {"data": [{"id": 1, "name": "Pop"}]}, "contributors": [{"id": 7, "name": "Mira Sand"}, {"id": 8, "name": "Ole Wind"}],
                                  "artist": {"id": 7, "name": "Mira Sand"},
                                  "tracks": {"data": [{"id": 1, "title": "Morgenlicht", "duration": 184, "artist": {"id": 7, "name": "Mira Sand"}},
                                                      {"id": 2, "title": "Abendrot", "duration": 184, "artist": {"id": 7, "name": "Mira Sand"}}]}})
        if u.path == "/album/70/tracks":
            return self.antworte({"data": [{"id": 1, "title": "Morgenlicht", "duration": 184, "artist": {"id": 7, "name": "Mira Sand"}},
                                           {"id": 2, "title": "Abendrot", "duration": 184, "artist": {"id": 7, "name": "Mira Sand"}},
                                           {"id": 5, "title": "Nachtluft", "duration": 184, "artist": {"id": 7, "name": "Mira Sand"}}]})
        if u.path == "/artist/7":
            return self.antworte({"id": 7, "name": "Mira Sand", "picture_big": self.bild("k7"), "nb_album": 3, "nb_fan": 1200})
        if u.path == "/artist/7/top":
            return self.antworte({"data": [self.titel(2, "Abendrot"), self.titel(1, "Morgenlicht")]})
        if u.path == "/artist/7/albums":
            return self.antworte({"data": [{"id": 70, "title": "Stille Wasser", "release_date": "2001-05-02", "record_type": "album", "cover_big": self.bild("a70")},
                                           {"id": 71, "title": "Neu", "release_date": "2024-01-01", "record_type": "single", "cover_big": self.bild("a71")},
                                           {"id": 72, "title": "Stille Wasser", "release_date": "2001-05-02", "record_type": "album"}]})
        if u.path == "/artist/7/related":
            return self.antworte({"data": [{"id": 8, "name": "Ole Wind", "picture_big": self.bild("k8")}]})
        if u.path == "/track/1":
            return self.antworte({"id": 1, "isrc": "DEXX21000001"})
        if u.path == "/ws/2/recording/":
            return self.antworte({"recordings": [{"id": REC, "title": "Morgenlicht", "score": 100, "length": 184000,
                                                  "artist-credit": [{"name": "Mira Sand", "artist": {"id": REL, "name": "Mira Sand"}}],
                                                  "releases": [{"id": REL, "title": "Stille Wasser", "date": "2001"}]}]})
        if u.path == "/ws/2/artist/":
            return self.antworte({"artists": [{"id": REL, "name": "Mira Sand", "score": 100}]})
        if u.path == "/ws/2/release/" and "barcode" in q.get("query", ""):
            return self.antworte({"releases": [{"id": REL}]})
        if u.path == f"/ws/2/release/{REL}":
            werk = {"relations": [{"type": "composer", "artist": {"name": "Ada Ton"}}, {"type": "lyricist", "artist": {"name": "Ben Wort"}}]}
            return self.antworte({"id": REL, "label-info": [{"label": {"name": "Leise Platten"}}],
                                  "media": [{"position": 1, "tracks": [{"position": 1, "recording": {"relations": [
                                      {"type": "producer", "artist": {"name": "Cem Regler"}}, {"type": "performance", "work": werk}]}}]}]})
        if u.path == "/ws/2/isrc/DEXX21000001":
            return self.antworte({"recordings": [{"id": REC}]})
        if u.path == f"/ws/2/recording/{REC}":
            return self.antworte({"relations": [{"type": "producer", "artist": {"name": "Cem Regler"}},
                                                {"type": "performance", "work": {"relations": [{"type": "writer", "artist": {"name": "Ada Ton"}}]}}],
                                  "releases": [{"date": "2003-01-01"}, {"date": "2001-05-02"}]})
        if u.path.startswith("/bild/"):
            return self.antworte(JPEG, "image/jpeg")
        if u.path.startswith("/ton/"):
            # Wie YouTube: nur mit passenden Kopfzeilen und nur begrenzte Stücke (Range mit Ende)
            r = (self.headers.get("Range") or "").split("=")[-1].split("-")
            if self.headers.get("X-Probe") != "ja" or len(r) != 2 or not r[1]:
                return self.antworte(b"verboten", "text/plain", 403)
            a, b = int(r[0]), min(int(r[1]), len(TON) - 1)
            if a >= 1024 * 1024 and Attrappe.sperre_einmal:
                Attrappe.sperre_einmal = False
                return self.antworte(b"abgelaufen", "text/plain", 403)
            Attrappe.stuecke += 1
            return self.antworte(TON[a:b + 1], "audio/webm", 206, {"Accept-Ranges": "bytes", "Content-Range": f"bytes {a}-{b}/{len(TON)}"})
        self.antworte({"error": "unbekannt"}, code=404)


YTDLP = r'''#!/usr/bin/env python3
# Attrappe für yt-dlp: Suche, Tonstrom und Laden mit erfundenen Antworten.
import json, os, sys
a = sys.argv[1:]
basis = os.environ["PROBE_BASIS"]
with open(os.environ["PROBE_YTLOG"], "a") as f:
    f.write(json.dumps(a) + "\n")
ziel = a[-1]
if "--flat-playlist" in a:
    q = ziel.split(":", 1)[1]
    if "OHNENETZ" in q:
        sys.stderr.write("ERROR: Unable to download API page: <urlopen error [Errno -3] Temporary failure in name resolution>\n")
        sys.exit(1)
    if q == "Ida Nebel - Verschollen":  # nur ein anderes, viel längeres Lied
        e = [{"id": "LANGLANG001", "title": "Ida Nebel - Verschollen (Extended)", "duration": 600, "channel": "Ida Nebel"}]
    elif q.startswith("Ida Nebel Verschollen") or q.startswith("Ida Nebel Umweg Weit"):
        e = []
    elif q == "Ida Nebel - Umweg (feat. Max Moor)":
        e = [{"id": "FALSCH00001", "title": "Ganz was anderes", "duration": 200, "channel": "Jemand"}]
    elif q == "Ida Nebel Umweg audio":
        e = [{"id": "UMWEGAUDIO1", "title": "Ida Nebel - Umweg (Audio)", "duration": 201, "channel": "Ida Nebel"}]
    elif q.startswith("Ida Nebel - Sperre") or q.startswith("Ida Nebel Sperre"):
        e = [{"id": "GESPERRT001", "title": "Sperre", "duration": 200, "channel": "Ida Nebel - Topic"},
             {"id": "ERSATZ00001", "title": "Ida Nebel - Sperre", "duration": 202, "channel": "Ida Nebel"}]
    elif q.startswith("Ida Nebel - Stau") or q.startswith("Ida Nebel Stau"):
        e = [{"id": "HAENGT00001", "title": "Stau", "duration": 200, "channel": "Ida Nebel - Topic"}]
    elif "Mira Sand" in q:
        e = [{"id": "LIVELIVELIV", "title": "Mira Sand - Morgenlicht (Live in Berlin)", "duration": 260, "channel": "Fans"},
             {"id": "TOPICTOPIC1", "title": "Morgenlicht", "duration": 185, "channel": "Mira Sand - Topic"},
             {"id": "COVERCOVER1", "title": "Morgenlicht Cover", "duration": 184, "channel": "Jemand"}]
    else:
        e = [{"id": "YTONLY00001", "title": "Kalle Klar - Hinterhof (Official Video)", "duration": 201, "channel": "KalleKlarVEVO"},
             {"id": "YTMIX000001", "title": "Kalle Klar Mix 2 Stunden", "duration": 7200, "channel": "Mixe"}]
    print(json.dumps({"entries": e}))
elif "--print" in a:
    o = a[a.index("-o") + 1].replace("%(ext)s", "webm")
    if ziel.endswith("GESPERRT001"):
        sys.stderr.write("ERROR: [youtube] GESPERRT001: Video unavailable. This video is not available in your country\n")
        sys.exit(1)
    if ziel.endswith("HAENGT00001"):
        import time
        sys.stdout.write("10 4000\n")
        sys.stdout.flush()
        time.sleep(30)
    sys.stdout.write("1000 4000\n4000 4000\n")
    with open(o, "wb") as f:
        f.write(open(os.environ["PROBE_TON"], "rb").read())
    print(o)
elif "-J" in a:
    v = ziel.split("v=")[1]
    print(json.dumps({"url": basis + "/ton/" + v, "http_headers": {"X-Probe": "ja"}, "ext": "webm"}))
else:
    sys.exit(1)
'''

KLANG = r'''#!/bin/sh
cat >/dev/null
echo '{"quelle": "netz", "zeilen": [[1.5, "Erste Zeile"], [4.0, "Zweite Zeile"]], "synchron": true}'
'''


class Probe(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="musik-katalog-")
        heim = cls.tmp + "/heim"
        os.makedirs(heim + "/Music")
        os.makedirs(heim + "/.config/orchard")
        os.makedirs(cls.tmp + "/lauf", mode=0o700)
        cls.srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Attrappe)
        threading.Thread(target=cls.srv.serve_forever, daemon=True).start()
        basis = f"http://127.0.0.1:{cls.srv.server_address[1]}"
        Attrappe.basis = basis
        for name, inhalt in (("yt-dlp", YTDLP), ("orchard-klang", KLANG)):
            with open(f"{cls.tmp}/{name}", "w") as f:
                f.write(inhalt)
            os.chmod(f"{cls.tmp}/{name}", 0o755)
        with open(cls.tmp + "/ton.webm", "wb") as f:
            f.write(TON)
        with open(heim + "/.config/orchard/einstellungen.json", "w") as f:
            json.dump({"musik": {"ordner": heim + "/Music", "platz": 1}}, f)
        os.environ.update(HOME=heim, XDG_CONFIG_HOME=heim + "/.config", XDG_STATE_HOME=heim + "/.local/state", XDG_DATA_HOME=heim + "/.local/share",
                          XDG_CACHE_HOME=heim + "/.cache", XDG_RUNTIME_DIR=cls.tmp + "/lauf", ORCHARD_LANG="de", ORCHARD_NETZ_TAKT="0",
                          ORCHARD_DEEZER_BASIS=basis, ORCHARD_MB_BASIS=basis, ORCHARD_CAA_BASIS=basis, ORCHARD_LB_BASIS=basis,
                          ORCHARD_YTDLP=cls.tmp + "/yt-dlp", ORCHARD_KLANG=cls.tmp + "/orchard-klang", PROBE_BASIS=basis,
                          PROBE_YTLOG=cls.tmp + "/yt.log", PROBE_TON=cls.tmp + "/ton.webm")
        cls.heim = heim
        cls.n = lade("orchard_musik_netz_probe", NETZ)
        cls.m = lade("orchard_musik_probe", WURZEL + "/bin/orchard-musik")

    @classmethod
    def tearDownClass(cls):
        cls.srv.shutdown()
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def netz(self, befehl, auftrag):
        p = subprocess.run([NETZ, befehl, "-"], input=json.dumps(auftrag), capture_output=True, text=True, timeout=30, env=os.environ)
        return [json.loads(z) for z in p.stdout.splitlines() if z.strip()]

    def setUp(self):
        Attrappe.deezer_kaputt = False

    # ----- Katalog -----

    def test_1_suche_liefert_lieder_kuenstler_alben_mit_cover(self):
        o = self.netz("katalog-suche", {"q": "mira sand"})[-1]["ergebnis"]
        self.assertEqual(o["katalog"], "Deezer")
        # doppelte Titel (gleicher Name, gleicher Künstler) nur einmal
        self.assertEqual([t["titel"] for t in o["titel"]], ["Morgenlicht", "Abendrot", "Fremdes Lied"])
        t = o["titel"][0]
        self.assertEqual((t["id"], t["kuenstler"], t["album"], t["album_id"], t["kuenstler_id"]), ("n:dz:1", "Mira Sand", "Stille Wasser", "na:dz:70", "nk:dz:7"))
        self.assertTrue(t["cover"].startswith("u:" + Attrappe.basis + "/bild/"))
        # Künstler: der passende zuerst, dann die aus den Titeln; „Ganz Anders“ passt nicht und es gibt genug andere
        self.assertEqual([k["name"] for k in o["kuenstler"]][:2], ["Mira Sand", "Ole Wind"])
        self.assertNotIn("Ganz Anders", [k["name"] for k in o["kuenstler"]])
        self.assertEqual(o["oben"]["art"], "kuenstler")
        self.assertEqual(o["alben"][0]["jahr"], 2001)

    def test_2_ohne_ersten_katalog_hilft_musicbrainz(self):
        Attrappe.deezer_kaputt = True
        o = self.netz("katalog-suche", {"q": "mira sand"})[-1]["ergebnis"]
        self.assertEqual(o["katalog"], "MusicBrainz")
        self.assertEqual(o["titel"][0]["id"], "n:mb:" + REC)
        self.assertEqual(o["titel"][0]["album_id"], "na:mb:" + REL)
        self.assertEqual(o["titel"][0]["cover"], f"u:{Attrappe.basis}/release/{REL}/front-500")
        self.assertEqual(o["kuenstler"][0]["name"], "Mira Sand")

    def test_3_kennt_der_katalog_nichts_kommt_youtube_als_liedangabe(self):
        o = self.netz("katalog-suche", {"q": "gibtsnicht"})[-1]["ergebnis"]
        self.assertEqual(len(o["titel"]), 1, o["titel"])  # der 2-Stunden-Mix ist kein Lied
        t = o["titel"][0]
        self.assertEqual((t["id"], t["kuenstler"], t["titel"]), ("n:yt:YTONLY00001", "Kalle Klar", "Hinterhof"))
        self.assertTrue(t["cover"].startswith("u:https://i.ytimg.com/vi/YTONLY00001/"))

    def test_4_album_mit_label_genre_und_allen_titeln(self):
        al = self.netz("katalog-album", {"id": "na:dz:70"})[-1]["ergebnis"]
        self.assertEqual((al["name"], al["label"], al["datum"], al["upc"], al["genres"]), ("Stille Wasser", "Leise Platten", "2001-05-02", "4000000000017", ["Pop"]))
        # nb_tracks > mitgelieferte Titel: die ganze Liste wird nachgeholt
        self.assertEqual([(t["nr"], t["titel"]) for t in al["titel"]], [(1, "Morgenlicht"), (2, "Abendrot"), (3, "Nachtluft")])
        self.assertTrue(all(t["album_id"] == "na:dz:70" and t["cover"] for t in al["titel"]))
        self.assertEqual(self.netz("katalog-album", {"id": "na:dz:../x"})[-1]["fehler"], "Album nicht gefunden.")

    def test_5_kuenstler_beliebt_alben_singles_aehnlich(self):
        k = self.netz("katalog-kuenstler", {"id": "nk:dz:7"})[-1]["ergebnis"]
        self.assertEqual([t["titel"] for t in k["beliebt"]], ["Abendrot", "Morgenlicht"])
        self.assertEqual([a["name"] for a in k["alben_liste"]], ["Stille Wasser"])  # doppelte Ausgabe nur einmal
        self.assertEqual([a["name"] for a in k["singles"]], ["Neu"])
        self.assertEqual([a["name"] for a in k["aehnlich"]], ["Ole Wind"])

    def test_6_angaben_songwriter_label_aus_musicbrainz(self):
        g = self.netz("angaben", {"art": "album", "upc": "4000000000017"})[-1]["ergebnis"]
        self.assertEqual(g["album"]["komponist"], ["Ada Ton"])
        self.assertEqual(g["album"]["texter"], ["Ben Wort"])
        self.assertEqual(g["album"]["produzent"], ["Cem Regler"])
        self.assertEqual(g["album"]["label"], ["Leise Platten"])
        self.assertEqual(g["titel"]["1"]["produzent"], ["Cem Regler"])
        t = self.netz("angaben", {"isrc": "DEXX21000001"})[-1]["ergebnis"]
        self.assertEqual((t["songwriter"], t["produzent"], t["erschienen"]), (["Ada Ton"], ["Cem Regler"], "2001-05-02"))
        self.assertEqual(self.netz("angaben", {"isrc": "kaputt; rm"})[-1]["ergebnis"], {})

    def test_7_youtube_passendes_video_statt_live_oder_cover(self):
        o = self.netz("yt-finden", {"kuenstler": "Mira Sand", "titel": "Morgenlicht", "dauer": 184})[-1]["ergebnis"]
        self.assertEqual(o["video"], "TOPICTOPIC1")
        s = self.netz("yt-strom", {"video": "TOPICTOPIC1"})[-1]["ergebnis"]
        self.assertEqual((s["url"], s["kopf"]), (Attrappe.basis + "/ton/TOPICTOPIC1", {"X-Probe": "ja"}))
        self.assertIn("fehler", self.netz("yt-strom", {"video": "--exec=boese"})[-1])

    def test_8_nur_bekannte_bildrechner(self):
        self.assertEqual(self.n.bild_adresse("https://cdn-images.dzcdn.net/images/cover/x/500x500.jpg"), "u:https://cdn-images.dzcdn.net/images/cover/x/500x500.jpg")
        self.assertEqual(self.n.bild_adresse("https://boese.example/bild.jpg"), "")
        self.assertEqual(self.n.bild_adresse("http://cdn-images.dzcdn.net/x.jpg"), "")
        self.assertEqual(self.n.bild_adresse("https://dzcdn.net.boese.example/x.jpg"), "")

    # ----- Dienst: Musik aus dem Netz wie eigene Titel -----

    def dienst(self):
        d = self.m.Dienst()
        d.quellen, d.radio = [], []
        return d

    def test_9_dienst_merkt_treffer_unsichtbar_bis_favorit(self):
        d = self.dienst()
        o = d.b_netzsuche({"q": "mira sand"})
        self.assertEqual(o["titel"][0]["id"], "n:dz:1")
        self.assertTrue(o["titel"][0]["spielbar"])
        # in der Tabelle, aber nicht in der Mediathek
        self.assertIsNotNone(d.m.eins("SELECT id FROM titel WHERE id='n:dz:1' AND quelle='netz'"))
        self.assertEqual(d.b_suche({"q": "morgenlicht"})["titel"], [])
        self.assertEqual(d.titel_von("alle", "name"), [])
        d.b_favorit({"id": "n:dz:1", "an": True})
        self.assertEqual([t["id"] for t in d.b_suche({"q": "morgenlicht"})["titel"]], ["n:dz:1"])
        self.assertEqual(d.b_netzsuche({"q": "mira sand"})["titel"][0]["favorit"], 1)
        # Album und Künstler aus dem Netz; Abspielen eines Albums nimmt dessen Titel
        al = d.b_album({"id": "na:dz:70"})
        self.assertEqual(al["anzahl"], 3)
        self.assertEqual(d.titel_von("album", "na:dz:70"), ["n:dz:1", "n:dz:2", "n:dz:5"])
        self.assertEqual(d.titel_von("kuenstler", "nk:dz:7"), ["n:dz:2", "n:dz:1"])
        self.assertEqual(d.b_netzsuche({"q": ""})["titel"], [])
        # abgeschaltet: nichts geht hinaus
        d.e = dict(d.e, netzSuche=False)
        self.assertTrue(d.b_netzsuche({"q": "mira sand"})["aus"])

    def test_w1_abspielen_ueber_weitergabe_mit_kopfzeilen(self):
        d = self.dienst()
        d.b_netzsuche({"q": "mira sand"})
        vorher = os.path.getsize(self.tmp + "/yt.log") if os.path.exists(self.tmp + "/yt.log") else 0
        url = d.adresse_fuer("n:dz:1")
        self.assertEqual(url, "orchard://n/n%3Adz%3A1")
        d.weitergabe()
        echt = d.echte_adresse(url)
        Attrappe.stuecke = 0
        r = urllib.request.urlopen(echt, timeout=15)
        self.assertEqual((r.status, r.headers["Content-Length"]), (200, str(len(TON))))
        self.assertEqual(r.read(), TON)
        self.assertEqual(Attrappe.stuecke, 3)  # in Stücken zu 1 MiB geholt
        r = urllib.request.urlopen(urllib.request.Request(echt, headers={"Range": "bytes=100-"}), timeout=15)
        self.assertEqual((r.status, r.headers["Content-Range"], r.read()), (206, f"bytes 100-{len(TON) - 1}/{len(TON)}", TON[100:]))
        r = urllib.request.urlopen(urllib.request.Request(echt, headers={"Range": "bytes=10-19"}), timeout=15)
        self.assertEqual(r.read(), TON[10:20])
        # Läuft die Adresse mitten im Lied ab, wird sie einmal neu aufgelöst und es geht nahtlos weiter
        Attrappe.sperre_einmal = True
        self.assertEqual(urllib.request.urlopen(echt, timeout=15).read(), TON)
        self.assertFalse(Attrappe.sperre_einmal)
        # Das Video wurde einmal gesucht und gemerkt
        self.assertEqual(d.m.eins("SELECT video FROM netz WHERE id='n:dz:1'")["video"], "TOPICTOPIC1")
        with open(self.tmp + "/yt.log") as f:
            f.seek(vorher)
            suchen = [z for z in f if "--flat-playlist" in z and "Morgenlicht" in z]
        self.assertEqual(len(suchen), 1)
        # Ohne Schlüssel nichts
        with self.assertRaises(Exception):
            urllib.request.urlopen(echt.replace(d.schluessel, "falsch"), timeout=5)

    def test_w2_liedtext_fuer_netz_ueber_lrclib_helfer(self):
        d = self.dienst()
        d.b_netzsuche({"q": "mira sand"})
        lt = d.b_liedtext({"id": "n:dz:2"})
        self.assertTrue(lt["synchron"])
        self.assertEqual(lt["zeilen"][0], {"t": 1.5, "text": "Erste Zeile"})
        # gemerkt: ein zweites Mal fragt nicht mehr
        self.assertIsNotNone(d.m.eins("SELECT daten FROM texte WHERE titel='n:dz:2'"))

    def test_w3_angaben_fuer_titel_und_album(self):
        d = self.dienst()
        d.b_netzsuche({"q": "mira sand"})
        g = d.b_angaben({"id": "n:dz:1"})
        self.assertEqual(g["songwriter"], ["Ada Ton"])
        self.assertIn("Ada Ton", d.m.eins("SELECT angaben FROM netz WHERE id='n:dz:1'")["angaben"])
        a = d.b_angaben({"art": "album", "id": "na:dz:70"})
        self.assertEqual(a["album"]["label"], ["Leise Platten"])

    def test_w4_laden_mit_angaben_cover_und_liedtext(self):
        if not shutil.which("ffmpeg"):
            self.skipTest("ffmpeg fehlt")
        d = self.dienst()
        d.b_netzsuche({"q": "mira sand"})
        d.m.tue("INSERT OR REPLACE INTO offline(titel, zustand, zeit) VALUES('n:dz:1', 'wartet', 1)")
        d.lade_titel("n:dz:1")
        o = d.m.eins("SELECT * FROM offline WHERE titel='n:dz:1'")
        self.assertEqual(o["zustand"], "da", o["fehler"])
        self.assertTrue(o["datei"].startswith(self.heim + "/Music/Orchard Offline/Aus dem Netz/Mira Sand/Stille Wasser/"), o["datei"])
        self.assertTrue(os.path.exists(o["datei"]))
        self.assertTrue(os.path.exists(os.path.splitext(o["datei"])[0] + ".lrc"))
        self.assertEqual(d.adresse_fuer("n:dz:1"), o["datei"])  # geladen: ohne Netz von der Platte
        self.assertFalse([x for x in os.listdir(os.path.dirname(o["datei"])) if "orchard-teil" in x or "orchard-neu" in x])

    def test_w5_alte_treffer_werden_aufgeraeumt(self):
        d = self.dienst()
        d.b_netzsuche({"q": "mira sand"})
        d.m.tue("UPDATE titel SET gesehen=1 WHERE quelle='netz'")
        d.b_favorit({"id": "n:dz:2", "an": True})
        d.schlange = ["n:dz:4"]
        d.netz_aufraeumen()
        ueber = {r["id"] for r in d.m.alle("SELECT id FROM titel WHERE quelle='netz'")}
        self.assertIn("n:dz:2", ueber)  # Favorit bleibt
        self.assertIn("n:dz:4", ueber)  # steht in der Warteschlange
        self.assertNotIn("n:dz:5", ueber)

    # ----- Herunterladen: nicht Gefundenes überspringen, Ersatz suchen, Netz ≠ nicht gefunden -----

    def ida(self, d, *titel):
        """Titel von „Ida Nebel“ wie aus dem Katalog in die Mediathek; alle 200 s lang."""
        zeilen = [{"id": f"n:dz:9{n}", "titel": t, "kuenstler": "Ida Nebel", "album": "Weit", "album_id": "na:dz:99", "dauer": 200}
                  for n, t in enumerate(titel)]
        d.netz_merken(zeilen)
        return [z["id"] for z in zeilen]

    def test_l1_ersatzsuche_ohne_feat_mit_audio_und_dauerabgleich(self):
        o = self.netz("yt-finden", {"kuenstler": "Ida Nebel", "titel": "Umweg (feat. Max Moor)", "dauer": 200})[-1]["ergebnis"]
        self.assertEqual(o["video"], "UMWEGAUDIO1")
        # nur ein viel längeres Lied: nicht genommen, sondern „fehlt“
        o = self.netz("yt-finden", {"kuenstler": "Ida Nebel", "titel": "Verschollen", "dauer": 200, "album": "Weit"})[-1]
        self.assertEqual(o.get("art"), "fehlt", o)
        # kein Netz ist etwas anderes als nicht gefunden
        o = self.netz("yt-finden", {"kuenstler": "OHNENETZ", "titel": "Egal", "dauer": 200})[-1]
        self.assertEqual(o.get("art"), "netz", o)
        self.assertEqual(self.n.ohne_zusatz("Lied (feat. X) [Live] - Remastered 2011"), "Lied")
        self.assertEqual(self.n.ohne_zusatz("Lied feat. Jemand"), "Lied")

    def test_l2_album_laeuft_durch_nicht_gefundenes_wird_uebersprungen(self):
        if not shutil.which("ffmpeg"):
            self.skipTest("ffmpeg fehlt")
        d = self.dienst()
        ids = self.ida(d, "Verschollen", "Umweg (feat. Max Moor)", "Sperre")
        for n, i in enumerate(ids):
            d.m.tue("INSERT OR REPLACE INTO offline(titel, zustand, zeit) VALUES(?, 'wartet', ?)", i, 100 + n)
        d.laden_weckruf.set()
        import time as zeit
        t0 = zeit.monotonic()
        d._lader_runde(warten=0)
        self.assertLess(zeit.monotonic() - t0, 25)  # keine Wartepausen zwischen den Versuchen
        z = {r["titel"]: r for r in d.m.alle("SELECT titel, zustand, fehler FROM offline")}
        self.assertEqual(z[ids[0]]["zustand"], "fehlt")
        self.assertIn("Passendes", json.loads(z[ids[0]]["fehler"])["fehler"])
        self.assertEqual(z[ids[1]]["zustand"], "da", z[ids[1]]["fehler"])
        # gesperrtes Video: das nächstbeste wurde genommen und das gesperrte gemerkt
        self.assertEqual(z[ids[2]]["zustand"], "da", z[ids[2]]["fehler"])
        n = d.m.eins("SELECT video, gesperrt FROM netz WHERE id=?", ids[2])
        self.assertEqual((n["video"], n["gesperrt"]), ("ERSATZ00001", "GESPERRT001"))
        # Sammelanzeige: Zahl und Liste mit Grund
        o = d.b_offline({})
        self.assertEqual(o["fehlt"], 1)
        self.assertEqual([(t["id"], t["titel"]) for t in o["fehlt_liste"]], [(ids[0], "Verschollen")])
        self.assertTrue(o["fehlt_liste"][0]["grund"])
        # „Fortsetzen“ holt nur echte Fehler zurück, nicht Nichtverfügbares
        d.b_laden_pause({"an": False})
        self.assertEqual(d.m.eins("SELECT zustand FROM offline WHERE titel=?", ids[0])["zustand"], "fehlt")
        # „Erneut suchen“ stellt ihn wieder an
        d.b_laden_erneut({"id": ids[0]})
        self.assertEqual(d.m.eins("SELECT zustand FROM offline WHERE titel=?", ids[0])["zustand"], "wartet")
        d.m.tue("UPDATE offline SET zustand='fehlt' WHERE titel=?", ids[0])
        # „Andere Quelle wählen“: alle Treffer zum Aussuchen, das gewählte wird geladen
        w = d.b_laden_auswahl({"id": ids[0]})
        self.assertEqual([k["video"] for k in w["kandidaten"]], ["LANGLANG001"])
        self.assertFalse(w["kandidaten"][0]["passt"])
        d.b_laden_quelle({"id": ids[0], "video": "LANGLANG001"})
        d._lader_runde(warten=0)
        self.assertEqual(d.m.eins("SELECT zustand FROM offline WHERE titel=?", ids[0])["zustand"], "da")
        with self.assertRaises(self.m.Fehler):
            d.b_laden_quelle({"id": ids[0], "video": "--exec=boese"})

    def test_l3_ohne_netz_wartet_der_titel_und_blockiert_nicht(self):
        d = self.dienst()
        d.netz_merken([{"id": "n:dz:81", "titel": "Egal", "kuenstler": "OHNENETZ", "album": "", "dauer": 200},
                       {"id": "n:dz:82", "titel": "Auch egal", "kuenstler": "OHNENETZ", "album": "", "dauer": 200}])
        for n, i in enumerate(("n:dz:81", "n:dz:82")):
            d.m.tue("INSERT OR REPLACE INTO offline(titel, zustand, zeit) VALUES(?, 'wartet', ?)", i, 200 + n)
        d.laden_weckruf.set()
        d._lader_runde(warten=0)
        z = {r["titel"]: r["zustand"] for r in d.m.alle("SELECT titel, zustand FROM offline WHERE titel LIKE 'n:dz:8%'")}
        self.assertEqual(z, {"n:dz:81": "wartet", "n:dz:82": "wartet"})  # später noch einmal, nicht „nicht verfügbar“
        self.assertEqual((d.versuche["n:dz:81"], d.versuche["n:dz:82"]), (1, 1))  # jeder einmal, dann Pause statt Dauerschleife
        self.assertTrue(d.laden_offen())  # der Dienst bleibt dafür wach

    def test_l4_haengendes_ytdlp_wird_abgebrochen(self):
        ziel = self.tmp + "/haengt"
        import time as zeit
        t0 = zeit.monotonic()
        with self.assertRaises(self.n.Fehler) as f:
            self.n.yt_laden("HAENGT00001", ziel, still=1.5)
        self.assertEqual(f.exception.art, "netz")
        self.assertLess(zeit.monotonic() - t0, 15)
        self.assertEqual(self.n.yt_fehlerart("ERROR: [youtube] x: Sign in to confirm you're not a bot"), "netz")
        self.assertEqual(self.n.yt_fehlerart("ERROR: [youtube] x: Private video"), "gesperrt")

    def test_l5_offline_antwort_und_mediathek_ohne_quellen(self):
        d = self.dienst()
        ids = self.ida(d, "Probe")
        d.m.tue("INSERT OR REPLACE INTO offline(titel, zustand, zeit, fehler) VALUES(?, 'fehlt', 1, '')", ids[0])
        o = d.b_offline({})
        # Die Antwort trägt den Zähler „fehler“ – die Offline-Seite erkennt sie an der Albenliste, nicht daran.
        self.assertIsInstance(o["alben"], list)
        self.assertIn("fehler", o)
        with open(WURZEL + "/orchard/apps/musik/Offline.qml") as f:
            self.assertIn("Array.isArray(o.alben)", f.read())
        # Titel aus dem Netz mit Herz oder in „Offline“: die Mediathek ist ohne eigene Quellen nicht leer
        self.assertGreaterEqual(d.netz_anzahl(), 1)
        d.b_offline_loesche({"art": "titel", "id": ids[0]})  # „Nicht mehr laden“
        self.assertIsNone(d.m.eins("SELECT 1 x FROM offline WHERE titel=?", ids[0]))

    def test_s3_zweimal_mischen_behaelt_die_reihenfolge(self):
        d = self.dienst()
        d.mpv_abgleich = lambda: None  # ohne mpv
        d.schlange, d.platz = [f"x{i}" for i in range(30)], 0
        d.mische(True)
        d.mische(True)
        d.mische(False)
        self.assertEqual(d.schlange, [f"x{i}" for i in range(30)])
        self.assertEqual(d.platz, 0)

    # ----- Abspielen: nicht Abspielbares überspringen, aber nicht endlos -----

    def test_s1_fehler_in_folge_halten_an(self):
        import asyncio
        d = self.dienst()
        ids = self.ida(d, "A", "B", "C", "D", "E", "F")
        befehle, meldungen = [], []

        async def ruf(b):
            befehle.append(b)
            return {}

        async def los():
            d.schleife = asyncio.get_running_loop()
            d.schleife_thread = __import__("threading").get_ident()
            d.mpv_ruf = ruf
            d.melde = lambda de, en, gut=False: meldungen.append(de)
            d.schlange, d.platz, d.wiederholen = list(ids), 0, "alle"
            d.eintraege = {n + 1: n for n in range(len(ids))}
            for n in range(3):
                d.mpv_ereignis({"event": "end-file", "reason": "error", "playlist_entry_id": n + 1})
            self.assertEqual(len(meldungen), 3)
            self.assertIn("„A“", meldungen[0])
            self.assertNotIn(["stop"], befehle)
            # ein Titel spielt wieder: der Zähler beginnt von vorn
            d.mpv_ereignis({"event": "playback-restart"})
            for n in range(3):
                d.mpv_ereignis({"event": "end-file", "reason": "error", "playlist_entry_id": n + 1})
            self.assertNotIn(["stop"], befehle)
            d.mpv_ereignis({"event": "end-file", "reason": "error", "playlist_entry_id": 4})
            await asyncio.sleep(0)
            self.assertIn(["stop"], befehle)
            self.assertIn("in Folge", meldungen[-1])
            self.assertFalse(d.laeuft)
        asyncio.run(los())

    def test_s2_ladewache_springt_nach_frist_weiter(self):
        import asyncio
        d = self.dienst()
        ids = self.ida(d, "A", "B")
        gespielt, meldungen = [], []

        async def ruf(b):
            return {}

        async def spiele(p, ab=0.0, pause=False):
            gespielt.append(p)

        async def los():
            d.schleife = asyncio.get_running_loop()
            d.schleife_thread = __import__("threading").get_ident()
            d.mpv_ruf, d.spiele_ab, d.mpv_schreiber = ruf, spiele, object()
            d.melde = lambda de, en, gut=False: meldungen.append(de)
            d.LADE_FRIST = d.LADE_FRIST_NETZ = 0.05
            d.schlange, d.platz = list(ids), 0
            d.eintraege = {1: 0}
            d.mpv_ereignis({"event": "start-file", "playlist_entry_id": 1})
            await asyncio.sleep(0.2)
            self.assertEqual(gespielt, [1])
            self.assertIn("zu lange", meldungen[-1])
            # Ton kam rechtzeitig: kein Sprung
            d.mpv_ereignis({"event": "start-file", "playlist_entry_id": 1})
            d.mpv_ereignis({"event": "playback-restart"})
            await asyncio.sleep(0.2)
            self.assertEqual(gespielt, [1])
        asyncio.run(los())


if __name__ == "__main__":
    r = unittest.main(exit=False, verbosity=1).result
    sys.exit(0 if r.wasSuccessful() else 1)
