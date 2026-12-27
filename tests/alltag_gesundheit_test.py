"""Prüft die Gesundheits-Importe von bin/orchard-alltag mit erfundenen Beispiel-Exporten (keine echten Personendaten).
Jede Quelle bekommt einen kleinen Export im Aufbau des Originals; dazu ein großer, um zu sehen, dass gestreamt wird."""
import json
import os
import resource
import shutil
import sqlite3
import stat
import subprocess
import sys
import tempfile
import unittest
import zipfile

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-alltag")
MS = 1000

# Feste Zeitzone, damit „welcher Tag“ überall gleich ausfällt (UTC+1 im Winter).
ZONE = "Europe/Berlin"
# 2026-03-02 08:00 Ortszeit (+01:00) in Sekunden seit 1970
T0 = 1772434800


def xml_export(records, workouts="", dtd=True):
    kopf = '<?xml version="1.0" encoding="UTF-8"?>\n'
    if dtd:
        kopf += '<!DOCTYPE HealthData [\n<!ELEMENT HealthData (ExportDate,Me,(Record|Workout)*)>\n<!ATTLIST HealthData locale CDATA #REQUIRED>\n]>\n'
    return kopf + '<HealthData locale="de_DE">\n <ExportDate value="2026-03-05 10:00:00 +0100"/>\n <Me HKCharacteristicTypeIdentifierBiologicalSex="HKBiologicalSexNotSet"/>\n' + records + workouts + "</HealthData>\n"


def rec(typ, quelle, beginn, ende, wert, einheit=""):
    return f' <Record type="{typ}" sourceName="{quelle}" unit="{einheit}" creationDate="{ende}" startDate="{beginn}" endDate="{ende}" value="{wert}"/>\n'


class Grund(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="alltag-gesund-")
        self.heim = os.path.join(self.tmp, "heim")
        os.makedirs(self.heim + "/Downloads")
        self.env = dict(os.environ, HOME=self.heim, XDG_DATA_HOME=self.heim + "/.local/share", XDG_CONFIG_HOME=self.heim + "/.config",
                        ORCHARD_LANG="de", TZ=ZONE)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def ruf(self, befehl, auftrag=None, alle=False):
        p = subprocess.run([HELFER, befehl, "-"], input=json.dumps(auftrag or {}), capture_output=True, text=True, env=self.env, timeout=300)
        zeilen = [json.loads(z) for z in p.stdout.splitlines() if z.strip()]
        self.assertTrue(zeilen, p.stderr)
        return zeilen if alle else zeilen[-1]

    def tage(self, bis="2026-03-04", n=5):
        d = self.ruf("gesundheit", {"tage": n, "bis": bis})
        return d, {t["datum"]: t for t in d["tage"]}

    def datei(self, name, inhalt, modus="w"):
        p = os.path.join(self.heim, "Downloads", name)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, modus) as f:
            f.write(inhalt)
        return p


