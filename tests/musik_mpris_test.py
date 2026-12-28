#!/usr/bin/env python3
"""Tests für die eigene MPRIS-Schnittstelle „Musik“ (bin/orchard-musik-mpris) und was der Musikdienst dort meldet,
dazu Liedangaben und Cover in heruntergeladenen Dateien. Kein echter Sitzungsbus: ein kleiner Schein-Bus auf einem
Unix-Socket im Temp-Ordner beantwortet Anmeldung, Hello und RequestName und schickt dann selbst Aufrufe."""
import asyncio
import contextlib
import importlib.machinery
import importlib.util
import json
import os
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import time
import unittest

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Großzügige Fristen: tests/run.sh startet alle Tests parallel, unter Last dauert alles länger.
# Gewartet wird immer per Abfrage – fertig ist fertig, die Frist ist nur die Obergrenze.
FRIST = 20


def warte_bis(bedingung, frist=FRIST, schritt=0.05):
    ende = time.monotonic() + frist
    while time.monotonic() < ende:
        if bedingung():
            return True
        time.sleep(schritt)
    return bool(bedingung())


def lade(name, pfad):
    lader = importlib.machinery.SourceFileLoader(name, pfad)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, lader))
    lader.exec_module(m)
    return m


M = lade("orchard_musik_mpris_probe", WURZEL + "/bin/orchard-musik-mpris")


async def lies_nachricht(r):
    kopf = await r.readexactly(16)
    n_f, n_r = struct.unpack_from("<I", kopf, 12)[0], struct.unpack_from("<I", kopf, 4)[0]
    kopf += await r.readexactly(n_f + (-(16 + n_f) % 8))
    return M.zerlege(kopf, await r.readexactly(n_r))


class Kodierung(unittest.TestCase):
    def test_hin_und_zurueck(self):
        werte = ("Musik", {"a": ("s", "x"), "b": ("as", ["k1", "k2"]), "c": ("x", -5), "d": ("d", 0.5), "e": ("b", True),
                           "f": ("o", "/org/a"), "g": ("a{sv}", {"h": ("i", 7)})}, ["eins"], 2 ** 40)
        roh = M.nachricht(4, 9, {1: ("o", "/p"), 3: ("s", "Sig")}, "sa{sv}asx", werte)
        n_f = struct.unpack_from("<I", roh, 12)[0]
        laenge = 16 + n_f + (-(16 + n_f) % 8)
        art, flags, nummer, felder, aus = M.zerlege(roh[:laenge], roh[laenge:])
        self.assertEqual((art, nummer, felder[1], felder[3], felder[8]), (4, 9, "/p", "Sig", "sa{sv}asx"))
        self.assertEqual(aus[0], "Musik")
        self.assertEqual(aus[1]["b"], ("as", ["k1", "k2"]))
        self.assertEqual(aus[1]["g"], ("a{sv}", {"h": ("i", 7)}))
        self.assertEqual(aus[2:], [["eins"], 2 ** 40])

    def test_teile(self):
        self.assertEqual(M.teile("sa{sv}as(ii)x"), ["s", "a{sv}", "as", "(ii)", "x"])

    def test_fremde_byte_reihenfolge_wird_uebergangen(self):
        self.assertIsNone(M.zerlege(b"B" + b"\0" * 15, b""))


