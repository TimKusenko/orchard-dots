"""Prüft den Health-Bridge-Empfänger von bin/orchard-alltag: echter Dienst auf 127.0.0.1 mit eigenem Zertifikat, Lieferungen
im Format der App „A Health Bridge“ (erfundene Messwerte), Token, Doppelte, Tageswerte, Grenzen, Zertifikat, QR, Ein/Aus.
orchard-geheim ist eine Attrappe; systemd wird nicht angefasst (ORCHARD_HB_KEIN_SYSTEMD)."""
import datetime as dt
import gzip
import http.client
import importlib.machinery
import importlib.util
import json
import os
import shutil
import socket
import ssl
import stat
import subprocess
import tempfile
import time
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-alltag")
GEHEIM = r'''#!/bin/sh
d="$HOME/geheim"; mkdir -p "$d"
case "$1" in
  setze) cat >"$d/$2" ;;
  lies) [ -f "$d/$2" ] && cat "$d/$2" ;;
  da) [ -f "$d/$2" ] ;;
  loesche) rm -f "$d/$2" ;;
esac
'''


def lade_modul():
    lader = importlib.machinery.SourceFileLoader("orchard_alltag_hb", HELFER)
    spec = importlib.util.spec_from_loader("orchard_alltag_hb", lader)
    m = importlib.util.module_from_spec(spec)
    lader.exec_module(m)
    return m


def lies(p):
    with open(p) as f:
        return f.read().strip()


def halt(p):
    if p.poll() is None:
        p.kill()
    p.wait()
    for f in (p.stdout, p.stderr):
        f.close()


def epoch(tag, h, m=0):
    return int(dt.datetime.combine(tag, dt.time(h, m)).astimezone().timestamp())