class Handyexport(Grund):
    def beispiel(self):
        r = ""
        # Handy und Uhr zählen dieselben Schritte: es darf nicht doppelt zählen
        for quelle, n in (("Telefon", 4000), ("Uhr", 5200)):
            r += rec("HKQuantityTypeIdentifierStepCount", quelle, "2026-03-02 09:00:00 +0100", "2026-03-02 10:00:00 +0100", n / 2, "count")
            r += rec("HKQuantityTypeIdentifierStepCount", quelle, "2026-03-02 17:00:00 +0100", "2026-03-02 18:00:00 +0100", n / 2, "count")
        r += rec("HKQuantityTypeIdentifierDistanceWalkingRunning", "Uhr", "2026-03-02 09:00:00 +0100", "2026-03-02 10:00:00 +0100", "3.5", "km")
        r += rec("HKQuantityTypeIdentifierActiveEnergyBurned", "Uhr", "2026-03-02 09:00:00 +0100", "2026-03-02 10:00:00 +0100", "1046", "kJ")
        for bpm in (60, 80, 100):
            r += rec("HKQuantityTypeIdentifierHeartRate", "Uhr", "2026-03-02 12:00:00 +0100", "2026-03-02 12:00:00 +0100", bpm, "count/min")
        r += rec("HKQuantityTypeIdentifierRestingHeartRate", "Uhr", "2026-03-02 00:00:00 +0100", "2026-03-02 23:59:00 +0100", 55, "count/min")
        r += rec("HKQuantityTypeIdentifierBodyMass", "Waage", "2026-03-02 07:00:00 +0100", "2026-03-02 07:00:00 +0100", "176.37", "lb")
        # Schlaf in der Nacht zum 3.: zwei Stufen, die sich überlappen, dazu „im Bett“ (zählt nicht) – 23:00 bis 06:30 = 450 min
        r += (' <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Uhr" startDate="2026-03-02 23:00:00 +0100" '
              'endDate="2026-03-03 03:00:00 +0100" value="HKCategoryValueSleepAnalysisAsleepCore"/>\n')
        r += (' <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Uhr" startDate="2026-03-03 02:30:00 +0100" '
              'endDate="2026-03-03 06:30:00 +0100" value="HKCategoryValueSleepAnalysisAsleepDeep"/>\n')
        r += (' <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Uhr" startDate="2026-03-02 22:00:00 +0100" '
              'endDate="2026-03-03 07:30:00 +0100" value="HKCategoryValueSleepAnalysisInBed"/>\n')
        w = (' <Workout workoutActivityType="HKWorkoutActivityTypeRunning" duration="31.5" durationUnit="min" sourceName="Uhr" '
             'startDate="2026-03-03 18:00:00 +0100" endDate="2026-03-03 18:31:30 +0100">\n'
             '  <WorkoutStatistics type="HKQuantityTypeIdentifierDistanceWalkingRunning" startDate="x" endDate="y" sum="5.2" unit="km"/>\n'
             '  <WorkoutStatistics type="HKQuantityTypeIdentifierActiveEnergyBurned" startDate="x" endDate="y" sum="410" unit="kcal"/>\n'
             '  <WorkoutStatistics type="HKQuantityTypeIdentifierHeartRate" startDate="x" endDate="y" average="152" minimum="120" maximum="171" unit="count/min"/>\n'
             ' </Workout>\n')
        return xml_export(r, w)

    def zip(self, name, inhalt):
        p = os.path.join(self.heim, "Downloads", name)
        with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as z:
            z.writestr("apple_health_export/export.xml", inhalt)
            z.writestr("apple_health_export/export_cda.xml", "<x/>")
        return p

    def test_import_und_tageswerte(self):
        p = self.zip("export.zip", self.beispiel())
        zeilen = self.ruf("importiere", {"pfad": p}, alle=True)
        self.assertTrue(any("fortschritt" in z for z in zeilen))
        e = zeilen[-1]
        self.assertTrue(e.get("ok"), e)
        self.assertEqual(e["quelle"], "xml")
        self.assertEqual(e["trainings"], 1)
        d, t = self.tage()
        self.assertTrue(d["da"])
        m2, m3 = t["2026-03-02"], t["2026-03-03"]
        self.assertEqual(m2["schritte"], 5200)  # höchste Quelle, nicht 9200
        self.assertEqual(m2["distanz"], 3500)
        self.assertAlmostEqual(m2["energie"], 250, delta=1)
        self.assertEqual((m2["puls"], m2["pulsMin"], m2["pulsMax"]), (80, 60, 100))
        self.assertEqual(m2["ruhepuls"], 55)
        self.assertAlmostEqual(m2["gewicht"], 80.0, delta=0.05)
        self.assertEqual(m3["schlaf"], 450)  # Vereinigung, „im Bett“ zählt nicht, Tag des Aufwachens
        self.assertNotIn("schlaf", m2)
        tr = d["trainings"][0]
        self.assertEqual((tr["art"], tr["dauer"], tr["distanz"], tr["energie"], tr["puls"]), ("laufen", 1890, 5200, 410, 152))
        self.assertEqual(m3["training"], 32)
        # Nur lokal und privat
        ordner = os.path.join(self.heim, ".local/share/orchard/alltag")
        self.assertEqual(stat.S_IMODE(os.stat(ordner).st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(os.stat(ordner + "/gesundheit.db").st_mode), 0o600)
        self.assertEqual([x for x in os.listdir(ordner) if x.startswith(".import-")], [])

    def test_erneuter_import_ersetzt(self):
        p = self.zip("export.zip", self.beispiel())
        self.ruf("importiere", {"pfad": p})
        self.ruf("importiere", {"pfad": p})
        d, t = self.tage()
        self.assertEqual(t["2026-03-02"]["schritte"], 5200)
        self.assertEqual(len(d["trainings"]), 1)

    def test_entitaeten_abgelehnt(self):
        boese = ('<?xml version="1.0"?>\n<!DOCTYPE HealthData [<!ENTITY a "aaaaaaaaaa"><!ENTITY b "&a;&a;&a;&a;&a;">]>\n'
                 '<HealthData><Record type="HKQuantityTypeIdentifierStepCount" sourceName="&b;" startDate="2026-03-02 09:00:00 +0100" '
                 'endDate="2026-03-02 09:00:00 +0100" value="1"/></HealthData>')
        e = self.ruf("importiere", {"pfad": self.datei("export.xml", boese)})
        self.assertIn("Entitäten", e.get("fehler", ""))
        self.assertFalse(os.path.exists(os.path.join(self.heim, ".local/share/orchard/alltag/gesundheit.db")) and
                         self.tage()[0]["da"])

    def test_abgebrochene_datei_behaelt_anfang(self):
        x = self.beispiel()
        e = self.ruf("importiere", {"pfad": self.datei("export.xml", x[:x.index("<Workout")] + '<Record type="HKQuant')})
        self.assertTrue(e.get("ok"), e)
        self.assertIn("beschädigt", e["warnung"])
        self.assertEqual(self.tage()[1]["2026-03-02"]["schritte"], 5200)

    def test_passwort_zip(self):
        p = os.path.join(self.heim, "Downloads", "export.zip")
        with zipfile.ZipFile(p, "w") as z:
            z.writestr("apple_health_export/export.xml", "verschlüsselt")
        # Bit 0 („verschlüsselt“) im lokalen und im zentralen Eintrag setzen – so sieht ein Export mit Passwort aus.
        with open(p, "rb") as f:
            roh = bytearray(f.read())
        roh[6] |= 1
        roh[roh.index(b"PK\x01\x02") + 8] |= 1
        with open(p, "wb") as f:
            f.write(roh)
        e = self.ruf("importiere", {"pfad": p})
        self.assertEqual(e.get("art"), "passwort", e)

    def test_unbekannte_datei(self):
        e = self.ruf("importiere", {"pfad": self.datei("liste.zip", "kein zip")})
        self.assertEqual(e.get("art"), "unbekannt", e)

    def test_grosser_export_wird_gestreamt(self):
        # ~ 250 000 Messwerte (≈ 60 MB XML im ZIP): Speicherbedarf des Helfers muss klein bleiben.
        p = os.path.join(self.heim, "Downloads", "export.zip")
        zeile = (' <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="Uhr" unit="count/min" creationDate="{d} 12:{m:02d}:00 +0100" '
                 'startDate="{d} 12:{m:02d}:00 +0100" endDate="{d} 12:{m:02d}:00 +0100" value="{v}"><MetadataEntry key="HKMetadataKeyHeartRateMotionContext" value="0"/></Record>\n')
        with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as z, z.open("apple_health_export/export.xml", "w") as f:
            f.write(xml_export("", "").split("</HealthData>")[0].encode())
            for tag in range(250):
                d = f"2025-{1 + tag // 28:02d}-{1 + tag % 28:02d}"
                f.write("".join(zeile.format(d=d, m=i % 60, v=60 + i % 40) for i in range(1000)).encode())
            f.write(b"</HealthData>\n")
        vorher = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
        e = self.ruf("importiere", {"pfad": p})
        nachher = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
        self.assertTrue(e.get("ok"), e)
        self.assertEqual(e["tage"], 250)
        kb = nachher / (1024 if sys.platform == "darwin" else 1)
        if nachher > vorher:  # sonst war ein früherer Kindprozess schon größer – dann sagt der Wert nichts
            self.assertLess(kb, 150 * 1024, f"Speicher {kb / 1024:.0f} MB")


class HealthConnect(Grund):
    def test_datenbank_im_zip(self):
        db = os.path.join(self.tmp, "hc.db")
        c = sqlite3.connect(db)
        c.executescript("""
            CREATE TABLE steps_record_table (row_id INTEGER PRIMARY KEY, count INTEGER, start_time INTEGER, end_time INTEGER,
                start_zone_offset INTEGER, app_info_id INTEGER);
            CREATE TABLE heart_rate_record_table (row_id INTEGER PRIMARY KEY, start_time INTEGER, start_zone_offset INTEGER);
            CREATE TABLE heart_rate_record_series_table (parent_key INTEGER, beats_per_minute INTEGER, epoch_millis INTEGER);
            CREATE TABLE weight_record_table (row_id INTEGER PRIMARY KEY, time INTEGER, zone_offset INTEGER, weight REAL);
            CREATE TABLE sleep_session_record_table (row_id INTEGER PRIMARY KEY, start_time INTEGER, end_time INTEGER, end_zone_offset INTEGER);
            CREATE TABLE sleep_stages_table (parent_key INTEGER, stage_start_time INTEGER, stage_end_time INTEGER, stage_type INTEGER);
            CREATE TABLE exercise_session_record_table (row_id INTEGER PRIMARY KEY, start_time INTEGER, end_time INTEGER,
                start_zone_offset INTEGER, exercise_type INTEGER, title TEXT);
            CREATE TABLE distance_record_table (row_id INTEGER PRIMARY KEY, distance REAL, start_time INTEGER, start_zone_offset INTEGER);
        """)
        c.executemany("INSERT INTO steps_record_table (count, start_time, end_time, start_zone_offset, app_info_id) VALUES (?,?,?,?,?)",
                      [(3000, T0 * MS, (T0 + 3600) * MS, 3600, 1), (2000, (T0 + 7200) * MS, (T0 + 9000) * MS, 3600, 1),
                       (4000, T0 * MS, (T0 + 3600) * MS, 3600, 2)])
        c.execute("INSERT INTO heart_rate_record_table VALUES (1, ?, 3600)", (T0 * MS,))
        c.executemany("INSERT INTO heart_rate_record_series_table VALUES (1, ?, ?)", [(70, T0 * MS), (90, (T0 + 60) * MS)])
        c.execute("INSERT INTO weight_record_table (time, zone_offset, weight) VALUES (?, 3600, 72500)", (T0 * MS,))
        # Nacht zum 3.3.: 23:00–06:00, darin 30 min wach
        a = T0 + 15 * 3600
        c.execute("INSERT INTO sleep_session_record_table VALUES (1, ?, ?, 3600)", (a * MS, (a + 7 * 3600) * MS))
        c.executemany("INSERT INTO sleep_stages_table VALUES (1, ?, ?, ?)", [(a * MS, (a + 3 * 3600) * MS, 4), ((a + 3 * 3600) * MS, (a + 3 * 3600 + 1800) * MS, 1),
                                                                           ((a + 3 * 3600 + 1800) * MS, (a + 7 * 3600) * MS, 5)])
        c.execute("INSERT INTO exercise_session_record_table (start_time, end_time, start_zone_offset, exercise_type, title) VALUES (?, ?, 3600, 8, 'Zur Arbeit')",
                  ((T0 + 3600) * MS, (T0 + 3600 + 1500) * MS))
        c.execute("INSERT INTO distance_record_table (distance, start_time, start_zone_offset) VALUES (6000, ?, 3600)", ((T0 + 3600) * MS,))
        c.commit()
        c.close()
        p = os.path.join(self.heim, "Downloads", "Health Connect.zip")
        with zipfile.ZipFile(p, "w") as z:
            z.write(db, "health_connect_export.db")
        e = self.ruf("importiere", {"pfad": p})
        self.assertTrue(e.get("ok"), e)
        self.assertEqual(e["quelle"], "hc")
        d, t = self.tage()
        m2 = t["2026-03-02"]
        self.assertEqual(m2["schritte"], 5000)  # App 1: 3000+2000, App 2: 4000 → höchster Wert
        self.assertEqual((m2["pulsMin"], m2["pulsMax"]), (70, 90))
        self.assertEqual(m2["gewicht"], 72.5)
        self.assertEqual(m2["distanz"], 6000)
        self.assertEqual(t["2026-03-03"]["schlaf"], 390)
        self.assertEqual(d["trainings"][0]["art"], "rad")
        self.assertEqual(d["trainings"][0]["titel"], "Zur Arbeit")
        ordner = os.path.join(self.heim, ".local/share/orchard/alltag")
        self.assertEqual([x for x in os.listdir(ordner) if x.startswith(".import-")], [])  # entpackte Kopie ist weg


class Takeout(Grund):
    def test_tageswerte_und_sitzungen(self):
        p = os.path.join(self.heim, "Downloads", "takeout-20260305.zip")
        csv_ = ("Datum,Anzahl der Minuten aktiv,Kalorien (kcal),Distanz (m),Schrittzahl,Durchschnittliche Herzfrequenz (bpm),Durchschnittsgewicht (kg)\n"
                "2026-03-02,40,2100.5,4123.4,6543,71.2,80.4\n2026-03-03,,,,,,\n")
        sitzung = {"fitnessActivity": "running", "startTime": "2026-03-03T17:00:00.000Z", "endTime": "2026-03-03T17:40:00.000Z",
                   "duration": "2400s", "aggregate": [{"metricName": "com.google.distance.delta", "floatValue": 7012.0},
                                                      {"metricName": "com.google.calories.expended", "floatValue": 520.0}]}
        schlaf = {"fitnessActivity": "sleep", "startTime": "2026-03-02T22:00:00Z", "endTime": "2026-03-03T05:00:00Z"}
        with zipfile.ZipFile(p, "w") as z:
            z.writestr("Takeout/Fit/Tägliche Aktivitätsmesswerte/Tägliche Aktivitätsmesswerte.csv", "\ufeff" + csv_)
            z.writestr("Takeout/Fit/Tägliche Aktivitätsmesswerte/2026-03-02.csv", "Startzeit,Endzeit\n")
            z.writestr("Takeout/Fit/Alle Sitzungen/2026-03-03T17_00_00Z_RUNNING.json", json.dumps(sitzung))
            z.writestr("Takeout/Fit/Alle Sitzungen/2026-03-02T22_00_00Z_SLEEP.json", json.dumps(schlaf))
        e = self.ruf("importiere", {"pfad": p})
        self.assertTrue(e.get("ok"), e)
        self.assertEqual(e["quelle"], "takeout")
        d, t = self.tage()
        m2 = t["2026-03-02"]
        self.assertEqual((m2["schritte"], m2["distanz"], m2["energie"], m2["gewicht"]), (6543, 4123.4, 2100.5, 80.4))
        self.assertEqual(t["2026-03-03"]["schlaf"], 420)
        self.assertEqual((d["trainings"][0]["art"], d["trainings"][0]["distanz"]), ("laufen", 7012))


class Huawei(Grund):
    def test_entpackter_ordner(self):
        wurzel = os.path.join(self.heim, "Downloads", "HUAWEI_HEALTH_20260305")
        tag = {"recordDay": 20260302, "sportDataUserData": [
            {"startTime": T0 * MS, "sportBasicInfos": [{"steps": 100, "distance": 70, "calorie": 5000}]},
            {"startTime": T0 * MS + 20000, "sportBasicInfos": [{"steps": 80, "distance": 60, "calorie": 4000}]},  # gleiche Minute, anderes Gerät
            {"startTime": (T0 + 60) * MS, "sportBasicInfos": [{"steps": 50, "distance": 30, "calorie": 2000}]}]}
        gesund = [
            {"timeZone": "+0100", "samplePoints": [{"key": "DATA_POINT_DYNAMIC_HEARTRATE", "startTime": T0 * MS, "endTime": T0 * MS, "value": "66"},
                                                   {"key": "DATA_POINT_DYNAMIC_HEARTRATE", "startTime": T0 * MS, "endTime": T0 * MS, "value": "88"}]},
            # bekannter Fehler im Export: Schlüssel ohne Anführungszeichen
            {"timeZone": "+0100", "partTimeMap": "PLATZHALTER", "samplePoints": [
                {"key": "PROFESSIONAL_SLEEP_DEEP", "startTime": (T0 + 15 * 3600) * MS, "endTime": (T0 + 17 * 3600) * MS, "value": "1"},
                {"key": "PROFESSIONAL_SLEEP_SHALLOW", "startTime": (T0 + 17 * 3600) * MS, "endTime": (T0 + 21 * 3600) * MS, "value": "1"},
                {"key": "PROFESSIONAL_SLEEP_WAKE", "startTime": (T0 + 21 * 3600) * MS, "endTime": (T0 + 22 * 3600) * MS, "value": "1"}]},
            {"timeZone": "+0100", "samplePoints": [{"key": "WEIGHT_BODYFAT_BROAD", "startTime": T0 * MS, "endTime": T0 * MS,
                                                    "value": json.dumps({"bodyWeight": 77.7, "bodyFatRate": 20})}]}]
        roh = json.dumps(gesund).replace('"PLATZHALTER"', "{1: 2, 3: 4}")
        wege = [{"motionPathData": [{"startTime": (T0 + 34 * 3600) * MS, "totalTime": 2700 * MS, "timeZone": "+0100", "sportType": 4,
                                     "attribute": "HW_EXT_TRACK_DETAIL@is0;1&&HW_EXT_TRACK_SIMPLIFY@is" + json.dumps({"totalDistance": 8000, "totalCalories": 600000})}]}]
        for ordner, name, inhalt in (("Sport per minute merged data & description", "sport per minute merged data.json", json.dumps([tag])),
                                     ("Health detail data & description", "health detail data.json", roh),
                                     ("Motion path detail data & description", "motion path detail data.json", json.dumps(wege))):
            os.makedirs(os.path.join(wurzel, ordner))
            with open(os.path.join(wurzel, ordner, name), "w") as f:
                f.write(inhalt)
        funde = self.ruf("suche_exporte")["funde"]
        self.assertEqual([(f["art"], f["pfad"]) for f in funde], [("huawei", wurzel)])
        e = self.ruf("importiere", {"pfad": wurzel})
        self.assertTrue(e.get("ok"), e)
        d, t = self.tage()
        m2 = t["2026-03-02"]
        self.assertEqual((m2["schritte"], m2["distanz"], m2["energie"]), (150, 100, 7))
        self.assertEqual((m2["pulsMin"], m2["pulsMax"], m2["gewicht"]), (66, 88, 77.7))
        self.assertEqual(t["2026-03-03"]["schlaf"], 360)
        tr = d["trainings"][0]
        self.assertEqual((tr["art"], tr["dauer"], tr["distanz"], tr["energie"]), ("laufen", 2700, 8000, 600))


class Gadgetbridge(Grund):
    def datenbank(self, p):
        c = sqlite3.connect(p)
        c.executescript("""
            CREATE TABLE DEVICE (_id INTEGER PRIMARY KEY, NAME TEXT, MANUFACTURER TEXT, IDENTIFIER TEXT, TYPE INTEGER);
            CREATE TABLE MI_BAND_ACTIVITY_SAMPLE (TIMESTAMP INTEGER, DEVICE_ID INTEGER, USER_ID INTEGER, RAW_INTENSITY INTEGER,
                STEPS INTEGER, RAW_KIND INTEGER, HEART_RATE INTEGER, PRIMARY KEY (TIMESTAMP, DEVICE_ID));
            CREATE TABLE BASE_ACTIVITY_SUMMARY (_id INTEGER PRIMARY KEY, NAME TEXT, START_TIME INTEGER, END_TIME INTEGER,
                ACTIVITY_KIND INTEGER, DEVICE_ID INTEGER, SUMMARY_DATA TEXT);
            CREATE TABLE XIAOMI_SLEEP_TIME_SAMPLE (TIMESTAMP INTEGER, DEVICE_ID INTEGER, WAKEUP_TIME INTEGER, IS_AWAKE INTEGER);
        """)
        c.execute("INSERT INTO DEVICE VALUES (1, 'Armband', 'x', '00:00:00:00:00:01', 1)")
        c.executemany("INSERT INTO MI_BAND_ACTIVITY_SAMPLE VALUES (?, 1, 1, 10, ?, 1, ?)",
                      [(T0 + 60 * i, 10, 255 if i == 0 else 60 + i) for i in range(30)])
        c.execute("INSERT INTO BASE_ACTIVITY_SUMMARY VALUES (1, 'Abendrunde', ?, ?, 128, 1, ?)",
                  ((T0 + 10 * 3600) * MS, (T0 + 11 * 3600) * MS, json.dumps({"distanceMeters": {"value": 21000, "unit": "meters"},
                                                                          "caloriesBurnt": {"value": 700, "unit": "calories_unit"}})))
        c.execute("INSERT INTO XIAOMI_SLEEP_TIME_SAMPLE VALUES (?, 1, ?, 0)", ((T0 + 15 * 3600) * MS, (T0 + 22 * 3600) * MS))
        c.commit()
        c.close()

    def test_sicherungs_zip(self):
        db = os.path.join(self.tmp, "Gadgetbridge")
        self.datenbank(db)
        p = os.path.join(self.heim, "Downloads", "gadgetbridge_20260305.zip")
        with zipfile.ZipFile(p, "w") as z:
            z.write(db, "database/Gadgetbridge")
            z.writestr("gadgetbridge.json", "{}")
        self.assertEqual([f["art"] for f in self.ruf("suche_exporte")["funde"]], ["gadgetbridge"])
        e = self.ruf("importiere", {"pfad": p})
        self.assertTrue(e.get("ok"), e)
        self.assertEqual(e["geraete"], ["Armband"])
        d, t = self.tage()
        m2 = t["2026-03-02"]
        self.assertEqual((m2["schritte"], m2["pulsMin"], m2["pulsMax"]), (300, 61, 89))  # 255 = kein Messwert
        self.assertEqual(t["2026-03-03"]["schlaf"], 420)
        tr = d["trainings"][0]
        self.assertEqual((tr["art"], tr["titel"], tr["distanz"], tr["energie"]), ("rad", "Abendrunde", 21000, 700))

    def test_rohe_datenbank_wird_nicht_veraendert(self):
        db = os.path.join(self.heim, "Downloads", "Gadgetbridge")
        self.datenbank(db)
        with open(db, "rb") as f:
            vorher = f.read()
        e = self.ruf("importiere", {"pfad": db})
        self.assertTrue(e.get("ok"), e)
        with open(db, "rb") as f:
            self.assertEqual(f.read(), vorher)


class Zusammen(Grund):
    def test_mehrere_quellen_und_loeschen(self):
        x = xml_export(rec("HKQuantityTypeIdentifierStepCount", "Telefon", "2026-03-02 09:00:00 +0100", "2026-03-02 10:00:00 +0100", 4000, "count") +
                       rec("HKQuantityTypeIdentifierBodyMass", "Waage", "2026-03-02 07:00:00 +0100", "2026-03-02 07:00:00 +0100", 81, "kg"),
                       ' <Workout workoutActivityType="HKWorkoutActivityTypeCycling" duration="60" durationUnit="min" startDate="2026-03-02 18:00:00 +0100" endDate="2026-03-02 19:00:00 +0100"/>\n')
        self.ruf("importiere", {"pfad": self.datei("export.xml", x)})
        db = os.path.join(self.tmp, "Gadgetbridge")
        Gadgetbridge.datenbank(self, db)
        self.ruf("importiere", {"pfad": db})
        d, t = self.tage()
        self.assertEqual(t["2026-03-02"]["schritte"], 4000)  # höher als 300 aus der zweiten Quelle
        self.assertEqual(t["2026-03-02"]["gewicht"], 81)
        # Dasselbe Radtraining aus zwei Quellen (Beginn 18:00) erscheint einmal
        self.assertEqual(len([x for x in d["trainings"] if x["art"] == "rad"]), 1)
        q = {x["id"]: x for x in self.ruf("quellen")["quellen"]}
        self.assertEqual(q["xml"]["import"]["tage"], 1)
        self.assertIsNone(q["huawei"]["import"])
        self.assertIn("strava", q)
        self.assertTrue(self.ruf("quelle_loesche", {"quelle": "xml"}).get("ok"))
        d, t = self.tage()
        self.assertEqual(t["2026-03-02"]["schritte"], 300)
        self.assertNotIn("gewicht", t["2026-03-02"])
        self.assertIn("fehler", self.ruf("quelle_loesche", {"quelle": "../x"}))

    def test_ohne_daten(self):
        d = self.ruf("gesundheit", {"tage": 7})
        self.assertFalse(d["da"])
        self.assertEqual(self.ruf("trainings")["trainings"], [])
        self.assertEqual(self.ruf("suche_exporte")["funde"], [])


if __name__ == "__main__":
    unittest.main()