class ScheinBus(unittest.IsolatedAsyncioTestCase):
    """Die Schnittstelle meldet sich an, bekommt ihren Namen und beantwortet dann Aufrufe wie von der Leiste."""

    async def asyncSetUp(self):
        self.tmp = tempfile.mkdtemp()
        self.sock = self.tmp + "/bus"
        self.verbunden = asyncio.get_running_loop().create_future()
        self.namen = []

        async def kunde(r, w):
            z = await r.readuntil(b"\r\n")
            self.assertTrue(z.startswith(b"\0AUTH EXTERNAL "))
            w.write(b"OK 0123456789abcdef0123456789abcdef\r\n")
            self.assertEqual(await r.readuntil(b"\r\n"), b"BEGIN\r\n")
            for _ in range(2):  # Hello, RequestName
                art, _, nr, felder, werte = await lies_nachricht(r)
                self.namen.append((felder[3], werte))
                sig, aus = ("s", (":1.7",)) if felder[3] == "Hello" else ("u", (1,))
                w.write(M.nachricht(2, 100 + nr, {5: ("u", nr), 6: ("s", ":1.7")}, sig, aus))
            self.verbunden.set_result((r, w))

        self.server = await asyncio.start_unix_server(kunde, path=self.sock)
        os.environ["DBUS_SESSION_BUS_ADDRESS"] = "unix:path=" + self.sock + ",guid=00"
        self.befehle = []
        self.s = M.Schnittstelle(self.befehle.append, lambda: 42.0, lambda: self.befehle.append("heben"), name="Musik")
        self.assertTrue(await self.s.start(FRIST))
        self.r, self.w = await asyncio.wait_for(self.verbunden, FRIST)
        self.n = 0

    async def asyncTearDown(self):
        self.s.beenden()
        self.w.close()
        with contextlib.suppress(Exception):
            await asyncio.wait_for(self.w.wait_closed(), FRIST)
        self.server.close()
        with contextlib.suppress(Exception):
            await asyncio.wait_for(self.server.wait_closed(), FRIST)
        os.environ.pop("DBUS_SESSION_BUS_ADDRESS", None)
        shutil.rmtree(self.tmp, ignore_errors=True)

    async def ruf(self, schnitt, methode, sig="", werte=()):
        self.n += 1
        self.w.write(M.nachricht(1, self.n, {1: ("o", M.PFAD), 2: ("s", schnitt), 3: ("s", methode), 6: ("s", M.BUSNAME), 7: ("s", ":1.9")}, sig, werte))
        while True:
            art, _, _, felder, werte = await asyncio.wait_for(lies_nachricht(self.r), FRIST)
            if art in (2, 3) and felder.get(5) == self.n:
                return art, werte

    async def test_name_und_angaben(self):
        self.assertEqual(self.namen[1], ("RequestName", [M.BUSNAME, 4]))
        _, (v,) = await self.ruf(M.EIGENSCHAFTEN, "Get", "ss", (M.WURZEL, "Identity"))
        self.assertEqual(v, ("s", "Musik"))
        self.s.melde({"PlaybackStatus": "Playing", "CanSeek": True}, {"mpris:trackid": "/org/orchard/Musik/titel/t1", "xesam:title": "Nebel Kalo",
                                                                     "xesam:artist": ["Mira Sand"], "mpris:length": 184000000,
                                                                     "mpris:artUrl": "file:///tmp/c.jpg", "unbekannt": 1})
        # Erst das Signal PropertiesChanged, dann die Antwort auf GetAll
        art, _, _, felder, werte = await asyncio.wait_for(lies_nachricht(self.r), FRIST)
        self.assertEqual((art, felder[3], werte[0]), (4, "PropertiesChanged", M.SPIELER))
        self.assertEqual(werte[1]["Metadata"][1]["xesam:title"], ("s", "Nebel Kalo"))
        _, (alle,) = await self.ruf(M.EIGENSCHAFTEN, "GetAll", "s", (M.SPIELER,))
        meta = alle["Metadata"][1]
        self.assertEqual(alle["PlaybackStatus"], ("s", "Playing"))
        self.assertEqual(alle["Position"], ("x", 42000000))
        self.assertEqual(meta["xesam:artist"], ("as", ["Mira Sand"]))
        self.assertEqual(meta["mpris:artUrl"], ("s", "file:///tmp/c.jpg"))
        self.assertNotIn("unbekannt", meta)

    async def test_steuern(self):
        self.s.melde({"CanSeek": True}, {"mpris:trackid": "/org/orchard/Musik/titel/t1", "mpris:length": 100000000})
        await self.ruf(M.SPIELER, "PlayPause")
        await self.ruf(M.SPIELER, "Next")
        await self.ruf(M.SPIELER, "Seek", "x", (5000000,))
        await self.ruf(M.SPIELER, "SetPosition", "ox", ("/org/orchard/Musik/titel/t1", 10000000))
        await self.ruf(M.SPIELER, "SetPosition", "ox", ("/org/anderer/titel", 10000000))  # fremder Titel: nichts
        await self.ruf(M.EIGENSCHAFTEN, "Set", "ssv", (M.SPIELER, "Volume", ("d", 0.5)))
        await self.ruf(M.EIGENSCHAFTEN, "Set", "ssv", (M.SPIELER, "LoopStatus", ("s", "Track")))
        await self.ruf(M.WURZEL, "Raise")
        self.assertEqual(self.befehle, [{"b": "taste", "was": "umschalten"}, {"b": "taste", "was": "weiter"}, {"b": "springe", "s": 47.0},
                                        {"b": "springe", "s": 10.0}, {"b": "lautstaerke", "w": 50}, {"b": "modus", "wiederholen": "eins"}, "heben"])

    async def test_unbekanntes_gibt_fehler(self):
        art, werte = await self.ruf(M.SPIELER, "Explodiere")
        self.assertEqual(art, 3)
        art, (xml,) = await self.ruf("org.freedesktop.DBus.Introspectable", "Introspect")
        self.assertIn('interface name="org.mpris.MediaPlayer2.Player"', xml)

    async def test_ohne_bus_kein_absturz(self):
        os.environ["DBUS_SESSION_BUS_ADDRESS"] = "unix:path=" + self.tmp + "/gibtsnicht"
        s = M.Schnittstelle(lambda a: None, lambda: 0.0, lambda: None)
        self.assertFalse(await s.start(1))
        self.assertTrue(s.fehler)
        s.melde({"PlaybackStatus": "Playing"})  # ohne Verbindung: still, kein Fehler


