"""Prüft bin/orchard-mail gegen Attrappen auf 127.0.0.1 (tests/mail_attrappe.py). Kein echtes Konto, kein Netz."""
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HIER)
import mail_attrappe  # noqa: E402

PROGRAMM = os.path.join(HIER, "..", "bin", "orchard-mail")


def mail(betreff, von="Anna Beispiel <anna@example.net>", an="tim@example.org", text="Hallo Tim,\nwie geht's?", kopf="", html=None, anhang=None):
    if html or anhang:
        g = "GRENZE42"
        teile = ["--%s\r\nContent-Type: text/plain; charset=utf-8\r\n\r\n%s\r\n" % (g, text)]
        if html:
            teile.append("--%s\r\nContent-Type: text/html; charset=utf-8\r\n\r\n%s\r\n" % (g, html))
        if anhang:
            import base64
            teile.append('--%s\r\nContent-Type: application/pdf\r\nContent-Disposition: attachment; filename="%s"\r\nContent-Transfer-Encoding: base64\r\n\r\n%s\r\n' % (
                g, anhang[0], base64.b64encode(anhang[1]).decode()))
        art = "multipart/mixed" if anhang else "multipart/alternative"
        koerper = "".join(teile) + "--%s--\r\n" % g
        ct = '%s; boundary="%s"' % (art, g)
    else:
        koerper, ct = text.replace("\n", "\r\n"), "text/plain; charset=utf-8"
    k = "From: %s\r\nTo: %s\r\nSubject: %s\r\nDate: Thu, 24 Dec 2026 10:00:00 +0100\r\nMessage-ID: <%s@example.net>\r\n%sMIME-Version: 1.0\r\nContent-Type: %s\r\n\r\n" % (
        von, an, betreff, abs(hash(betreff + kopf)), kopf, ct)
    return (k + koerper).encode("utf-8")


class MailTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        heim = cls.tmp + "/heim"
        os.makedirs(heim + "/bin")
        geheim = heim + "/bin/orchard-geheim"
        with open(geheim, "w") as f:
            f.write('#!/bin/sh\nd="$HOME/geheim"; mkdir -p "$d"; case $1 in setze) cat >"$d/$2";; lies) cat "$d/$2" 2>/dev/null || exit 1;; da) [ -f "$d/$2" ];; loesche) rm -f "$d/$2";; esac\n')
        os.chmod(geheim, 0o755)
        os.makedirs(cls.tmp + "/lauf")
        cls.umg = dict(os.environ, HOME=heim, XDG_CONFIG_HOME=heim + "/.config", XDG_DATA_HOME=heim + "/.local/share", XDG_CACHE_HOME=heim + "/.cache",
                       XDG_STATE_HOME=heim + "/.local/state", XDG_RUNTIME_DIR=cls.tmp + "/lauf", ORCHARD_GEHEIM=geheim, ORCHARD_LANG="de",
                       ORCHARD_MAIL_KEIN_SYSTEMD="1", ORCHARD_MAIL_FRIST="5", PATH=heim + "/bin:" + os.environ.get("PATH", ""))
        cls.heim = heim
        cls.d, cls.ip, cls.sp, cls.stopp = mail_attrappe.starte()
        cls.d.einwerfen("INBOX", mail("Erste Mail"), ["\\Seen"])
        cls.d.einwerfen("INBOX", mail("Treffen morgen", text="Treffen um 10?\nhttps://example.net/plan"))
        cls.d.einwerfen("INBOX", mail("Re: Treffen morgen", von="Bert <bert@example.net>", kopf="In-Reply-To: <%s@example.net>\r\nReferences: <%s@example.net>\r\n" % (
            abs(hash("Treffen morgen")), abs(hash("Treffen morgen")))))
        cls.d.einwerfen("INBOX", mail("Newsletter", html='<p onclick="x()">Hallo <b>Welt</b><script>alert(1)</script><img src="https://tracker.example/p.gif"><span style="display:none">versteckt</span><a href="javascript:alert(1)">böse</a><a href="https://example.net">gut</a></p>'))
        cls.d.einwerfen("INBOX", mail("Rechnung", anhang=("rechnung.pdf", b"%PDF-1.4 fake")))

    @classmethod
    def tearDownClass(cls):
        cls.stopp()

    def lauf(self, befehl, daten=None, code=0):
        e = subprocess.run([sys.executable, PROGRAMM, befehl, "-"], input=json.dumps(daten or {}), capture_output=True, text=True, env=self.umg, timeout=60)
        self.assertEqual(e.returncode, code, e.stdout + e.stderr)
        self.assertNotIn("geheim-123", e.stdout + e.stderr)
        return [json.loads(z) for z in e.stdout.splitlines() if z.strip()]

    def letzte(self, zeilen, schluessel):
        return [z for z in zeilen if schluessel in z][-1]

    def angaben(self, pw="geheim-123"):
        return {"adresse": "tim@example.org", "absender": "Tim Test", "name": "Test", "passwort": pw, "vorlage": "andere",
                "imap": {"host": "127.0.0.1", "port": self.ip, "sicherheit": "keine"}, "smtp": {"host": "127.0.0.1", "port": self.sp, "sicherheit": "keine"}}

    def konto(self):
        if not getattr(MailTest, "kid", None):
            z = self.lauf("konto_neu", self.angaben())
            MailTest.kid = self.letzte(z, "konto")["konto"]["id"]
            self.lauf("abgleich", {})
        return MailTest.kid

    def liste(self, **d):
        return self.letzte(self.lauf("liste", d), "liste")["liste"]

    def test_01_falsches_passwort(self):
        z = self.lauf("konto_pruefen", self.angaben("falsch"), code=1)
        self.assertIn("Anmeldung abgelehnt", z[-1]["fehler"])

    def test_02_unverschluesselt_nur_lokal(self):
        a = self.angaben()
        a["imap"] = dict(a["imap"], host="mail.example.org")
        z = self.lauf("konto_pruefen", a, code=1)
        self.assertIn("Ohne Verschlüsselung", z[-1]["fehler"])

    def test_03_konto_und_ordner(self):
        kid = self.konto()
        konten = self.letzte(self.lauf("konten"), "konten")["konten"]
        self.assertEqual(len(konten), 1)
        rollen = {o["name"]: o["rolle"] for o in konten[0]["ordner"]}
        self.assertEqual(rollen["INBOX"], "eingang")
        self.assertEqual(rollen["Sent"], "gesendet")
        self.assertEqual(rollen["Trash"], "papierkorb")
        self.assertEqual(rollen["Archiv"], "archiv")
        # Passwort nur im Schlüsselbund, nie in der Kontodatei
        roh = open(self.heim + "/.config/orchard/mail/konten.json").read()
        self.assertNotIn("geheim-123", roh)
        self.assertEqual(open(self.heim + "/geheim/mail-" + kid).read(), "geheim-123")

    def test_04_liste_und_unterhaltungen(self):
        self.konto()
        l = self.liste(ansicht="eingang")
        betreffe = [x["betreff"] for x in l]
        self.assertIn("Newsletter", betreffe)
        treffen = [x for x in l if "Treffen" in x["betreff"]]
        self.assertEqual(len(treffen), 1, "Antwort und Original sind eine Unterhaltung")
        self.assertEqual(treffen[0]["anzahl"], 2)
        rechnung = next(x for x in l if x["betreff"] == "Rechnung")
        self.assertTrue(rechnung["anhang"])
        erste = next(x for x in l if x["betreff"] == "Erste Mail")
        self.assertTrue(erste["gelesen"])
        self.assertIn("wie geht", erste["vorschau"])

    def test_05_html_sicher(self):
        kid = self.konto()
        x = next(x for x in self.liste(ansicht="eingang") if x["betreff"] == "Newsletter")
        n = self.letzte(self.lauf("nachricht", {"konto": kid, "ordner": "INBOX", "uid": x["u"]}), "nachricht")["nachricht"]
        h = n["html"]
        self.assertIn("<b>Welt</b>", h)
        for boese in ("script", "onclick", "javascript", "tracker.example", "versteckt", "alert"):
            self.assertNotIn(boese, h)
        self.assertIn('href="https://example.net"', h)
        self.assertEqual(n["fremdeBilder"], 1)

    def test_06_text_mit_links(self):
        kid = self.konto()
        x = next(x for x in self.liste(ansicht="eingang", flach=True) if x["betreff"] == "Treffen morgen")
        n = self.letzte(self.lauf("nachricht", {"konto": kid, "ordner": "INBOX", "uid": x["u"]}), "nachricht")["nachricht"]
        self.assertEqual(n["art"], "text")
        self.assertIn('<a href="https://example.net/plan">', n["html"])

    def test_07_markieren(self):
        kid = self.konto()
        x = next(x for x in self.liste(ansicht="eingang") if x["betreff"] == "Newsletter")
        self.lauf("markiere", {"eintraege": [x], "flag": "gelesen", "an": True})
        self.lauf("markiere", {"eintraege": [x], "flag": "markiert", "an": True})
        flags = next(m["flags"] for m in self.d.ordner["INBOX"].mails if m["uid"] == x["u"])
        self.assertIn("\\Seen", flags)
        self.assertIn("\\Flagged", flags)
        self.assertIn("Newsletter", [y["betreff"] for y in self.liste(ansicht="markiert")])
        self.assertEqual(self.liste(ansicht="eingang", text="newsletter")[0]["k"], kid)

    def test_07b_filter(self):
        # Filterleiste der App: nur mit Anhang, nur markierte, nur ungelesene; Ansicht bleibt dieselbe
        self.konto()
        anhang = [x["betreff"] for x in self.liste(ansicht="eingang", nurAnhang=True)]
        self.assertEqual(anhang, ["Rechnung"])
        markiert = [x["betreff"] for x in self.liste(ansicht="eingang", nurMarkiert=True)]
        self.assertEqual(markiert, ["Newsletter"])
        ungelesen = [x["betreff"] for x in self.liste(ansicht="eingang", nurUngelesen=True, flach=True)]
        self.assertNotIn("Erste Mail", ungelesen)
        self.assertNotIn("Newsletter", ungelesen)
        # Schnittstelle des Assistenten unverändert: liste ohne neue Felder liefert alles
        self.assertGreaterEqual(len(self.liste(ansicht="eingang", flach=True)), 5)

    def test_08_anhang_sichern(self):
        kid = self.konto()
        x = next(x for x in self.liste(ansicht="eingang") if x["betreff"] == "Rechnung")
        n = self.letzte(self.lauf("nachricht", {"konto": kid, "ordner": "INBOX", "uid": x["u"]}), "nachricht")["nachricht"]
        self.assertEqual([a["name"] for a in n["anhaenge"]], ["rechnung.pdf"])
        ziel = self.tmp + "/ablage"
        p = self.letzte(self.lauf("anhang", {"konto": kid, "ordner": "INBOX", "uid": x["u"], "teil": n["anhaenge"][0]["teil"], "ziel": ziel}), "pfad")["pfad"]
        self.assertEqual(open(p, "rb").read(), b"%PDF-1.4 fake")
        p2 = self.letzte(self.lauf("anhang", {"konto": kid, "ordner": "INBOX", "uid": x["u"], "teil": n["anhaenge"][0]["teil"], "ziel": ziel}), "pfad")["pfad"]
        self.assertNotEqual(p, p2, "nie überschreiben")

    def test_09_antworten_und_senden(self):
        kid = self.konto()
        x = next(x for x in self.liste(ansicht="eingang", flach=True) if x["betreff"] == "Treffen morgen")
        v = self.letzte(self.lauf("vorbereiten", {"konto": kid, "ordner": "INBOX", "uid": x["u"], "art": "antwort"}), "vorlage")["vorlage"]
        self.assertEqual(v["betreff"], "Re: Treffen morgen")
        self.assertIn("anna@example.net", v["an"])
        self.assertIn("> Treffen um 10?", v["text"])
        datei = self.tmp + "/plan.txt"
        open(datei, "w").write("Plan")
        self.lauf("senden", dict(v, text="Ja, passt!" + v["text"], anhaenge=[datei], bcc="geheim@example.net"))
        g = self.d.gesendet[-1]
        self.assertEqual(sorted(g["an"]), ["anna@example.net", "geheim@example.net"])
        self.assertIn(b"In-Reply-To: <", g["roh"])
        self.assertIn(b"From: Tim Test <tim@example.org>", g["roh"])
        self.assertNotIn(b"Bcc", g["roh"])
        self.assertIn(b'filename="plan.txt"', g["roh"])
        self.assertEqual(len(self.d.ordner["Sent"].mails), 1, "Kopie in Gesendet")
        flags = next(m["flags"] for m in self.d.ordner["INBOX"].mails if m["uid"] == x["u"])
        self.assertIn("\\Answered", flags)
        w = self.letzte(self.lauf("vorbereiten", {"konto": kid, "ordner": "INBOX", "uid": next(y for y in self.liste(ansicht="eingang") if y["betreff"] == "Rechnung")["u"], "art": "weiter"}), "vorlage")["vorlage"]
        self.assertEqual(w["betreff"], "Fwd: Rechnung")
        self.assertEqual([os.path.basename(a) for a in w["anhaenge"]], ["rechnung.pdf"])

    def test_09b_formatiert_senden(self):
        import email
        import email.policy
        kid = self.konto()
        x = next(x for x in self.liste(ansicht="eingang", flach=True) if x["betreff"] == "Treffen morgen")
        v = self.letzte(self.lauf("vorbereiten", {"konto": kid, "ordner": "INBOX", "uid": x["u"], "art": "antwort"}), "vorlage")["vorlage"]
        text = ("Hallo **Anna**, das ist *wichtig*.\n- eins\n- zwei <b>roh</b>\n"
                "[Plan](https://example.net/a?b=1&c=2) und [böse](javascript:alert(1)) <script>x()</script>\n" + v["text"])
        self.lauf("senden", dict(v, text=text, format="formatiert"))
        m = email.message_from_bytes(self.d.gesendet[-1]["roh"], policy=email.policy.default)
        self.assertEqual(m.get_content_type(), "multipart/alternative")
        klar = m.get_body(("plain",)).get_content()
        h = m.get_body(("html",)).get_content()
        self.assertIn("*Anna*", klar)
        self.assertIn("Plan <https://example.net/a?b=1&c=2>", klar)
        self.assertIn("<b>Anna</b>", h)
        self.assertIn("<i>wichtig</i>", h)
        self.assertIn("<li>eins</li>", h)
        self.assertIn('<a href="https://example.net/a?b=1&amp;c=2">Plan</a>', h)
        self.assertIn("&lt;b&gt;roh&lt;/b&gt;", h, "Nutzer-HTML bleibt Text")
        self.assertNotIn("<script", h)
        self.assertNotIn('href="javascript', h)
        self.assertIn("<blockquote", h, "Antwort zitiert formatiert")
        self.assertIn("Treffen um 10?", h.split("<blockquote", 1)[1])
        # Einstellung „reiner Text“ und kein Format aus der App → nur Text
        os.makedirs(self.umg["XDG_CONFIG_HOME"] + "/orchard", exist_ok=True)
        with open(self.umg["XDG_CONFIG_HOME"] + "/orchard/einstellungen.json", "w") as f:
            json.dump({"mail": {"format": "text"}}, f)
        try:
            self.lauf("senden", {"konto": kid, "an": "anna@example.net", "betreff": "Nur Text", "text": "**so** bleibt es"})
        finally:
            os.remove(self.umg["XDG_CONFIG_HOME"] + "/orchard/einstellungen.json")
        m = email.message_from_bytes(self.d.gesendet[-1]["roh"], policy=email.policy.default)
        self.assertEqual(m.get_content_type(), "text/plain")
        self.assertIn("**so** bleibt es", m.get_content())
        # Mit Anhang: mixed, darin die Alternative
        datei = self.tmp + "/notiz.txt"
        open(datei, "w").write("x")
        self.lauf("senden", {"konto": kid, "an": "anna@example.net", "betreff": "Mit Anhang", "text": "**fett**", "format": "formatiert", "anhaenge": [datei]})
        m = email.message_from_bytes(self.d.gesendet[-1]["roh"], policy=email.policy.default)
        self.assertEqual(m.get_content_type(), "multipart/mixed")
        self.assertIn("<b>fett</b>", m.get_body(("html",)).get_content())

    def test_10_falscher_empfaenger(self):
        kid = self.konto()
        z = self.lauf("senden", {"konto": kid, "an": "kein-at-zeichen", "betreff": "x", "text": "y"}, code=1)
        self.assertIn("Adresse stimmt nicht", z[-1]["fehler"])

    def test_11_entwuerfe(self):
        kid = self.konto()
        i = self.letzte(self.lauf("entwurf_sichern", {"konto": kid, "an": "x@example.net", "betreff": "Halb fertig", "text": "…"}), "id")["id"]
        e = self.letzte(self.lauf("entwuerfe"), "entwuerfe")["entwuerfe"]
        self.assertEqual(e[0]["betreff"], "Halb fertig")
        self.lauf("entwurf_sichern", {"id": i, "konto": kid, "betreff": "Fertiger"})
        self.assertEqual(self.letzte(self.lauf("entwuerfe"), "entwuerfe")["entwuerfe"][0]["betreff"], "Fertiger")
        self.lauf("entwurf_loeschen", {"id": i})
        self.assertEqual(self.letzte(self.lauf("entwuerfe"), "entwuerfe")["entwuerfe"], [])

    def test_12_archiv_und_papierkorb(self):
        kid = self.konto()
        x = next(x for x in self.liste(ansicht="eingang") if x["betreff"] == "Erste Mail")
        self.lauf("verschiebe", {"eintraege": [x], "ziel": "archiv"})
        self.assertEqual(len(self.d.ordner["Archiv"].mails), 1)
        self.assertNotIn("Erste Mail", [y["betreff"] for y in self.liste(ansicht="eingang")])
        a = self.liste(ansicht="ordner", konto=kid, ordner="Archiv")[0]
        self.lauf("verschiebe", {"eintraege": [a], "ziel": "papierkorb"})
        self.assertEqual(len(self.d.ordner["Trash"].mails), 1)
        p = self.liste(ansicht="ordner", konto=kid, ordner="Trash")[0]
        self.lauf("verschiebe", {"eintraege": [p], "ziel": "papierkorb"})
        self.assertEqual(len(self.d.ordner["Trash"].mails), 0, "im Papierkorb heißt Löschen endgültig")

    def test_13_adressen(self):
        self.konto()
        a = self.letzte(self.lauf("adressen", {"text": "ann"}), "adressen")["adressen"]
        self.assertEqual(a[0]["adresse"], "anna@example.net")

    def test_14_abruf_meldet_nur_neues(self):
        self.konto()
        ablage = self.heim + "/bin/notify-send"
        protokoll = self.tmp + "/meldungen"
        with open(ablage, "w") as f:
            f.write('#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s"\n' % protokoll)
        os.chmod(ablage, 0o755)
        self.lauf("abruf", {"jetzt": True})
        self.assertFalse(os.path.exists(protokoll), "bekannte Mails werden nicht gemeldet")
        self.d.einwerfen("INBOX", mail("Ganz neu", von="Clara <clara@example.net>"))
        z = self.lauf("abruf", {})
        self.assertEqual(z[-1].get("uebersprungen"), "nicht_faellig")
        self.lauf("abruf", {"jetzt": True})
        self.assertIn("Clara", open(protokoll).read())
        self.assertIn("Ganz neu", open(protokoll).read())

    def test_15_abruf_aus(self):
        os.makedirs(self.heim + "/.config/orchard", exist_ok=True)
        with open(self.heim + "/.config/orchard/einstellungen.json", "w") as f:
            json.dump({"mail": {"abruf": 0}}, f)
        try:
            self.assertEqual(self.lauf("abruf", {"jetzt": True})[-1]["uebersprungen"], "aus")
            self.assertFalse(self.lauf("zeitgeber")[-1]["an"])
        finally:
            os.remove(self.heim + "/.config/orchard/einstellungen.json")

    def test_16_dienst_mit_idle(self):
        self.konto()
        p = subprocess.Popen([sys.executable, PROGRAMM, "dienst"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=self.umg)
        try:
            self.assertEqual(json.loads(p.stdout.readline())["ereignis"], "bereit")
            p.stdin.write(json.dumps({"n": 1, "befehl": "liste", "ansicht": "eingang"}) + "\n")
            p.stdin.flush()
            zeilen = []
            while True:
                z = json.loads(p.stdout.readline())
                zeilen.append(z)
                if z.get("n") == 1 and z.get("fertig"):
                    break
            self.assertTrue(any("liste" in z for z in zeilen))
            # Abruf vom Zeitgeber hält sich zurück, solange die App offen ist
            self.assertEqual(self.lauf("abruf", {"jetzt": True})[-1]["uebersprungen"], "app_offen")
            time.sleep(1.5)  # IDLE steht
            self.d.einwerfen("INBOX", mail("Per IDLE"))
            ende = time.time() + 15
            gefunden = False
            while time.time() < ende and not gefunden:
                z = json.loads(p.stdout.readline())
                gefunden = z.get("ereignis") == "geaendert"
            self.assertTrue(gefunden, "IDLE meldet die neue Mail")
            self.assertIn("Per IDLE", [x["betreff"] for x in self.liste(ansicht="eingang", flach=True)])
        finally:
            p.stdin.close()
            p.wait(timeout=10)

    def test_17_konto_loeschen(self):
        kid = self.konto()
        self.lauf("konto_loeschen", {"id": kid})
        self.assertEqual(self.letzte(self.lauf("konten"), "konten")["konten"], [])
        self.assertFalse(os.path.exists(self.heim + "/geheim/mail-" + kid))
        MailTest.kid = None


if __name__ == "__main__":
    unittest.main(verbosity=1)