@unittest.skipUnless(shutil.which("openssl"), "openssl fehlt")
class Empfaenger(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="alltag-hb-")
        cls.heim = os.path.join(cls.tmp, "heim")
        os.makedirs(cls.heim + "/bin")
        p = os.path.join(cls.heim, "bin", "orchard-geheim")
        with open(p, "w") as f:
            f.write(GEHEIM)
        os.chmod(p, 0o755)
        cls.env = dict(os.environ, HOME=cls.heim, XDG_DATA_HOME=cls.heim + "/.local/share", XDG_CONFIG_HOME=cls.heim + "/.config",
                       XDG_RUNTIME_DIR=cls.heim + "/lauf", ORCHARD_LANG="de", ORCHARD_HB_KEIN_SYSTEMD="1", ORCHARD_HB_BIND="127.0.0.1",
                       ORCHARD_HB_LEERLAUF="4", PATH=cls.heim + "/bin:" + os.environ.get("PATH", "/usr/bin:/bin"))
        cls.daten = os.path.join(cls.heim, ".local/share/orchard/alltag")
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            cls.port = s.getsockname()[1]
        cls.dienst = cls.starte()
        cls.token = lies(os.path.join(cls.heim, "geheim", "alltag-healthbridge"))
        cls.ctx = ssl.create_default_context(cafile=os.path.join(cls.daten, "healthbridge", "ca.crt"))

    @classmethod
    def starte(cls):
        p = subprocess.Popen([HELFER, "hb_dienst", "-"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=cls.env, text=True)
        p.stdin.write(json.dumps({"port": cls.port}))
        p.stdin.close()
        zeile = p.stdout.readline()
        assert '"laeuft":true' in zeile, zeile + p.stderr.read()
        return p

    @classmethod
    def tearDownClass(cls):
        halt(cls.dienst)
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def setUp(self):
        if self.dienst.poll() is not None:  # nach der Leerlauf-Probe neu starten
            halt(self.dienst)
            type(self).dienst = self.starte()

    def ruf(self, befehl, auftrag=None):
        p = subprocess.run([HELFER, befehl, "-"], input=json.dumps(auftrag or {}), capture_output=True, text=True, env=self.env, timeout=60)
        zeilen = [json.loads(z) for z in p.stdout.splitlines() if z.strip()]
        self.assertTrue(zeilen, p.stderr)
        return zeilen[-1]

    def anfrage(self, methode, pfad, koerper=None, token=True, kopf=None):
        c = http.client.HTTPSConnection("127.0.0.1", self.port, context=self.ctx, timeout=10)
        k = {"Content-Type": "application/json"}
        if token:
            k["X-Ingest-Token"] = self.token if token is True else token
        k.update(kopf or {})
        roh = koerper if isinstance(koerper, bytes) or koerper is None else json.dumps(koerper).encode()
        c.request(methode, pfad, body=roh, headers=k)
        a = c.getresponse()
        daten = a.read()
        c.close()
        try:
            return a.status, json.loads(daten)
        except ValueError:
            return a.status, daten

    def lieferung(self, batch, proben, geraet="iphone-ABCDEF"):
        return {"batch_id": batch, "device_id": geraet, "user_id": "orchard", "sent_at": int(time.time()), "samples": proben}

    def tage(self, n=3):
        return {t["datum"]: t for t in self.ruf("gesundheit", {"tage": n})["tage"]}

    def test_1_erreichbar_und_zertifikat_passt(self):
        # Das Zertifikat wird gegen die eigene Stelle geprüft (Name 127.0.0.1 im SAN) – so wie das iPhone es tut.
        self.assertEqual(self.anfrage("GET", "/healthz", token=False)[0], 200)
        self.assertEqual(self.anfrage("GET", "/ping", token=False)[0], 401)
        self.assertEqual(self.anfrage("GET", "/ping")[0], 200)
        self.assertEqual(self.anfrage("GET", "/ping", token=False, kopf={"Authorization": "Bearer " + self.token})[0], 200)
        st, seite = self.anfrage("GET", "/", token=False)
        self.assertEqual(st, 200)
        self.assertIn(b"/orchard-ca.crt", seite)
        st, ca = self.anfrage("GET", "/orchard-ca.crt", token=False)
        self.assertIn(b"BEGIN CERTIFICATE", ca)
        self.assertEqual(self.anfrage("GET", "/gibtsnicht", token=False)[0], 404)
        # iOS verlangt: höchstens 825 Tage, serverAuth, Name im SAN
        text = subprocess.run(["openssl", "x509", "-in", os.path.join(self.daten, "healthbridge", "server.crt"), "-noout", "-text", "-enddate"],
                              capture_output=True, text=True).stdout
        self.assertIn("TLS Web Server Authentication", text)
        self.assertIn("IP Address:127.0.0.1", text)
        ende = dt.datetime.strptime(text.strip().splitlines()[-1].split("=", 1)[1].replace("  ", " "), "%b %d %H:%M:%S %Y %Z")
        self.assertLess((ende - dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)).days, 825)
        for n in ("ca.key", "server.key", "ca.crt", "server.crt"):
            self.assertEqual(stat.S_IMODE(os.stat(os.path.join(self.daten, "healthbridge", n)).st_mode), 0o600, n)
        self.assertEqual(stat.S_IMODE(os.stat(os.path.join(self.daten, "healthbridge")).st_mode), 0o700)

    def test_2_lieferung_wird_zu_tageswerten(self):
        heute = dt.date.today()
        gestern = heute - dt.timedelta(days=1)
        proben = [
            # Schritte von Telefon und Uhr: je Gerät summiert, der größere zählt (nichts doppelt)
            {"sample_id": "s-0000001", "kind": "quantity", "type": "step_count", "ts": epoch(heute, 8), "value": 3000, "unit": "count", "source": "Telefon", "device": "Telefon"},
            {"sample_id": "s-0000002", "kind": "quantity", "type": "step_count", "ts": epoch(heute, 9), "value": 1500, "unit": "count", "source": "Telefon", "device": "Telefon"},
            {"sample_id": "s-0000003", "kind": "quantity", "type": "HKQuantityTypeIdentifierStepCount", "ts": epoch(heute, 9), "value": 4000, "unit": "count", "source": "Uhr", "device": "Uhr"},
            {"sample_id": "s-0000004", "kind": "quantity", "type": "heart_rate", "ts": epoch(heute, 7), "value": 60, "unit": "count/min", "source": "Uhr"},
            {"sample_id": "s-0000005", "kind": "quantity", "type": "heart_rate", "ts": epoch(heute, 12), "value": 100, "unit": "count/min", "source": "Uhr"},
            {"sample_id": "s-0000006", "kind": "quantity", "type": "resting_heart_rate", "ts": epoch(heute, 6), "value": 52, "unit": "count/min", "source": "Uhr"},
            {"sample_id": "s-0000007", "kind": "quantity", "type": "body_mass", "ts": epoch(heute, 7) * 1000, "value": 165, "unit": "lb", "source": "Waage"},
            {"sample_id": "s-0000008", "kind": "quantity", "type": "distance_walking_running", "ts": epoch(heute, 9), "value": 2.5, "unit": "km", "source": "Telefon"},
            {"sample_id": "s-0000009", "kind": "quantity", "type": "active_energy_burned", "ts": epoch(heute, 9), "value": 418.4, "unit": "kJ", "source": "Uhr"},
            # Schlaf über Mitternacht: zählt zum Tag des Aufwachens; „inBed“/„awake“ zählen nicht
            {"sample_id": "c-0000001", "kind": "category", "type": "sleep_stage", "start_ts": epoch(gestern, 23), "end_ts": epoch(heute, 2), "category": "asleepCore", "source": "Uhr"},
            {"sample_id": "c-0000002", "kind": "category", "type": "sleep_stage", "start_ts": epoch(heute, 2), "end_ts": epoch(heute, 3), "category": "asleepDeep", "source": "Uhr"},
            {"sample_id": "c-0000003", "kind": "category", "type": "sleep_stage", "start_ts": epoch(heute, 3), "end_ts": epoch(heute, 4), "category": "awake", "source": "Uhr"},
            {"sample_id": "c-0000004", "kind": "category", "type": "sleep_stage", "start_ts": epoch(gestern, 22), "end_ts": epoch(heute, 6), "category": "inBed", "source": "Uhr"},
            # Unbekanntes und Kaputtes wird übersprungen, nicht gespeichert
            {"sample_id": "x-0000001", "kind": "quantity", "type": "glucose", "ts": epoch(heute, 9), "value": 5.4, "unit": "mmol/L", "source": "x"},
            {"sample_id": "kurz", "kind": "quantity", "type": "step_count", "ts": epoch(heute, 9), "value": 10, "unit": "count", "source": "x"},
            {"sample_id": "x-0000002", "kind": "quantity", "type": "step_count", "ts": "gestern", "value": 10, "unit": "count", "source": "x"},
            {"sample_id": "x-0000003", "kind": "quantity", "type": "distance_walking_running", "ts": epoch(heute, 9), "value": 3, "unit": "Lichtjahr", "source": "x"},
            "Unsinn"]
        st, o = self.anfrage("POST", "/ingest", self.lieferung("b-1", proben))
        self.assertEqual(st, 200, o)
        self.assertEqual(o, {"ok": True, "duplicate_batch": False, "inserted": 11, "skipped": 7})
        t = self.tage()[heute.isoformat()]
        self.assertEqual(t["schritte"], 4500)
        self.assertEqual(t["puls"], 80.0)
        self.assertEqual(t["pulsMin"], 60)
        self.assertEqual(t["ruhepuls"], 52.0)
        self.assertAlmostEqual(t["gewicht"], 74.84, places=2)
        self.assertEqual(t["distanz"], 2500.0)
        self.assertAlmostEqual(t["energie"], 100.0, places=0)
        self.assertEqual(t["schlaf"], 240)
        # dieselbe Lieferung noch einmal: nichts doppelt
        st, o = self.anfrage("POST", "/ingest", self.lieferung("b-1", proben))
        self.assertEqual(o["duplicate_batch"], True)
        # neue Lieferung mit teils bekannten Proben: nur Neues zählt, Tageswerte bleiben richtig
        st, o = self.anfrage("POST", "/ingest", self.lieferung("b-2", proben[:2] + [
            {"sample_id": "s-0000010", "kind": "quantity", "type": "step_count", "ts": epoch(heute, 18), "value": 2000, "unit": "count", "source": "Telefon", "device": "Telefon"}]))
        self.assertEqual((o["inserted"], o["skipped"]), (1, 2))
        self.assertEqual(self.tage()[heute.isoformat()]["schritte"], 6500)
        q = {x["id"]: x for x in self.ruf("quellen")["quellen"]}
        self.assertEqual(q["healthbridge"]["name"], "Health Bridge")
        self.assertGreaterEqual(q["healthbridge"]["import"]["tage"], 1)
        s = self.ruf("hb_status")
        self.assertGreaterEqual(s["proben"], 12)
        self.assertEqual(s["geraete"][0]["id"], "iphone-ABCDEF")
        self.assertGreater(s["zuletzt"], 0)
        self.assertTrue(s["tokenDa"])
        db = os.path.join(self.daten, "gesundheit.db")
        self.assertEqual(stat.S_IMODE(os.stat(db).st_mode), 0o600)

    def test_3_abweisen(self):
        self.assertEqual(self.anfrage("POST", "/ingest", self.lieferung("b-x", []), token="falsch")[0], 401)
        self.assertEqual(self.anfrage("POST", "/ingest", self.lieferung("b-x", []), token=False)[0], 401)
        self.assertEqual(self.anfrage("POST", "/ingest", b"{kaputt")[0], 422)
        self.assertEqual(self.anfrage("POST", "/ingest", {"batch_id": "b", "device_id": "ip", "samples": []})[0], 422)
        self.assertEqual(self.anfrage("POST", "/ingest", {"device_id": "iphone-1", "samples": []})[0], 422)
        self.assertEqual(self.anfrage("POST", "/ingest", b"x", kopf={"Content-Length": str(60 << 20)})[0], 413)
        self.assertEqual(self.anfrage("POST", "/anderswo", {})[0], 404)
        # gzip-gepackt geht auch
        roh = gzip.compress(json.dumps(self.lieferung("b-gz", [{"sample_id": "g-0000001", "kind": "quantity", "type": "step_count",
                                                                   "ts": int(time.time()) - 60, "value": 1, "unit": "count", "source": "x"}])).encode())
        st, o = self.anfrage("POST", "/ingest", roh, kopf={"Content-Encoding": "gzip"})
        self.assertEqual((st, o.get("inserted")), (200, 1))
        # ohne TLS: kein Klartext
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=5)
        with self.assertRaises((http.client.HTTPException, OSError)):
            c.request("GET", "/healthz")
            c.getresponse().read()
        c.close()

    def test_4_heimnetz(self):
        m = lade_modul()
        for gut in ("127.0.0.1", "10.1.2.3", "172.16.5.4", "169.254.1.1", "100.100.1.1", "fe80::1", "fd00::5", "::ffff:10.9.8.7"):
            self.assertTrue(m.hb_heimnetz(gut), gut)
        for boese in ("8.8.8.8", "1.1.1.1", "2a00:1450::1", "::ffff:8.8.8.8", "quatsch", ""):
            self.assertFalse(m.hb_heimnetz(boese), boese)

    def test_5_qr_und_schalter(self):
        o = self.ruf("hb_qr", {"adresse": "127.0.0.1", "mitToken": True})
        self.assertTrue(o["ok"], o)
        self.assertEqual(o["zertAdresse"], "https://127.0.0.1:8743/")
        self.assertTrue(o["konfig"].startswith("ahb://configure?host=127.0.0.1%3A8743&scheme=https&token="))
        self.assertIn("user=orchard", o["konfig"])
        if shutil.which("qrencode"):
            self.assertTrue(o["appBild"].endswith(".svg"))
            self.assertEqual(stat.S_IMODE(os.stat(o["appBild"]).st_mode), 0o600)
        else:
            self.assertEqual(o["appBild"], "")
        ohne = self.ruf("hb_qr", {"adresse": "127.0.0.1"})
        self.assertEqual((ohne["token"], ohne["konfig"]), ("", ""))
        self.assertIn("fehler", self.ruf("hb_qr", {"adresse": "8.8.8.8"}))
        self.ruf("hb_qr", {"weg": True})
        self.assertFalse(os.path.exists(os.path.join(self.heim, "lauf", "orchard", "alltag-hb-app.svg")))
        an = self.ruf("hb_schalte", {"an": True})
        self.assertEqual((an["an"], an["systemd"], an["port"]), (True, False, 8743))
        dropin = os.path.join(self.heim, ".config/systemd/user/orchard-healthbridge.socket.d/port.conf")
        with open(dropin) as f:
            self.assertIn("ListenStream=8743", f.read())
        self.assertTrue(self.ruf("hb_status")["an"])
        self.assertFalse(self.ruf("hb_schalte", {"an": False})["an"])
        self.assertFalse(self.ruf("hb_status")["an"])

    def test_6_neuer_token_sperrt_alten(self):
        alt = self.token
        self.ruf("hb_token_neu")
        neu = lies(os.path.join(self.heim, "geheim", "alltag-healthbridge"))
        self.assertNotEqual(alt, neu)
        # der laufende Dienst kennt noch den alten (in echt beendet systemd ihn); neu gestartet gilt nur der neue
        halt(self.dienst)
        type(self).dienst = self.starte()
        self.assertEqual(self.anfrage("GET", "/ping")[0], 401)
        type(self).token = neu
        self.assertEqual(self.anfrage("GET", "/ping")[0], 200)

    def test_7_quelle_loeschen_und_leerlauf(self):
        self.anfrage("POST", "/ingest", self.lieferung("b-l", [{"sample_id": "l-0000001", "kind": "quantity", "type": "step_count",
                                                                 "ts": int(time.time()) - 30, "value": 5, "unit": "count", "source": "x"}]))
        self.ruf("quelle_loesche", {"quelle": "healthbridge"})
        self.assertEqual(self.ruf("hb_status")["proben"], 0)
        # Nach der Ruhezeit (hier 4 s) beendet sich der Dienst von selbst
        ende = time.time() + 15
        while self.dienst.poll() is None and time.time() < ende:
            time.sleep(0.5)
        self.assertIsNotNone(self.dienst.poll(), "Dienst läuft nach der Ruhezeit noch")


if __name__ == "__main__":
    unittest.main()
