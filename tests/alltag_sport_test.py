"""Prüft den Sport-Bereich von bin/orchard-alltag: Trainingspläne, Stand der Einheiten, Ziele, Einplanen in den Tagesplan,
Strecken (Polyline, GPX) und das Training im Detail. Alles in Temp-Ordnern mit erfundenen Daten und einer Kalender-Attrappe."""
import datetime as dt
import importlib.machinery
import importlib.util
import json
import os
import shutil
import stat
import subprocess
import tempfile
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-alltag")
HEUTE = dt.date.today()
MONTAG = HEUTE - dt.timedelta(days=HEUTE.weekday())

KALENDER = r'''#!/usr/bin/env python3
import json, os, sys
d = os.path.join(os.environ["HOME"], "kalender")
roh = sys.stdin.read() if len(sys.argv) > 2 else ""
with open(os.path.join(d, "log"), "a") as f:
    f.write(json.dumps({"befehl": sys.argv[1], "auftrag": json.loads(roh or "{}")}) + "\n")
p = os.path.join(d, sys.argv[1] + ".json")
if os.path.exists(p):
    print(open(p).read().strip())
elif sys.argv[1] == "kalender":
    print(json.dumps({"kalender": [{"id": "plan1", "name": "Tagesplan"}]}))
elif sys.argv[1] == "kalender_neu":
    print(json.dumps({"ok": True, "id": "plan1"}))
elif sys.argv[1] == "speichere":
    n = sum(1 for _ in open(os.path.join(d, "log")))
    print(json.dumps({"ok": True, "uid": "uid%d" % n}))
else:
    print(json.dumps({"ok": True}))
'''


def lade_modul():
    lader = importlib.machinery.SourceFileLoader("orchard_alltag", HELFER)
    spec = importlib.util.spec_from_loader("orchard_alltag", lader)
    m = importlib.util.module_from_spec(spec)
    lader.exec_module(m)
    return m


def gpx(punkte, start, typ="running", name="Abendlauf", schritt=60):
    zeilen = ['<?xml version="1.0" encoding="UTF-8"?>', '<gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1" '
              'xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">',
              f"<trk><name>{name}</name><type>{typ}</type><trkseg>"]
    for i, (la, lo, ele) in enumerate(punkte):
        z = (start + dt.timedelta(seconds=i * schritt)).strftime("%Y-%m-%dT%H:%M:%SZ")
        zeilen.append(f'<trkpt lat="{la}" lon="{lo}"><ele>{ele}</ele><time>{z}</time>'
                      f"<extensions><gpxtpx:TrackPointExtension><gpxtpx:hr>{140 + i}</gpxtpx:hr></gpxtpx:TrackPointExtension></extensions></trkpt>")
    zeilen.append("</trkseg></trk></gpx>")
    return "\n".join(zeilen)


class Grund(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="alltag-sport-")
        self.heim = os.path.join(self.tmp, "heim")
        os.makedirs(self.heim + "/bin")
        os.makedirs(self.heim + "/kalender")
        p = os.path.join(self.heim, "bin", "orchard-kalender")
        with open(p, "w") as f:
            f.write(KALENDER)
        os.chmod(p, 0o755)
        self.env = dict(os.environ, HOME=self.heim, XDG_DATA_HOME=self.heim + "/.local/share", XDG_CONFIG_HOME=self.heim + "/.config",
                        ORCHARD_LANG="de", PATH=self.heim + "/bin:" + os.environ.get("PATH", "/usr/bin:/bin"))
        self.daten = os.path.join(self.heim, ".local/share/orchard/alltag")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def ruf(self, befehl, auftrag=None):
        p = subprocess.run([HELFER, befehl, "-"], input=json.dumps(auftrag or {}), capture_output=True, text=True, env=self.env, timeout=120)
        zeilen = [json.loads(z) for z in p.stdout.splitlines() if z.strip()]
        self.assertTrue(zeilen, p.stderr)
        return zeilen[-1]

    def kalender_log(self):
        try:
            with open(os.path.join(self.heim, "kalender", "log")) as f:
                return [json.loads(z) for z in f]
        except OSError:
            return []

    def schreib(self, name, text):
        p = os.path.join(self.tmp, name)
        with open(p, "w") as f:
            f.write(text)
        return p


