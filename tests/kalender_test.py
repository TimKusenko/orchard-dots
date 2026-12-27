"""Prüft bin/orchard-kalender in Temp-Ordnern: Wiederholungen, Ändern/Löschen von Vorkommen, Erinnerungen,
Import/Export, Plan für Mitteilungen, Zeitzonen und den Abgleich mit einem Fake-CalDAV-Server auf 127.0.0.1."""
import base64
import http.server
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
import unittest
import urllib.parse

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-kalender")


class Fake(http.server.BaseHTTPRequestHandler):
    """Kleiner CalDAV-Server: ein Benutzer, ein Kalender unter /cal/tim/privat/."""
    dateien = {}  # pfad → (etag, text)
    zaehler = [0]
    log = []

    def log_message(self, *a):
        pass

    def _ok(self):
        if self.headers.get("Authorization") != "Basic " + base64.b64encode(b"tim:geheim1").decode():
            self.send_response(401)
            self.send_header("WWW-Authenticate", 'Basic realm="x"')
            self.end_headers()
            return False
        return True

    def _antwort(self, code, inhalt=b"", kopf=None):
        self.send_response(code)
        for k, v in (kopf or {}).items():
            self.send_header(k, v)
        self.send_header("Content-Length", str(len(inhalt)))
        self.end_headers()
        self.wfile.write(inhalt)

    def _body(self):
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n).decode() if n else ""

    def _ms(self, teile):
        x = '<?xml version="1.0"?><d:multistatus xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav" xmlns:a="http://apple.com/ns/ical/">'
        for href, props in teile:
            x += f"<d:response><d:href>{href}</d:href><d:propstat><d:prop>{props}</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
        return (x + "</d:multistatus>").encode()

    def do_PROPFIND(self):
        Fake.log.append(("PROPFIND", self.path))
        if self.path == "/.well-known/caldav":
            return self._antwort(301, kopf={"Location": "/dav/"})
        if not self._ok():
            return
        self._body()
        p = self.path
        if p == "/dav/":
            return self._antwort(207, self._ms([(p, "<d:current-user-principal><d:href>/principals/tim/</d:href></d:current-user-principal>")]))
        if p == "/principals/tim/":
            return self._antwort(207, self._ms([(p, "<c:calendar-home-set><d:href>/cal/tim/</d:href></c:calendar-home-set>")]))
        if p == "/cal/tim/":
            return self._antwort(207, self._ms([(p, "<d:resourcetype><d:collection/></d:resourcetype>"),
                                                ("/cal/tim/privat/", "<d:resourcetype><d:collection/><c:calendar/></d:resourcetype><d:displayname>Familie</d:displayname><a:calendar-color>#FF2968FF</a:calendar-color><c:supported-calendar-component-set><c:comp name=\"VEVENT\"/></c:supported-calendar-component-set>")]))
        if p == "/cal/tim/privat/":
            teile = [(p, "<d:resourcetype><d:collection/><c:calendar/></d:resourcetype>")]
            teile += [(h, f"<d:getetag>{e}</d:getetag><d:resourcetype/>") for h, (e, _) in sorted(Fake.dateien.items())]
            return self._antwort(207, self._ms(teile))
        if p in Fake.dateien:
            return self._antwort(207, self._ms([(p, f"<d:getetag>{Fake.dateien[p][0]}</d:getetag>")]))
        self._antwort(404)

    def do_REPORT(self):
        if not self._ok():
            return
        hrefs = re.findall(r"<d:href>([^<]+)</d:href>", self._body())
        teile = []
        for h in hrefs:
            if h in Fake.dateien:
                e, t = Fake.dateien[h]
                teile.append((h, f"<d:getetag>{e}</d:getetag><c:calendar-data>{t.replace('&', '&amp;').replace('<', '&lt;')}</c:calendar-data>"))
        self._antwort(207, self._ms(teile))

    def do_PUT(self):
        if not self._ok():
            return
        t = self._body()
        p = urllib.parse.unquote(self.path)
        da = Fake.dateien.get(p)
        if self.headers.get("If-None-Match") == "*" and da:
            return self._antwort(412)
        if self.headers.get("If-Match") and (not da or da[0] != self.headers["If-Match"]):
            return self._antwort(412)
        Fake.zaehler[0] += 1
        e = f'"e{Fake.zaehler[0]}"'
        Fake.dateien[p] = (e, t)
        Fake.log.append(("PUT", p))
        self._antwort(201 if not da else 204, kopf={"ETag": e})

    def do_DELETE(self):
        if not self._ok():
            return
        p = urllib.parse.unquote(self.path)
        Fake.log.append(("DELETE", p))
        if Fake.dateien.pop(p, None) is None:
            return self._antwort(404)
        self._antwort(204)

    def do_GET(self):
        if self.path == "/abo.ics":
            t = ("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nX-WR-CALNAME:Feiertage\r\nBEGIN:VEVENT\r\nUID:neujahr@x\r\nDTSTART;VALUE=DATE:20270101\r\n"
                 "DTEND;VALUE=DATE:20270102\r\nSUMMARY:Neujahr\r\nRRULE:FREQ=YEARLY\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n").encode()
            return self._antwort(200, t, {"Content-Type": "text/calendar"})
        self._antwort(404)