class Dienst(unittest.TestCase):
    """Was der Musikdienst meldet: Angaben aus der Mediathek, Cover als Datei, nie die Weitergabe-Adresse."""

    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        heim = cls.tmp + "/heim"
        os.makedirs(heim + "/.config/orchard")
        os.environ.update(HOME=heim, XDG_CONFIG_HOME=heim + "/.config", XDG_STATE_HOME=heim + "/.local/state", XDG_DATA_HOME=heim + "/.local/share",
                          XDG_CACHE_HOME=heim + "/.cache", XDG_RUNTIME_DIR=cls.tmp + "/lauf", ORCHARD_LANG="de")
        cls.m = lade("orchard_musik_mpris_dienst", WURZEL + "/bin/orchard-musik")
        cls.d = cls.m.Dienst()

    @classmethod
    def tearDownClass(cls):
        cls.d.arbeit.shutdown(wait=True)
        cls.d.m.db.close()  # nur dieser Thread hat eine Verbindung (submit läuft hier sofort)
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def setUp(self):
        d = self.d
        d.m.tue("DELETE FROM titel")
        d.m.tue("DELETE FROM offline")
        sp = "INSERT INTO titel(id, quelle, sid, titel, kuenstler, album, dauer, cover, pfad) VALUES(?,?,?,?,?,?,?,?,?)"
        d.m.tue(sp, "n:dz:1", "netz", "", "Morgenlicht", "Mira Sand", "Stille Wasser", 184, "u:http://127.0.0.1:9/a.jpg", "")
        d.m.tue(sp, "q1:s7", "q1", "s7", "Abendrot", "Ole Wind", "Weit", 200, "s:q1:al7", "")
        d.schlange, d.platz, d.laeuft, d.laenge = ["n:dz:1", "q1:s7"], 0, True, 0
        self.gemeldet = []

        class Falsch:
            w = object()

            def melde(s, werte, meta=None):
                self.gemeldet.append((werte, meta))

        d._mpris = Falsch()
        d._mpris_cover = {}
        d.arbeit.submit = lambda f, *a: f(*a)  # sofort statt im Hintergrund
        d.aus_thread = lambda f, *a: f(*a)
        d.cover_datei = lambda cid, g: self.tmp + "/cover-" + str(len(cid)) + ".jpg"

    def test_angaben_aus_der_mediathek(self):
        d = self.d
        os.makedirs(self.tmp + "/Musik", exist_ok=True)
        datei = self.tmp + "/Musik/Mira Sand – Morgenlicht.opus"
        open(datei, "wb").close()
        d.m.tue("INSERT INTO offline(titel, datei, zustand) VALUES(?,?,'da')", "n:dz:1", datei)
        d.mpris_melden(d.aktuell())  # holt das Cover (hier sofort) …
        d.mpris_melden(d.aktuell())  # … und meldet es mit
        werte, meta = self.gemeldet[-1]
        self.assertEqual(werte["PlaybackStatus"], "Playing")
        self.assertTrue(werte["CanGoNext"] and werte["CanSeek"])
        self.assertEqual((meta["xesam:title"], meta["xesam:artist"], meta["xesam:album"]), ("Morgenlicht", ["Mira Sand"], "Stille Wasser"))
        self.assertEqual(meta["mpris:length"], 184000000)
        self.assertTrue(meta["mpris:artUrl"].startswith("file://" + self.tmp))
        self.assertEqual(meta["xesam:url"], "file://" + self.tmp + "/Musik/Mira%20Sand%20%E2%80%93%20Morgenlicht.opus")
        self.assertRegex(meta["mpris:trackid"], r"^/org/orchard/Musik/titel/t[0-9a-f]+$")

    def test_server_titel_ohne_adresse_mit_schluessel(self):
        d = self.d
        d.platz = 1
        d.laeuft = False
        d.mpris_melden(d.aktuell())
        werte, meta = self.gemeldet[-1]
        self.assertEqual(werte["PlaybackStatus"], "Paused")
        self.assertFalse(werte["CanGoNext"])
        self.assertNotIn("xesam:url", meta)  # Weitergabe (orchard://, 127.0.0.1 mit Schlüssel) geht nie hinaus
        self.assertNotIn(d.schluessel, json.dumps(meta))

    def test_nach_stopp_gestoppt(self):
        d = self.d
        d.laeuft, d.gestoppt = False, True
        try:
            d.mpris_melden(d.aktuell())
            self.assertEqual(self.gemeldet[-1][0]["PlaybackStatus"], "Stopped")
        finally:
            d.gestoppt = False

    def test_nichts_in_der_schlange(self):
        self.d.mpris_melden(None)
        werte, meta = self.gemeldet[-1]
        self.assertEqual((werte["PlaybackStatus"], meta), ("Stopped", {}))

    def test_mpv_mpris_nur_als_ersatz(self):
        with open(WURZEL + "/bin/orchard-musik", encoding="utf-8") as f:
            quelle = f.read()
        self.assertIn('if not await self.mpris_an() and os.path.exists("/usr/lib/mpv-mpris/mpris.so")', quelle)

    def test_liedtexte_aus_dem_netz_als_vorgabe(self):
        self.assertTrue(self.m.VORGABEN["liedtextNetz"])
        with open(WURZEL + "/orchard/standard.json", encoding="utf-8") as f:
            std = json.load(f)
        self.assertTrue(std["musik"]["liedtextNetz"])


@unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "ffmpeg fehlt")
class Beschriften(unittest.TestCase):
    """Heruntergeladene Datei bekommt Titel, Künstler und Cover – ohne den Ton umzurechnen."""

    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        cls.m = Dienst.m if hasattr(Dienst, "m") else lade("orchard_musik_mpris_b", WURZEL + "/bin/orchard-musik")
        cls.cover = cls.tmp + "/cover.jpg"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "color=c=orange:s=300x300", "-frames:v", "1", cls.cover], check=True)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def probe(self, endung, codec):
        roh = self.tmp + "/roh" + endung
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "sine=f=440:d=1", "-c:a", codec, roh], check=True)
        ziel = self.tmp + "/fertig" + endung
        self.assertTrue(self.m.beschriften(roh, ziel, {"title": "Morgenlicht", "artist": "Mira Sand", "album": "Stille Wasser"}, self.cover))
        _, tags, bild = self.m.ffprobe(ziel)
        self.assertEqual((tags.get("title"), tags.get("artist")), ("Morgenlicht", "Mira Sand"))
        o = json.loads(subprocess.run(["ffprobe", "-v", "quiet", "-print_format", "json", "-show_streams", ziel], capture_output=True, text=True).stdout)
        ton = [s for s in o["streams"] if s["codec_type"] == "audio"]
        self.assertEqual(ton[0]["codec_name"], {"aac": "aac", "libopus": "opus", "libmp3lame": "mp3"}[codec])  # nicht umgerechnet
        return tags, bild

    def test_m4a_mit_bild(self):
        _, bild = self.probe(".m4a", "aac")
        self.assertTrue(bild)

    def test_opus_mit_bildblock(self):
        tags, bild = self.probe(".opus", "libopus")
        self.assertTrue(bild or "metadata_block_picture" in tags)

    def test_bild_block(self):
        import base64
        roh = base64.b64decode(self.m.bild_block(self.cover))
        self.assertEqual(struct.unpack(">I", roh[:4])[0], 3)
        self.assertIn(b"image/jpeg", roh[:40])