class Strecken(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.m = lade_modul()

    def test_polyline_bekanntes_beispiel(self):
        # Beispiel aus der Beschreibung des Verfahrens (Encoded Polyline Algorithm Format)
        pk = [(38.5, -120.2), (40.7, -120.95), (43.252, -126.453)]
        self.assertEqual(self.m.polyline_schreib(pk), "_p~iF~ps|U_ulLnnqC_mqNvxq`@")
        self.assertEqual(self.m.polyline_lies("_p~iF~ps|U_ulLnnqC_mqNvxq`@"), pk)

    def test_polyline_kaputt_bricht_nicht(self):
        self.assertEqual(self.m.polyline_lies(""), [])
        self.assertEqual(len(self.m.polyline_lies("_p~iF~ps|U_ulL")), 1)
        self.assertEqual(self.m.polyline_lies("\x01\x02"), [])

    def test_zeichnung_seitenverhaeltnis_und_norden_oben(self):
        z = self.m.strecke_zeichnung([(52.0, 13.0), (52.01, 13.0), (52.01, 13.02)])
        self.assertEqual(len(z["punkte"]), 3)
        self.assertEqual(z["punkte"][0][1], z["hoehe"])  # Start im Süden = unten
        self.assertEqual(z["punkte"][1][1], 0.0)
        for x, y in z["punkte"]:
            self.assertTrue(0 <= x <= 1 and 0 <= y <= 1)
        # 0,02° Länge bei 52° Breite ≈ 0,0123° → breiter als hoch
        self.assertGreater(z["breite"], z["hoehe"])
        self.assertIsNone(self.m.strecke_zeichnung([(52.0, 13.0)]))

    def test_zeichnung_duennt_aus(self):
        pk = [(50 + i / 10000, 8 + i / 10000) for i in range(5000)]
        z = self.m.strecke_zeichnung(pk, hoechstens=300)
        self.assertEqual(len(z["punkte"]), 300)
        self.assertEqual(z["punkte"][-1], [z["breite"], 0.0])  # Nordosten: rechts oben
        self.assertEqual(z["hoehe"], 1.0)

    def test_meter(self):
        self.assertAlmostEqual(self.m._meter((0, 0), (0, 1)), 111195, delta=50)


class Plaene(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.m = lade_modul()

    def summe(self, p, w):
        return sum(e["dauer"] for e in p["einheiten"] if e["woche"] == w)

    def test_tage_je_woche_und_wochen(self):
        for tage in (2, 3, 4, 5, 6):
            p = self.m.plan_erzeuge("10k", tage, 6, "mittel")
            self.assertEqual(len(p["einheiten"]), tage * 6)
            for w in range(1, 7):
                tage_w = [e["tag"] for e in p["einheiten"] if e["woche"] == w]
                self.assertEqual(len(set(tage_w)), tage, "jeder Tag nur einmal")
                self.assertTrue(all(0 <= t <= 6 for t in tage_w))

    def test_steigerung_leichte_woche_und_ziel(self):
        p = self.m.plan_erzeuge("halbmarathon", 4, 12, "mittel")
        self.assertGreater(self.summe(p, 3), self.summe(p, 1))
        self.assertLess(self.summe(p, 4), self.summe(p, 3), "jede 4. Woche leichter")
        self.assertGreater(self.summe(p, 5), self.summe(p, 4))
        letzte = [e for e in p["einheiten"] if e["woche"] == 12]
        self.assertEqual(letzte[-1]["distanz"], 21100)
        self.assertIn("21,1", letzte[-1]["titel"])
        # Steigerung je Woche bleibt maßvoll (außer nach der leichten Woche)
        for w in (2, 3, 6, 7):
            self.assertLessEqual(self.summe(p, w), self.summe(p, w - 1) * 1.2)

    def test_einstieg_beginnt_mit_gehen(self):
        p = self.m.plan_erzeuge("5k", 3, 8, "einstieg")
        self.assertEqual(p["einheiten"][0]["titel"], "Laufen und Gehen")
        self.assertTrue(all(e["stufe"] != "hart" for e in p["einheiten"] if e["woche"] < 8))

    def test_kraft_und_fit(self):
        k = self.m.plan_erzeuge("kraft", 4, 6)
        self.assertEqual({e["art"] for e in k["einheiten"]}, {"kraft", "rad"})
        self.assertTrue(any("Ganzkörper B" == e["titel"] for e in k["einheiten"]))
        f = self.m.plan_erzeuge("fit", 3, 4)
        self.assertGreaterEqual(len({e["art"] for e in f["einheiten"]}), 3)

    def test_grenzen(self):
        p = self.m.plan_erzeuge("rad", 99, 99, "quatsch")
        self.assertEqual(p["tage"], 6)
        self.assertEqual(p["wochen"], 24)
        self.assertEqual(p["stufe"], "einstieg")
        with self.assertRaises(self.m.Fehler):
            self.m.plan_erzeuge("mond", 3)


class Ablauf(Grund):
    def test_vorschlag_speichert_nichts(self):
        o = self.ruf("sport_vorschlag", {"ziel": "10k", "tage": 3, "wochen": 8, "stufe": "mittel"})
        self.assertEqual(o["plan"]["wochen"], 8)
        self.assertEqual(o["plan"]["start"], MONTAG.isoformat())
        self.assertIn("kein ärztlicher Rat", o["hinweis"])
        self.assertFalse(os.path.exists(os.path.join(self.daten, "sport.json")))

    def test_plan_stand_und_automatik(self):
        o = self.ruf("sport_plan_neu", {"vorlage": "kraft-ganzkoerper", "start": MONTAG.isoformat()})
        pid = o["id"]
        st = os.stat(os.path.join(self.daten, "sport.json"))
        self.assertEqual(stat.S_IMODE(st.st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(os.stat(self.daten).st_mode), 0o700)
        s = self.ruf("sport")
        self.assertEqual(len(s["vorlagen"]), 6)
        p = s["plaene"][0]
        self.assertTrue(p["aktiv"])
        self.assertEqual(p["gesamt"], 18)
        self.assertEqual(p["woche"], 1)
        e0 = p["einheiten"][0]  # Montag dieser Woche
        self.assertEqual(e0["datum"], MONTAG.isoformat())
        self.assertIn(e0["stand"], ("heute", "verpasst"))
        # Ein Krafttraining am selben Tag (wie von Strava, direkt in die Datenbank) hakt sie ab
        m = lade_modul()
        m.DATEN = self.daten
        sam = m.Sammler()
        sam.training("k1", beginn=dt.datetime.combine(MONTAG, dt.time(18, 0)).astimezone().isoformat(), dauer=2400, art="kraft", titel="Kraft")
        m.speichere_import("strava", "Strava", sam)
        s = self.ruf("sport")
        e0 = s["plaene"][0]["einheiten"][0]
        self.assertEqual(e0["stand"], "erledigt")
        self.assertEqual(e0["training"], "strava:k1")
        # von Hand wieder öffnen: das Training zählt dann nicht
        self.ruf("sport_erledigt", {"schluessel": e0["schluessel"], "an": False})
        e0 = self.ruf("sport")["plaene"][0]["einheiten"][0]
        self.assertNotEqual(e0["stand"], "erledigt")
        self.assertNotIn("training", e0)
        # Automatik zurück
        self.ruf("sport_erledigt", {"schluessel": e0["schluessel"], "an": None})
        self.assertEqual(self.ruf("sport")["plaene"][0]["einheiten"][0]["stand"], "erledigt")
        # zweiter Plan wird aktiv, der erste nicht mehr
        self.ruf("sport_plan_neu", {"ziel": "5k", "tage": 3})
        s = self.ruf("sport")
        self.assertEqual([p["aktiv"] for p in s["plaene"]], [False, True])
        self.ruf("sport_plan_loesche", {"id": pid})
        self.assertEqual(len(self.ruf("sport")["plaene"]), 1)
        self.assertIn("fehler", self.ruf("sport_plan_loesche", {"id": pid}))

    def test_eigener_plan_wird_geprueft(self):
        o = self.ruf("sport_plan_neu", {"name": "Mein Plan", "wochen": 2, "einheiten": [
            {"woche": 1, "tag": 1, "art": "schwimmen", "titel": "Bahnen", "dauer": 45},
            {"woche": 1, "tag": 9, "art": "laufen"},  # Tag gibt es nicht → weg
            {"woche": 3, "tag": 0, "art": "laufen"},  # Woche zu groß → weg
            {"woche": 2, "tag": 3, "art": "mondlauf", "dauer": 9999}]})
        self.assertTrue(o["ok"])
        p = self.ruf("sport")["plaene"][0]
        self.assertEqual(len(p["einheiten"]), 2)
        self.assertEqual(p["einheiten"][1]["art"], "training")
        self.assertEqual(p["einheiten"][1]["dauer"], 600)

    def test_einplanen_legt_bloecke_einmal_an(self):
        pid = self.ruf("sport_plan_neu", {"ziel": "fit", "tage": 6, "start": MONTAG.isoformat()})["id"]
        o = self.ruf("sport_einplanen", {"plan": pid, "uhrzeit": "07:30"})
        kuenftig = sum(1 for t in (0, 1, 2, 4, 5, 6) if MONTAG + dt.timedelta(days=t) >= HEUTE)
        self.assertEqual(o["neu"], kuenftig)
        bloecke = [x["auftrag"] for x in self.kalender_log() if x["befehl"] == "speichere"]
        self.assertEqual(len(bloecke), kuenftig)
        for b in bloecke:
            self.assertEqual(b["kalender"], "plan1")
            self.assertEqual(b["beginn"][11:16], "07:30")
        self.assertEqual(self.ruf("sport_einplanen", {"plan": pid})["neu"], 0, "nicht doppelt")
        plan = json.load(open(os.path.join(self.daten, "plan.json")))
        self.assertTrue(all(z.get("sport", "").startswith(pid + ":") for z in plan.values()))
        if kuenftig:
            self.assertTrue(any(e["eingeplant"] for e in self.ruf("sport")["plaene"][0]["einheiten"]))

    def test_ziele(self):
        self.ruf("sport_ziel", {"art": "kmMonat", "wert": 50, "sportart": "laufen"})
        self.ruf("sport_ziel", {"art": "termin", "titel": "Stadtlauf", "datum": (HEUTE + dt.timedelta(days=30)).isoformat()})
        self.assertIn("fehler", self.ruf("sport_ziel", {"art": "kmMonat", "wert": -3}))
        self.assertIn("fehler", self.ruf("sport_ziel", {"art": "termin", "titel": ""}))
        self.assertIn("fehler", self.ruf("sport_ziel", {"art": "quatsch", "wert": 3}))
        lauf = gpx([(52.5, 13.4, 30), (52.509, 13.4, 31), (52.518, 13.4, 33)], dt.datetime.now(dt.timezone.utc) - dt.timedelta(minutes=30), schritt=300)
        self.assertTrue(self.ruf("importiere", {"pfad": self.schreib("lauf.gpx", lauf)})["ok"])
        z = {x["art"]: x for x in self.ruf("sport")["ziele"]}
        if (dt.datetime.now(dt.timezone.utc) - dt.timedelta(minutes=30)).astimezone().date().month == HEUTE.month:
            self.assertAlmostEqual(z["kmMonat"]["ist"], 2.0, delta=0.1)
            self.assertAlmostEqual(z["kmMonat"]["anteil"], 0.04, delta=0.01)
        self.assertEqual(z["termin"]["tageBis"], 30)
        zid = z["termin"]["id"]
        self.ruf("sport_ziel", {"id": zid, "weg": True})
        self.assertEqual(len(self.ruf("sport")["ziele"]), 1)


class Gpx(Grund):
    def test_gpx_import_mit_strecke_und_profil(self):
        start = dt.datetime(2026, 11, 3, 17, 0, tzinfo=dt.timezone.utc)
        punkte = [(52.5 + i * 0.001, 13.4 + (i % 3) * 0.001, 30 + i) for i in range(30)]
        o = self.ruf("importiere", {"pfad": self.schreib("abend.gpx", gpx(punkte, start))})
        self.assertTrue(o["ok"], o)
        self.assertEqual(o["quelle"], "gpx")
        self.assertEqual(o["trainings"], 1)
        t = self.ruf("trainings")["trainings"][0]
        self.assertEqual(t["art"], "laufen")
        self.assertEqual(t["titel"], "Abendlauf")
        self.assertEqual(t["dauer"], 29 * 60)
        self.assertTrue(t["strecke"])
        self.assertEqual(t["puls"], 154)  # Mittel aus 140…169, gerundet
        self.assertEqual(t["hoehe"], 29)
        d = self.ruf("training", {"id": t["id"]})
        self.assertEqual(len(d["strecke"]["punkte"]), 30)
        self.assertEqual(len(d["profil"]), 30)
        self.assertEqual(d["profil"][0], 30.0)
        # erneut einlesen: kein Doppel
        self.ruf("importiere", {"pfad": self.schreib("abend.gpx", gpx(punkte, start))})
        self.assertEqual(len(self.ruf("trainings")["trainings"]), 1)

    def test_zip_mit_vielen_gpx_und_ohne_zeiten(self):
        import zipfile
        p = os.path.join(self.tmp, "export.zip")
        with zipfile.ZipFile(p, "w") as z:
            z.writestr("activities/1.gpx", gpx([(48.1, 11.5, 500), (48.2, 11.6, 520)], dt.datetime(2026, 10, 1, 8, tzinfo=dt.timezone.utc), typ="cycling", name="Runde"))
            z.writestr("activities/2.gpx", gpx([(48.1, 11.5, 500), (48.11, 11.5, 510)], dt.datetime(2026, 10, 2, 8, tzinfo=dt.timezone.utc), typ="9", name="x"))
            z.writestr("activities/route.gpx", '<gpx><rte><rtept lat="1" lon="2"/><rtept lat="1.1" lon="2"/></rte></gpx>')
            z.writestr("activities/kaputt.gpx", "<gpx><trk>")
        o = self.ruf("importiere", {"pfad": p})
        self.assertEqual(o["trainings"], 2, o)
        arten = sorted(t["art"] for t in self.ruf("trainings")["trainings"])
        self.assertEqual(arten, ["laufen", "rad"])

    def test_entitaeten_werden_abgelehnt(self):
        boese = '<?xml version="1.0"?><!DOCTYPE g [<!ENTITY a "aaaaaaaaaa">]><gpx><trk><name>&a;</name></trk></gpx>'
        o = self.ruf("importiere", {"pfad": self.schreib("b.gpx", boese), "art": "gpx"})
        self.assertIn("fehler", o)

    def test_strecke_aus_anderer_quelle(self):
        """Dasselbe Training ohne Strecke (Export) und mit Strecke (GPX) → Detail zeigt die Strecke."""
        m = lade_modul()
        m.DATEN = self.daten
        beginn = dt.datetime(2026, 9, 5, 9, 0, tzinfo=dt.timezone.utc)
        sam = m.Sammler()
        sam.training("w1", beginn=beginn.astimezone().isoformat(), dauer=1800, art="laufen", titel="")
        m.speichere_import("xml", "export.zip", sam)
        self.ruf("importiere", {"pfad": self.schreib("r.gpx", gpx([(50.0, 8.0, 100), (50.01, 8.0, 101), (50.02, 8.01, 102)], beginn + dt.timedelta(seconds=60)))})
        liste = self.ruf("trainings")["trainings"]
        self.assertEqual(len(liste), 1, "doppelt nur einmal")
        self.assertTrue(liste[0]["strecke"])
        d = self.ruf("training", {"id": "xml:w1"})
        self.assertIsNotNone(d["strecke"])

    def test_strava_polyline_wird_gespeichert(self):
        m = lade_modul()
        m.DATEN = self.daten
        sam = m.Sammler()
        sam.training("s1", beginn="2026-08-01T10:00:00+02:00", dauer=3600, art="rad", titel="Ausfahrt", strecke="_p~iF~ps|U_ulLnnqC_mqNvxq`@")
        m.speichere_import("strava", "Strava", sam)
        d = self.ruf("training", {"id": "strava:s1"})
        self.assertEqual(len(d["strecke"]["punkte"]), 3)
        self.assertEqual(d["profil"], [])
        self.assertIn("fehler", self.ruf("training", {"id": "strava:gibtsnicht"}))

    def test_alte_datenbank_bekommt_spalten(self):
        import sqlite3
        os.makedirs(self.daten, mode=0o700)
        con = sqlite3.connect(os.path.join(self.daten, "gesundheit.db"))
        con.executescript("""CREATE TABLE training (quelle TEXT NOT NULL, schluessel TEXT NOT NULL, beginn TEXT NOT NULL, dauer REAL,
            art TEXT, titel TEXT, distanz REAL, energie REAL, puls REAL, hoehe REAL, PRIMARY KEY (quelle, schluessel));
            INSERT INTO training VALUES ('strava', 'alt', '2026-01-01T10:00:00+01:00', 600, 'laufen', 'Alt', 1000, 0, 0, 0);""")
        con.commit()
        con.close()
        t = self.ruf("trainings")["trainings"]
        self.assertEqual(t[0]["titel"], "Alt")
        self.assertFalse(t[0]["strecke"])


class Assistent(Grund):
    def test_werkzeuge_sind_vollstaendig(self):
        m = lade_modul()
        w = self.ruf("werkzeuge")["werkzeuge"]
        namen = [x["name"] for x in w]
        self.assertEqual(len(namen), len(set(namen)))
        self.assertIn("alltag_zusammenfassung", namen)
        self.assertIn("trainingsplan_vorschlagen", namen)
        for x in w:
            self.assertIn(x["befehl"], m.BEFEHLE, x["name"])
            self.assertIn(x["art"], ("privat", "frage"))
            self.assertTrue(set(x["pflicht"]) <= set(x["eigenschaften"]), x["name"])
            self.assertRegex(x["name"], r"^[a-z_]{3,40}$")
        # was etwas ändert, muss nachfragen
        self.assertEqual({x["name"]: x["art"] for x in w}["trainingsplan_anlegen"], "frage")

    def test_zusammenfassung(self):
        with open(os.path.join(self.heim, "kalender", "ueberblick.json"), "w") as f:
            json.dump({"termine": [{"titel": "Zahnarzt", "beginn": HEUTE.isoformat() + "T09:00:00", "ganztag": False},
                                   {"titel": "Morgen", "beginn": (HEUTE + dt.timedelta(days=1)).isoformat() + "T09:00:00"}]}, f)
        with open(os.path.join(self.heim, "kalender", "aufgaben.json"), "w") as f:
            json.dump({"aufgaben": [{"titel": "Steuer", "faellig": (HEUTE - dt.timedelta(days=2)).isoformat()}, {"titel": "Milch", "faellig": ""}]}, f)
        m = lade_modul()
        m.DATEN = self.daten
        sam = m.Sammler()
        for i in range(7):
            tag = (HEUTE - dt.timedelta(days=i)).isoformat()
            sam.plus("schritte", tag, 9000 if i % 2 else 5000)
            sam.schlaf_tag[tag] = 420
        sam.training("t1", beginn=dt.datetime.combine(HEUTE, dt.time(7)).astimezone().isoformat(), dauer=1800, art="laufen", titel="", distanz=5200)
        m.speichere_import("xml", "export.zip", sam)
        self.ruf("sport_plan_neu", {"ziel": "10k", "tage": 3, "stufe": "mittel"})
        self.ruf("sport_ziel", {"art": "termin", "titel": "Stadtlauf", "datum": (HEUTE + dt.timedelta(days=40)).isoformat()})
        o = self.ruf("zusammenfassung", {"tage": 7})
        text = o["text"]
        self.assertIn("09:00 Zahnarzt", text)
        self.assertNotIn("Morgen", text)
        self.assertIn("2 offen, 1 heute fällig, davon 1 überfällig (Steuer)", text)
        self.assertIn("Ø Schlaf 7 h 00", text)
        self.assertIn("5,2 km", text)
        self.assertIn("Trainingsplan „10 km laufen“", text)
        self.assertIn("Stadtlauf: in 40 Tagen", text)
        self.assertEqual(o["daten"]["aufgabenOffen"], 2)
        self.assertEqual(o["daten"]["trainingMinutenWoche"], 30)
        self.assertLess(len(text), 2000, "kurz genug für kleine Modelle")

    def test_zusammenfassung_ohne_alles(self):
        os.remove(os.path.join(self.heim, "bin", "orchard-kalender"))
        o = self.ruf("zusammenfassung")
        self.assertIn("Kalender: nicht erreichbar.", o["text"])
        self.assertIn("noch keine Daten", o["text"])

    def test_plan_vorschlag_als_text(self):
        o = self.ruf("plan_vorschlag", {"ziel": "halbmarathon", "tage": 4, "wochen": 12, "stufe": "mittel"})
        zeilen = o["text"].splitlines()
        self.assertEqual(len(zeilen), 12 + 2)
        self.assertTrue(zeilen[1].startswith("Woche 1 ("))
        self.assertIn("Ziel: 21,1 km", zeilen[12])
        self.assertIn("kein ärztlicher Rat", zeilen[-1])
        self.assertFalse(os.path.exists(os.path.join(self.daten, "sport.json")))
        self.assertIn("fehler", self.ruf("plan_vorschlag", {"ziel": "mond"}))


if __name__ == "__main__":
    unittest.main()