class Kalender(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        t = self.tmp.name
        self.bin = os.path.join(t, "bin")
        os.makedirs(self.bin)
        # orchard-geheim als Attrappe: legt Werte in Dateien ab.
        with open(os.path.join(self.bin, "orchard-geheim"), "w") as f:
            f.write('#!/bin/sh\nd="$GEHEIM_ORDNER"; mkdir -p "$d"\ncase "$1" in setze) cat >"$d/$2";; lies) cat "$d/$2" 2>/dev/null || exit 1;; da) [ -f "$d/$2" ];; loesche) rm -f "$d/$2";; esac\n')
        os.chmod(os.path.join(self.bin, "orchard-geheim"), 0o755)
        self.env = dict(os.environ, XDG_DATA_HOME=os.path.join(t, "daten"), XDG_STATE_HOME=os.path.join(t, "zustand"), ORCHARD_LANG="de",
                        ORCHARD_ZEITZONE="Europe/Berlin", ORCHARD_JETZT="2026-12-24T10:00", GEHEIM_ORDNER=os.path.join(t, "geheim"),
                        PATH=self.bin + os.pathsep + os.environ.get("PATH", ""))

    def tearDown(self):
        self.tmp.cleanup()

    def ruf(self, befehl, auftrag=None, ok=True):
        r = subprocess.run([sys.executable, HELFER, befehl, "-"], input=json.dumps(auftrag or {}), capture_output=True, text=True, env=self.env, timeout=60)
        o = json.loads(r.stdout.strip().splitlines()[-1])
        if ok:
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return o

    def termine(self, von, bis):
        return self.ruf("termine", {"von": von, "bis": bis})["termine"]

    def test_vorgabe_kalender(self):
        k = self.ruf("kalender")["kalender"]
        self.assertEqual(sorted(x["id"] for x in k), ["erinnerungen", "privat"])
        self.assertEqual(self.ruf("kalender")["zone"], "Europe/Berlin")

    def test_einfach_und_ganztaegig(self):
        self.ruf("speichere", {"kalender": "privat", "titel": "Zahnarzt", "ort": "Praxis; Raum 2", "beginn": "2026-12-28T14:00", "ende": "2026-12-28T14:30", "erinnerung": [30]})
        self.ruf("speichere", {"kalender": "privat", "titel": "Urlaub", "ganztag": True, "beginn": "2026-12-29", "ende": "2027-01-02"})
        l = self.termine("2026-12-28", "2027-01-05")
        self.assertEqual([(t["titel"], t["beginn"], t["ende"]) for t in l],
                         [("Zahnarzt", "2026-12-28T14:00", "2026-12-28T14:30"), ("Urlaub", "2026-12-29", "2027-01-02")])
        self.assertEqual(l[0]["ort"], "Praxis; Raum 2")
        self.assertEqual(l[0]["erinnerung"], [30])
        # Mehrtägig: auch mitten im Zeitraum sichtbar
        self.assertEqual([t["titel"] for t in self.termine("2026-12-31", "2027-01-01")], ["Urlaub"])
        # Datei ist gültiges iCalendar mit Zeitzone
        n = os.path.join(self.env["XDG_DATA_HOME"], "orchard", "kalender", "privat", l[0]["datei"])
        text = open(n).read()
        self.assertIn("BEGIN:VTIMEZONE", text)
        self.assertIn("DTSTART;TZID=Europe/Berlin:20261228T140000", text)
        self.assertIn("LOCATION:Praxis\\; Raum 2", text)
        self.assertIn("TRIGGER:-PT30M", text)

    def test_wiederholungen(self):
        def lauf(regel, start="2026-01-05T09:00", von="2026-01-01", bis="2026-04-01"):
            self.ruf("speichere", {"kalender": "privat", "titel": "R", "beginn": start, "ende": start[:-5] + "10:00", "regel": regel})
            l = [t["beginn"][:10] for t in self.termine(von, bis)]
            for d in os.listdir(os.path.join(self.env["XDG_DATA_HOME"], "orchard", "kalender", "privat")):
                if d.endswith(".ics"):
                    os.remove(os.path.join(self.env["XDG_DATA_HOME"], "orchard", "kalender", "privat", d))
            return l
        self.assertEqual(lauf({"freq": "DAILY", "anzahl": 3}), ["2026-01-05", "2026-01-06", "2026-01-07"])
        self.assertEqual(lauf({"freq": "WEEKLY", "tage": ["MO", "FR"], "bis": "2026-01-16"}), ["2026-01-05", "2026-01-09", "2026-01-12", "2026-01-16"])
        self.assertEqual(lauf({"freq": "WEEKLY", "intervall": 2, "anzahl": 3}), ["2026-01-05", "2026-01-19", "2026-02-02"])
        self.assertEqual(lauf({"freq": "MONTHLY", "anzahl": 3}, start="2026-01-31T09:00"), ["2026-01-31", "2026-03-31"])
        self.assertEqual(lauf({"freq": "YEARLY"}, start="2024-02-29T09:00", von="2027-06-01", bis="2028-06-01"), ["2028-02-29"])
        # Roh-Regeln wie von anderen Programmen: zweiter Dienstag, letzter Freitag, Werktage
        for roh, erwartet in (("FREQ=MONTHLY;BYDAY=2TU", ["2026-01-13", "2026-02-10", "2026-03-10"]),
                              ("FREQ=MONTHLY;BYDAY=-1FR", ["2026-01-30", "2026-02-27", "2026-03-27"]),
                              ("FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1", ["2026-01-30", "2026-02-27", "2026-03-31"])):
            self.assertEqual(lauf({"roh": roh, "unveraendert": True}, start="2026-01-13T09:00" if "2TU" in roh else "2026-01-30T09:00")[:3], erwartet[:3] if "2TU" in roh else erwartet, roh)

    def test_sommerzeit_bleibt_wanduhr(self):
        self.ruf("speichere", {"kalender": "privat", "titel": "Chor", "beginn": "2026-03-23T19:00", "ende": "2026-03-23T20:00", "regel": {"freq": "WEEKLY", "anzahl": 3}})
        self.assertEqual([t["beginn"] for t in self.termine("2026-03-20", "2026-04-10")], ["2026-03-23T19:00", "2026-03-30T19:00", "2026-04-06T19:00"])

    def test_vorkommen_aendern_und_loeschen(self):
        uid = self.ruf("speichere", {"kalender": "privat", "titel": "Team", "beginn": "2026-12-28T10:00", "ende": "2026-12-28T11:00", "regel": {"freq": "DAILY", "anzahl": 5}})["uid"]
        l = self.termine("2026-12-28", "2027-01-05")
        self.assertEqual(len(l), 5)
        # Nur dieses verschieben
        self.ruf("speichere", {"kalender": "privat", "uid": uid, "instanz": l[1]["instanz"], "umfang": "dieses", "titel": "Team spät", "beginn": "2026-12-29T15:00", "ende": "2026-12-29T16:00"})
        l = self.termine("2026-12-28", "2027-01-05")
        self.assertEqual([(t["titel"], t["beginn"][11:]) for t in l][1], ("Team spät", "15:00"))
        self.assertEqual(len(l), 5)
        # Eins löschen
        self.ruf("loesche", {"kalender": "privat", "uid": uid, "instanz": l[2]["instanz"], "umfang": "dieses"})
        self.assertEqual([t["beginn"][:10] for t in self.termine("2026-12-28", "2027-01-05")], ["2026-12-28", "2026-12-29", "2026-12-31", "2027-01-01"])
        # Alle folgenden ab 31.: neue Reihe mit neuer Uhrzeit
        l = self.termine("2026-12-28", "2027-01-05")
        self.ruf("speichere", {"kalender": "privat", "uid": uid, "instanz": l[2]["instanz"], "umfang": "folgende", "titel": "Team neu", "beginn": "2026-12-31T08:00", "ende": "2026-12-31T09:00"})
        l = self.termine("2026-12-28", "2027-01-05")
        self.assertEqual([(t["titel"], t["beginn"]) for t in l], [("Team", "2026-12-28T10:00"), ("Team spät", "2026-12-29T15:00"), ("Team neu", "2026-12-31T08:00"), ("Team neu", "2027-01-01T08:00")])
        # Ganze Reihe über ein Vorkommen verschieben (+1 Stunde)
        alt = [t for t in l if t["titel"] == "Team"][0]
        self.ruf("speichere", {"kalender": "privat", "uid": uid, "instanz": alt["instanz"], "umfang": "alle", "titel": "Team", "beginn": "2026-12-28T11:00", "ende": "2026-12-28T12:00"})
        self.assertEqual(self.termine("2026-12-28", "2026-12-29")[0]["beginn"], "2026-12-28T11:00")
        # Ganze Reihe löschen
        self.ruf("loesche", {"kalender": "privat", "uid": uid})
        self.assertEqual([t["titel"] for t in self.termine("2026-12-28", "2027-01-05")], ["Team neu", "Team neu"])

    def test_kalender_wechseln_und_nur_lesen(self):
        kid = self.ruf("kalender_neu", {"name": "Arbeit", "farbe": "#22c55e"})["id"]
        uid = self.ruf("speichere", {"kalender": "privat", "titel": "X", "beginn": "2026-12-28T10:00", "ende": "2026-12-28T11:00"})["uid"]
        self.ruf("speichere", {"kalender": kid, "vonKalender": "privat", "uid": uid, "titel": "X", "beginn": "2026-12-28T10:00", "ende": "2026-12-28T11:00"})
        l = self.termine("2026-12-28", "2026-12-29")
        self.assertEqual([(t["kalender"], t["farbe"]) for t in l], [(kid, "#22c55e")])
        self.ruf("kalender_aendere", {"id": kid, "name": "Büro"})
        self.assertIn("Büro", [k["name"] for k in self.ruf("kalender")["kalender"]])
        self.ruf("kalender_loesche", {"id": kid})
        self.assertEqual(self.termine("2026-12-28", "2026-12-29"), [])

    def test_aufgaben(self):
        uid = self.ruf("aufgabe", {"liste": "erinnerungen", "titel": "Müll rausbringen", "faellig": "2026-12-24T18:00", "prioritaet": 1})["uid"]
        self.ruf("aufgabe", {"liste": "erinnerungen", "titel": "Geschenke"})
        a = self.ruf("aufgaben")["aufgaben"]
        self.assertEqual([(x["titel"], x["faellig"], x["prioritaet"], x["erledigt"]) for x in a],
                         [("Müll rausbringen", "2026-12-24T18:00", 1, False), ("Geschenke", "", 0, False)])
        self.ruf("erledigt", {"liste": "erinnerungen", "uid": uid, "an": True})
        a = self.ruf("aufgaben")["aufgaben"]
        self.assertEqual([(x["titel"], x["erledigt"]) for x in a], [("Geschenke", False), ("Müll rausbringen", True)])
        self.assertEqual(len(self.ruf("aufgaben", {"erledigte": False})["aufgaben"]), 1)
        self.ruf("aufgabe", {"liste": "privat", "titel": "falsch"}, ok=False)
        self.ruf("aufgabe_loesche", {"liste": "erinnerungen", "uid": uid})
        self.assertEqual(len(self.ruf("aufgaben")["aufgaben"]), 1)

    def test_plan_und_ueberblick(self):
        self.ruf("speichere", {"kalender": "privat", "titel": "Essen", "beginn": "2026-12-24T19:00", "ende": "2026-12-24T21:00", "erinnerung": [60, 0]})
        self.ruf("aufgabe", {"liste": "erinnerungen", "titel": "Kerzen", "faellig": "2026-12-24T17:00"})
        plan = json.load(open(os.path.join(self.env["XDG_STATE_HOME"], "orchard", "erinnerungen.json")))
        self.assertEqual([(x["art"], x["titel"]) for x in plan["liste"]], [("aufgabe", "Kerzen"), ("termin", "Essen"), ("termin", "Essen")])
        self.assertEqual(plan["liste"][1]["text"], "19:00")
        u = self.ruf("ueberblick")
        self.assertEqual([t["titel"] for t in u["termine"]], ["Essen"])
        self.assertIn("2026-12-24", u["tage"])
        self.assertEqual((u["aufgabenHeute"], u["aufgabenOffen"]), (1, 1))
        self.assertEqual(u["zahl"]["2026-12-24"], 1)
        self.assertEqual(u["faellig"], {"2026-12-24": 1})

    def test_suche(self):
        self.ruf("speichere", {"kalender": "privat", "titel": "Yoga im Park", "beginn": "2026-12-21T07:00", "ende": "2026-12-21T08:00", "regel": {"freq": "WEEKLY"}})
        self.ruf("speichere", {"kalender": "privat", "titel": "Alt", "notiz": "yoga matte", "beginn": "2026-06-01T07:00", "ende": "2026-06-01T08:00"})
        s = self.ruf("suche", {"text": "YOGA"})
        self.assertEqual([(t["titel"], t["beginn"][:10]) for t in s["termine"]], [("Yoga im Park", "2026-12-28"), ("Alt", "2026-06-01")])

    def test_import_export(self):
        ics = os.path.join(self.tmp.name, "Schule.ics")
        with open(ics, "w") as f:
            f.write("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VTIMEZONE\r\nTZID:W. Europe Standard Time\r\nEND:VTIMEZONE\r\n"
                    "BEGIN:VEVENT\r\nUID:a1\r\nDTSTART;TZID=W. Europe Standard Time:20270111T080000\r\nDTEND;TZID=W. Europe Standard Time:20270111T09"
                    "\r\n 3000\r\nSUMMARY:Mathe\\, Raum 4\r\nRRULE:FREQ=WEEKLY;COUNT=2\r\nEXDATE;TZID=W. Europe Standard Time:20270118T080000\r\nEND:VEVENT\r\n"
                    "BEGIN:VEVENT\r\nUID:a2\r\nDTSTART:20270112T120000Z\r\nDURATION:PT45M\r\nSUMMARY:Sport\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n")
        o = self.ruf("import", {"datei": ics})
        self.assertEqual(o["anzahl"], 2)
        l = self.termine("2027-01-10", "2027-01-25")
        self.assertEqual([(t["titel"], t["beginn"], t["ende"]) for t in l],
                         [("Mathe, Raum 4", "2027-01-11T08:00", "2027-01-11T09:30"), ("Sport", "2027-01-12T13:00", "2027-01-12T13:45")])
        ziel = self.ruf("export", {"kalender": o["kalender"], "datei": self.tmp.name})["datei"]
        self.assertTrue(ziel.endswith("Schule.ics") or ziel.endswith("Schule 2.ics"))
        text = open(ziel).read()
        self.assertEqual(text.count("BEGIN:VEVENT"), 2)
        self.assertIn("X-WR-CALNAME:Schule", text)
        self.ruf("import", {"datei": "/gibt/es/nicht.ics"}, ok=False)

    def test_zonen(self):
        z = self.ruf("versatz", {"zonen": ["Asia/Tokyo", "Asia/Kolkata", "Quatsch/Zone"]})
        self.assertEqual(z["zonen"]["Asia/Tokyo"]["versatz"], 540)
        self.assertEqual(z["zonen"]["Asia/Kolkata"]["versatz"], 330)
        self.assertNotIn("Quatsch/Zone", z["zonen"])
        self.assertTrue(any(x["zone"] == "America/New_York" for x in self.ruf("zonen", {"suche": "new york"})["zonen"]))

    def test_caldav_abgleich(self):
        Fake.dateien = {"/cal/tim/privat/s1.ics": ('"s1"', "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\nUID:s1\r\nDTSTART:20261228T090000Z\r\nDTEND:20261228T100000Z\r\nSUMMARY:Vom Server\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n")}
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Fake)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            url = f"http://127.0.0.1:{server.server_port}/"
            o = self.ruf("konto_neu", {"art": "caldav", "name": "Server", "url": url, "benutzer": "tim", "passwort": "falsch"}, ok=False)
            self.assertIn("Passwort", o["fehler"])
            o = self.ruf("konto_neu", {"art": "caldav", "name": "Server", "url": url, "benutzer": "tim", "passwort": "geheim1"})
            self.assertEqual((o["kalender"], o["geholt"]), (1, 1))
            # Passwort nie im Klartext in den Daten
            for w, _, fs in os.walk(self.env["XDG_DATA_HOME"]):
                for f in fs:
                    self.assertNotIn("geheim1", open(os.path.join(w, f), errors="replace").read(), f)
            k = [x for x in self.ruf("kalender")["kalender"] if x.get("konto")][0]
            self.assertEqual((k["name"], k["farbe"]), ("Familie", "#FF2968"))
            self.assertEqual([t["titel"] for t in self.termine("2026-12-28", "2026-12-29")], ["Vom Server"])
            # Hier anlegen → dort
            uid = self.ruf("speichere", {"kalender": k["id"], "titel": "Von hier", "beginn": "2026-12-29T10:00", "ende": "2026-12-29T11:00"})["uid"]
            self.ruf("abgleich")
            self.assertTrue(any("Von hier" in t for _, t in Fake.dateien.values()))
            # Dort geändert → hier
            e, t = Fake.dateien["/cal/tim/privat/s1.ics"]
            Fake.dateien["/cal/tim/privat/s1.ics"] = ('"s1b"', t.replace("Vom Server", "Geändert"))
            # Hier löschen → dort weg
            self.ruf("loesche", {"kalender": k["id"], "uid": uid})
            o = self.ruf("abgleich")
            self.assertEqual(o["fehlerListe"], [])
            self.assertFalse(any("Von hier" in t for _, t in Fake.dateien.values()))
            self.assertEqual([t["titel"] for t in self.termine("2026-12-28", "2026-12-30")], ["Geändert"])
            # Dort gelöscht → hier weg
            Fake.dateien.clear()
            self.ruf("abgleich")
            self.assertEqual(self.termine("2026-12-28", "2026-12-30"), [])
            # Abo (nur lesen)
            o = self.ruf("konto_neu", {"art": "abo", "name": "Feiertage", "url": url + "abo.ics"})
            l = self.termine("2027-01-01", "2027-01-02")
            self.assertEqual([(t["titel"], t["nurLesen"]) for t in l], [("Neujahr", True)])
            abo = l[0]["kalender"]
            self.ruf("speichere", {"kalender": abo, "titel": "x", "beginn": "2027-01-03T10:00"}, ok=False)
            # Konto entfernen: Kalender und Passwort weg
            sk = [x for x in self.ruf("konten")["konten"] if x["name"] == "Server"][0]
            self.ruf("konto_loesche", {"id": sk["id"]})
            self.assertFalse(any(x.get("konto") == sk["id"] for x in self.ruf("kalender")["kalender"]))
            self.assertFalse(os.path.exists(os.path.join(self.env["GEHEIM_ORDNER"], "kalender-" + sk["id"])))
        finally:
            server.shutdown()

    def test_nur_https(self):
        o = self.ruf("konto_neu", {"art": "caldav", "url": "http://beispiel.invalid/dav", "benutzer": "a", "passwort": "b"}, ok=False)
        self.assertIn("https", o["fehler"])


if __name__ == "__main__":
    unittest.main()