@unittest.skipUnless(os.path.isdir("/proc/self") and shutil.which("setpriv"), "nur unter Linux mit setpriv")
class Prozesse(unittest.TestCase):
    """Nie Musik ohne Dienst: mpv endet mit dem Dienst, übrig gebliebene mpv räumen Dienst und `stopp` ab."""

    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        alt = os.environ.get("XDG_RUNTIME_DIR")
        os.environ["XDG_RUNTIME_DIR"] = cls.tmp + "/lauf"
        try:
            cls.m = lade("orchard_musik_prozesse", WURZEL + "/bin/orchard-musik")
        finally:
            if alt is None:
                os.environ.pop("XDG_RUNTIME_DIR", None)
            else:
                os.environ["XDG_RUNTIME_DIR"] = alt
        os.makedirs(cls.m.LAUFZEIT, mode=0o700)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def schein_mpv(self, *vorne):
        # Ein „mpv“, dessen Befehlszeile den mpv-Sockel enthält (daran erkennt der Dienst seins).
        p = subprocess.Popen([*vorne, sys.executable, "-c", "import time; time.sleep(60)", "--input-ipc-server=" + self.m.MPV_SOCKEL])
        # Unter Last steht in /proc/<pid>/cmdline kurz noch die Zeile des Elternprozesses (vor exec): warten, bis der Sockel drinsteht.
        ende = time.monotonic() + FRIST
        while time.monotonic() < ende:
            try:
                with open(f"/proc/{p.pid}/cmdline", "rb") as f:
                    if self.m.MPV_SOCKEL.encode() in f.read():
                        break
            except OSError:
                break  # kein /proc (macOS): nichts zu warten
            time.sleep(0.05)
        return p

    def weg(self, p, frist=FRIST):
        try:
            p.wait(frist)
            return True
        except subprocess.TimeoutExpired:
            p.kill()
            p.wait()
            return False

    def test_waise_wird_beendet(self):
        p = self.schein_mpv()
        self.addCleanup(self.weg, p, 0)
        self.m.pid_merken("mpv", p.pid)
        self.assertTrue(self.m.waisen_beenden())
        self.assertTrue(self.weg(p))
        self.assertFalse(self.m.waisen_beenden())  # nichts mehr da

    def test_fremder_prozess_bleibt(self):
        p = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"])
        try:
            self.m.pid_merken("mpv", p.pid)  # Nummer passt, Befehlszeile nicht: nie fremde Prozesse beenden
            self.assertFalse(self.m.waisen_beenden())
            self.assertIsNone(p.poll())
        finally:
            p.kill()
            p.wait()

    def test_stopp_ohne_dienst_raeumt_ab(self):
        p = self.schein_mpv()
        self.addCleanup(self.weg, p, 0)
        self.m.pid_merken("mpv", p.pid)
        self.assertEqual(self.m.stopp(frist=0.2), 0)
        self.assertTrue(self.weg(p))

    def test_mpv_endet_mit_dem_dienst(self):
        befehl = self.m.mit_dienst_enden(["sleep", "60"])
        self.assertEqual(befehl[1:4], ["--pdeathsig", "TERM", "--"])
        # Eltern-Prozess startet das Kind und stirbt hart (wie ein abgestürzter Dienst). Vorher wartet er, bis setpriv
        # das Signal gesetzt und „sleep“ gestartet hat – sonst misst der Test unter Last nur, wer schneller war.
        eltern_code = (
            "import os, subprocess, sys, time\n"
            "p = subprocess.Popen(sys.argv[2:])\n"
            "print(p.pid, flush=True)\n"
            "ende = time.monotonic() + float(sys.argv[1])\n"
            "while time.monotonic() < ende:\n"
            "    try:\n"
            "        if open('/proc/%d/cmdline' % p.pid, 'rb').read().split(b'\\0')[0].endswith(b'sleep'): break\n"
            "    except OSError: break\n"
            "    time.sleep(0.02)\n"
            "os._exit(0)\n")
        eltern = subprocess.run([sys.executable, "-c", eltern_code, str(FRIST), *befehl], capture_output=True, text=True, timeout=FRIST * 2)
        pid = int(eltern.stdout.strip())

        def fort():
            try:
                with open(f"/proc/{pid}/stat") as f:
                    return f.read().rsplit(")", 1)[1].split()[0] == "Z"
            except OSError:
                return True  # schon abgeräumt

        if not warte_bis(fort):
            with contextlib.suppress(OSError):
                os.kill(pid, 9)
            self.fail("Kind lebt nach dem Ende des Dienstes weiter")


class LangeBefehle(unittest.TestCase):
    """„Abspielen“/„Liste anlegen“ mit Tausenden Titeln: ein Befehl über 64 KB darf die Verbindung nicht kappen."""

    def test_befehl_ueber_64_kb(self):
        tmp = tempfile.mkdtemp(dir="/tmp")  # kurzer Pfad: Unix-Sockel vertragen nur ~100 Zeichen
        heim = tmp + "/h"
        os.makedirs(heim + "/.config/orchard")
        umg = dict(os.environ, HOME=heim, XDG_CONFIG_HOME=heim + "/.config", XDG_STATE_HOME=heim + "/.local/state",
                   XDG_DATA_HOME=heim + "/.local/share", XDG_CACHE_HOME=heim + "/.cache", XDG_RUNTIME_DIR=tmp + "/l", ORCHARD_LANG="de")
        os.makedirs(tmp + "/l", mode=0o700)
        prog = WURZEL + "/bin/orchard-musik"
        sockel = tmp + "/l/orchard-musik/dienst.sock"
        # Dienst selbst starten und per Abfrage auf seinen Sockel warten: „befehl“ wartet nur 5 s, unter Last zu knapp.
        dienst = subprocess.Popen([sys.executable, prog, "dienst"], env=umg, stdin=subprocess.DEVNULL,
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

        def bereit():
            with contextlib.suppress(OSError), socket.socket(socket.AF_UNIX) as s:
                s.settimeout(1)
                s.connect(sockel)
                return True
            return False

        try:
            self.assertTrue(warte_bis(bereit, FRIST * 2), "Dienst startet nicht")
            ids = ["lokal:%020x" % i for i in range(4000)]  # gut 100 KB
            p = subprocess.run([sys.executable, prog, "befehl", json.dumps({"b": "liste_neu", "name": "Riesig", "titel": ids})],
                               env=umg, capture_output=True, text=True, timeout=FRIST * 3)
            self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
            self.assertTrue(json.loads(p.stdout)["ok"])
        finally:
            with contextlib.suppress(subprocess.TimeoutExpired):
                subprocess.run([sys.executable, prog, "stopp"], env=umg, capture_output=True, timeout=FRIST * 2)
            try:
                dienst.wait(FRIST)
            except subprocess.TimeoutExpired:  # nie einen Dienst übrig lassen
                dienst.kill()
                dienst.wait()
            shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    unittest.main(verbosity=1)
