#!/usr/bin/env python3
"""Tests für bin/orchard-verbinden (Server im Netz, Cloud-Speicher). Nur Attrappen, nie ein echter Server.
Aufruf über tests/verbinden_test.sh (eigenes HOME im Wegwerf-Ordner)."""
import importlib.machinery
import importlib.util
import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import textwrap
import threading
import time
import unittest

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HELFER = os.path.join(WURZEL, "bin", "orchard-verbinden")
lader = importlib.machinery.SourceFileLoader("orchard_verbinden", HELFER)
V = importlib.util.module_from_spec(importlib.util.spec_from_loader("orchard_verbinden", lader))
lader.exec_module(V)

# gio: fragt wie das echte nach Benutzer, Domäne, Passwort; FAKE_GIO steuert, wie der „Server“ antwortet.
GIO = r'''
import os, sys, json
from urllib.parse import urlsplit, unquote
gvfs = os.path.join(os.environ["XDG_RUNTIME_DIR"], "gvfs")
log = os.environ["FAKE_LOG"]
with open(log, "a") as f:
    f.write(json.dumps(sys.argv[1:]) + "\n")
args = [a for a in sys.argv[1:] if a != "--"]
def ordner(url):
    t = urlsplit(url)
    teile = [x for x in t.path.split("/") if x]
    if t.scheme == "smb":
        return f"smb-share:server={t.hostname},share={unquote(teile[0])}" if teile else f"smb-server:server={t.hostname}"
    return f"{t.scheme}:host={t.hostname}"
def frage(text):
    sys.stdout.write(text); sys.stdout.flush()
    z = sys.stdin.readline()
    with open(log, "a") as f:
        f.write(json.dumps({"frage": text.strip(), "antwort_laenge": len(z.strip())}) + "\n")
    return z.rstrip("\n")
modus = os.environ.get("FAKE_GIO", "passwort")
if args[0] == "mount" and args[1] in ("--unmount", "-u"):
    try:
        os.rmdir(args[2]); sys.exit(0)
    except OSError:
        print("gio: not mounted", file=sys.stderr); sys.exit(2)
if args[0] == "mount":
    anonym = "--anonymous" in args
    url = args[-1]
    if modus == "aus":
        print(f"gio: {url}: Failed to mount Windows share: Connection refused", file=sys.stderr); sys.exit(2)
    if modus == "fehlt":
        print(f"gio: {url}: Location is not mountable", file=sys.stderr); sys.exit(2)
    if modus == "ohne-gvfs":
        print(f"gio: {url}: volume doesn’t implement mount", file=sys.stderr); sys.exit(2)
    if modus == "schluessel":
        print("The identity of the remote computer (host) is unknown.")
        print("[1] Log In Anyway"); print("[2] Cancel")
        frage("Choice: ")
        sys.exit(2)
    if not (modus == "anonym" and anonym):
        frage("User [tim]: ")
        frage("Domain [WORKGROUP]: ")
        pw = frage("Password: ")
        while pw != "richtig":
            pw = frage("Password: ")  # gvfs fragt bei falschem Passwort erneut
    os.makedirs(os.path.join(gvfs, ordner(url)), exist_ok=True)
    sys.exit(0)
if args[0] == "info":
    p = os.path.join(gvfs, ordner(args[-1]))
    if not os.path.isdir(p):
        print("gio: not mounted", file=sys.stderr); sys.exit(1)
    print("display name: x"); print("local path: " + p); sys.exit(0)
sys.exit(3)
'''

AVAHI = r'''
import os, sys
m = os.environ.get("FAKE_AVAHI", "gut")
if m == "dienst":
    print("Failed to create client object: Daemon not running", file=sys.stderr); sys.exit(1)
print("+;eth0;IPv4;NAS;_smb._tcp;local")
print("=;eth0;IPv6;NAS;_smb._tcp;local;nas.local;fe80::1%eth0;445;")
print("=;eth0;IPv4;NAS;_smb._tcp;local;nas.local;192.0.2.20;445;")
print("=;eth0;IPv4;Kiste\\032Zwei;_sftp-ssh._tcp;local;kiste.local;192.0.2.21;2222;")
print("=;eth0;IPv4;Drucker;_ipp._tcp;local;drucker.local;192.0.2.30;631;")
'''

GEHEIM = r'''
import os, sys
ordner = os.environ["FAKE_GEHEIM"]
tat, name = sys.argv[1], sys.argv[2]
p = os.path.join(ordner, name)
if tat == "setze":
    open(p, "w").write(sys.stdin.read())
elif tat == "lies":
    if not os.path.exists(p): sys.exit(1)
    sys.stdout.write(open(p).read())
elif tat == "da":
    sys.exit(0 if os.path.exists(p) else 1)
elif tat == "loesche":
    if os.path.exists(p): os.remove(p)
'''

# rclone: „obscure -“, „config create“ (Browser-Anmeldung) und „config reconnect“ (2FA-Code).
RCLONE = r'''
import os, sys, json, configparser, time
log = os.environ["FAKE_LOG"]
with open(log, "a") as f:
    f.write(json.dumps(sys.argv[1:]) + "\n")
konf = os.environ.get("RCLONE_CONFIG", "")
modus = os.environ.get("FAKE_RCLONE", "gut")
a = sys.argv[1:]
def lies():
    k = configparser.ConfigParser(interpolation=None); k.optionxform = str; k.read(konf); return k
def schreibe(k):
    with open(konf, "w") as f: k.write(f)
if a[:2] == ["obscure", "-"]:
    print("VERSTECKT" + str(len(sys.stdin.read().strip()))); sys.exit(0)
if a[:2] == ["config", "create"]:
    name, typ = a[2], a[3]
    print("Use web browser to automatically authenticate? Default true", file=sys.stderr)
    print("If your browser doesn't open automatically go to the following link: http://127.0.0.1:53682/auth?state=AbC123", file=sys.stderr)
    print("Waiting for code...", file=sys.stderr); sys.stderr.flush()
    if modus == "abbruch":
        print("Error: failed to get token: user cancelled", file=sys.stderr); sys.exit(1)
    time.sleep(0.3)
    k = lies(); k[name] = {"type": typ, "token": '{"access_token":"x"}', **dict(zip(a[4::2], a[5::2]))}; schreibe(k); sys.exit(0)
if a[:2] == ["config", "reconnect"]:
    # Nachgebaut nach rclone 1.76 (backend/iclouddrive/icloud.go, fs/config/ui.go): über eine Leitung (kein Terminal)
    # schreibt rclone KEINE Aufforderung „config_2fa> “, nur „Option …“, die Hilfe und „Enter a value.“ – dann liest es.
    # FAKE_RCLONE=alt: ältere rclone-Fassung mit Aufforderung. FAKE_2FA=telefone: zwei Nummern zur Wahl.
    name = a[2].rstrip(":")
    k = lies()
    zaehler = os.path.join(os.path.dirname(log), "anmeldungen")
    n = int(open(zaehler).read()) + 1 if os.path.exists(zaehler) else 1
    open(zaehler, "w").write(str(n))
    if k.get(name, "password", fallback="") != "VERSTECKT7":
        print("Error: invalid credentials", file=sys.stderr); sys.exit(1)
    if modus == "stumm":
        time.sleep(30); sys.exit(1)
    def frage(option, hilfe, auswahl=None):
        sys.stdout.write(f"Option {option}.\n{hilfe}\n")
        if auswahl:
            sys.stdout.write("Choose a number from below, or type in an existing value.\n")
            for i, (wert, nummer) in enumerate(auswahl, 1):
                sys.stdout.write(f"{i:2d} / {nummer}\n   \\ ({wert})\n")  # wie rclone Choose() bei zwei Zeilen
        else:
            sys.stdout.write("Enter a value.\n")
        if modus == "alt":
            sys.stdout.write(f"{option}> ")
        sys.stdout.flush()
        z = sys.stdin.readline()
        if not z:
            print("Failed to read line: EOF", file=sys.stderr); sys.exit(1)
        with open(log, "a") as f:
            f.write(json.dumps({"frage": option, "antwort_laenge": len(z.strip())}) + "\n")
        return z.strip()
    art = os.environ.get("FAKE_2FA", "geraete")
    code = ""
    if art == "geraete":
        code = frage("config_2fa", "Two-factor authentication: enter your 2FA code or type 'sms' for a text message")
        if code == "sms":
            art = "sms"
    if art == "telefone":
        wahl = frage("config_2fa_phone", "Select phone number for SMS verification", [("11_sms", "+49 ••••• ••12"), ("12_voice", "+49 ••••• ••34")])
        if wahl not in ("11_sms", "12_voice"):
            print("Error: invalid phone selection", file=sys.stderr); sys.exit(1)
        art = "sms"
    if art == "sms":
        code = frage("config_2fa_sms", "Enter the verification code sent to +49 ••••• ••12")
    if code != os.environ.get("FAKE_CODE", "123456"):
        print("Error: validate2FACode failed: HTTP error 400 (400 Bad Request)", file=sys.stderr); sys.exit(1)
    k[name]["trust_token"] = "T"; schreibe(k); sys.exit(0)
sys.exit(3)
'''

SYSTEMCTL = r'''
import os, sys, json
with open(os.environ["FAKE_LOG"], "a") as f:
    f.write(json.dumps(["systemctl"] + sys.argv[1:]) + "\n")
sys.exit(int(os.environ.get("FAKE_SYSTEMCTL", "0")))
'''


class Basis(unittest.TestCase):
    def setUp(self):
        self.t = os.path.realpath(tempfile.mkdtemp(dir=os.environ.get("ORCHARD_TEST_ORDNER")))
        self.addCleanup(shutil.rmtree, self.t, True)
        self.attrappen = os.path.join(self.t, "attrappen")
        self.nurpython = os.path.join(self.t, "py")
        for d in ("attrappen", "py", "heim", "konf", "lauf", "geheim"):
            os.makedirs(os.path.join(self.t, d), mode=0o700)
        os.symlink(sys.executable, os.path.join(self.nurpython, "python3"))
        for name, inhalt in (("gio", GIO), ("avahi-browse", AVAHI), ("orchard-geheim", GEHEIM), ("rclone", RCLONE), ("systemctl", SYSTEMCTL)):
            p = os.path.join(self.attrappen, name)
            with open(p, "w") as f:
                f.write("#!/usr/bin/env python3\n" + textwrap.dedent(inhalt))
            os.chmod(p, 0o755)
        self.log = os.path.join(self.t, "log")
        self.env = {
            "PATH": self.attrappen + ":" + self.nurpython + ":/usr/bin:/bin", "HOME": os.path.join(self.t, "heim"),
            "XDG_CONFIG_HOME": os.path.join(self.t, "konf"), "XDG_RUNTIME_DIR": os.path.join(self.t, "lauf"),
            "XDG_CACHE_HOME": os.path.join(self.t, "heim", ".cache"), "FAKE_LOG": self.log, "FAKE_GEHEIM": os.path.join(self.t, "geheim"),
            "ORCHARD_MOUNTINFO": os.path.join(self.t, "mountinfo"), "PYTHONDONTWRITEBYTECODE": "1", "ORCHARD_WARTE_EINBINDEN": "0.5",
        }

    def ruf(self, befehl, auftrag=None, **env):
        start = time.monotonic()
        r = subprocess.run([HELFER, befehl, "-"], input=json.dumps(auftrag or {}).encode(), capture_output=True, timeout=30, env={**self.env, **env})
        self.dauer = time.monotonic() - start
        zeilen = [json.loads(z) for z in r.stdout.decode().splitlines() if z.strip()]
        return r.returncode, zeilen

    def protokoll(self):
        try:
            with open(self.log) as f:
                return f.read()
        except FileNotFoundError:
            return ""

    def abschnitt(self, zeilen, name):
        return next(z["orte"] for z in zeilen if z.get("abschnitt") == name)


class Adressen(unittest.TestCase):
    def test_tippen_wird_adresse(self):
        self.assertEqual(V.adresse("nas.local/fotos")[:2], ("smb://nas.local/fotos", "smb"))
        self.assertEqual(V.adresse("\\\\nas\\fotos")[0], "smb://nas/fotos")
        self.assertEqual(V.adresse("smb://nas")[0], "smb://nas/")
        self.assertEqual(V.adresse("webdavs://cloud.example.org/remote.php/dav/")[:2], ("davs://cloud.example.org/remote.php/dav", "davs"))
        self.assertEqual(V.adresse("sftp://anna@[fd00::5]:2222/home")[:3], ("sftp://anna@[fd00::5]:2222/home", "sftp", "anna"))
        self.assertEqual(V.adresse("smb://nas/Meine Fotos")[0], "smb://nas/Meine%20Fotos")

    def test_schlechte_adressen(self):
        for url in ("", "gopher://nas/", "smb://anna:geheim@nas/", "smb://na s/", "smb://nas/../etc", "smb://nas:99999/", "smb://nas/\x07"):
            with self.subTest(url=url), self.assertRaises(V.Fehler):
                V.adresse(url)

    def test_mountnamen(self):
        self.assertEqual(V.mountname("smb-share:server=nas.local,share=fotos,user=anna"), ("fotos – nas.local", "smb-share"))
        self.assertEqual(V.mountname("sftp:host=kiste,port=2222"), ("kiste", "sftp"))
        self.assertEqual(V.mountname("dav:host=cloud,ssl=true,prefix=%2Fremote.php%2Fdav"), ("dav – cloud", "dav"))


class Server(Basis):
    def test_verbinden_merken_trennen_wieder(self):
        code, z = self.ruf("verbinde", {"url": "smb://nas.local/fotos", "benutzer": "anna", "passwort": "richtig", "merken": True})
        self.assertEqual(code, 0, z)
        pfad = z[-1]["ergebnis"]["pfad"]
        self.assertTrue(os.path.isdir(pfad))
        self.assertTrue(pfad.startswith(os.path.join(self.t, "lauf", "gvfs") + "/"))
        # Passwort nie in Argumenten, nie in der Liste; nur in orchard-geheim.
        self.assertNotIn("richtig", self.protokoll())
        datei = os.path.join(self.t, "konf", "orchard", "server.json")
        self.assertEqual(stat.S_IMODE(os.stat(datei).st_mode), 0o600)
        with open(datei) as f:
            gemerkt = json.load(f)
        self.assertNotIn("richtig", json.dumps(gemerkt))
        self.assertEqual(gemerkt[0]["benutzer"], "anna")
        k = gemerkt[0]["id"]
        with open(os.path.join(self.t, "geheim", "server-" + k)) as f:
            self.assertEqual(f.read(), "richtig")

        code, z = self.ruf("liste")
        s = self.abschnitt(z, "server")
        self.assertEqual(len(s), 1)
        self.assertTrue(s[0]["verbunden"] and s[0]["gemerkt"])
        self.assertEqual(s[0]["name"], "fotos – nas.local")

        self.assertEqual(self.ruf("trenne", {"id": k})[0], 0)
        self.assertFalse(os.path.exists(pfad))
        s = self.abschnitt(self.ruf("liste")[1], "server")
        self.assertFalse(s[0]["verbunden"])
        self.assertEqual(s[0]["pfad"], "")

        # Wieder verbinden nur mit der Kennung: Passwort kommt aus orchard-geheim.
        code, z = self.ruf("verbinde", {"id": k})
        self.assertEqual(code, 0, z)
        self.assertEqual(z[-1]["ergebnis"]["pfad"], pfad)

        self.assertEqual(self.ruf("vergiss", {"id": k})[0], 0)
        self.assertFalse(os.path.exists(os.path.join(self.t, "geheim", "server-" + k)))
        self.assertEqual(self.abschnitt(self.ruf("liste")[1], "server")[0]["gemerkt"], False)  # noch verbunden, aber nicht mehr gemerkt

    def test_falsches_passwort_haengt_nicht(self):
        code, z = self.ruf("verbinde", {"url": "smb://nas/fotos", "benutzer": "anna", "passwort": "falsch"})
        self.assertEqual(code, 1)
        self.assertIn({"braucht": "passwort"}, z)
        self.assertIn("abgelehnt", z[-1]["fehler"])
        self.assertLess(self.dauer, 10)
        self.assertFalse(os.path.exists(os.path.join(self.t, "konf", "orchard", "server.json")))

    def test_ohne_passwort_fragt_nach(self):
        code, z = self.ruf("verbinde", {"url": "smb://nas/fotos"})
        self.assertEqual(code, 1)
        self.assertIn({"braucht": "passwort"}, z)
        self.assertIn("--anonymous", self.protokoll())

    def test_gast_ohne_anmeldung(self):
        code, z = self.ruf("verbinde", {"url": "smb://nas/frei"}, FAKE_GIO="anonym")
        self.assertEqual(code, 0, z)

    def test_unbekannter_schluessel_wird_nie_angenommen(self):
        code, z = self.ruf("verbinde", {"url": "sftp://kiste/"}, FAKE_GIO="schluessel")
        self.assertEqual(code, 1)
        self.assertIn({"braucht": "schluessel"}, z)
        self.assertIn("ssh kiste", z[-1]["fehler"])
        self.assertNotIn('"antwort_laenge": 1', self.protokoll())  # keine „1“ für „Log In Anyway“

    def test_fehlermeldungen(self):
        z = self.ruf("verbinde", {"url": "smb://nas/fotos"}, FAKE_GIO="aus")[1]
        self.assertIn("nicht erreichbar", z[-1]["fehler"])
        z = self.ruf("verbinde", {"url": "dav://nas/"}, FAKE_GIO="fehlt")[1]
        self.assertIn("gvfs gvfs-dnssd", z[-1]["fehler"])
        z = self.ruf("verbinde", {"url": "smb://nas/"}, FAKE_GIO="ohne-gvfs")[1]
        self.assertIn("sudo pacman -S gvfs gvfs-smb", z[-1]["fehler"])
        self.assertIn({"braucht": "paket"}, z)
        z = self.ruf("verbinde", {"url": "gopher://nas/"})[1]
        self.assertIn("smb://", z[-1]["fehler"])
        z = self.ruf("trenne", {"pfad": "/etc"})[1]
        self.assertIn("keine Verbindung", z[-1]["fehler"])
        z = self.ruf("verbinde", {"url": "smb://nas/"}, PATH=self.nurpython + ":/usr/bin:/bin" if not shutil.which("gio", path="/usr/bin:/bin") else self.env["PATH"])[1]
        self.assertTrue(z[-1].get("fehler"))

    def test_fremde_eintraege_in_gvfs(self):
        gvfs = os.path.join(self.t, "lauf", "gvfs")
        for n in ("mtp:host=Telefon", "sftp:host=kiste", "nfs:host=nas,volume=x"):
            os.makedirs(os.path.join(gvfs, n))
        s = self.abschnitt(self.ruf("liste")[1], "server")
        self.assertEqual([x["name"] for x in s], ["kiste"])

    def test_suche(self):
        code, z = self.ruf("suche")
        self.assertEqual(code, 0, z)
        g = self.abschnitt(z, "gefunden")
        self.assertEqual(g, [{"name": "Kiste Zwei", "url": "sftp://192.0.2.21:2222/", "art": "sftp"}, {"name": "NAS", "url": "smb://192.0.2.20/", "art": "smb"}])
        z = self.ruf("suche", FAKE_AVAHI="dienst")[1]
        self.assertEqual(z[0]["hinweis"], "dienst")
        if not shutil.which("avahi-browse", path="/usr/bin:/bin"):
            os.remove(os.path.join(self.attrappen, "avahi-browse"))
            z = self.ruf("suche")[1]
            self.assertEqual(z[0]["hinweis"], "paket")


class Wolken(Basis):
    def konf(self):
        return os.path.join(self.t, "konf", "orchard", "wolken", "rclone.conf")

    def test_google_im_browser(self):
        code, z = self.ruf("wolke-verbinde", {"anbieter": "google"})
        self.assertEqual(code, 0, z)
        self.assertIn({"schritt": "browser", "link": "http://127.0.0.1:53682/auth?state=AbC123"}, z)
        self.assertEqual(z[-1]["ergebnis"]["pfad"], os.path.join(self.t, "heim", "Cloud", "Google Drive"))
        self.assertEqual(stat.S_IMODE(os.stat(self.konf()).st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(os.stat(os.path.dirname(self.konf())).st_mode), 0o700)
        self.assertIn('["systemctl", "--user", "enable", "--now", "orchard-wolke@google.service"]', self.protokoll())
        w = self.abschnitt(self.ruf("liste")[1], "wolken")
        self.assertEqual(w, [{"id": "google", "name": "Google Drive", "pfad": os.path.join(self.t, "heim", "Cloud", "Google Drive"), "verbunden": False}])
        with open(self.env["ORCHARD_MOUNTINFO"], "w") as f:
            f.write("36 35 0:40 / " + w[0]["pfad"].replace(" ", "\\040") + " rw,nosuid - fuse.rclone google: rw\n")
        self.assertTrue(self.abschnitt(self.ruf("liste")[1], "wolken")[0]["verbunden"])
        # Trennen und vergessen: Dienst aus, Zugang weg, Dateien bleiben.
        self.assertEqual(self.ruf("wolke-trenne", {"anbieter": "google", "vergessen": True})[0], 0)
        self.assertIn('"disable", "--now", "orchard-wolke@google.service"', self.protokoll())
        self.assertEqual(self.abschnitt(self.ruf("liste")[1], "wolken"), [])

    def test_wieder_einbinden(self):
        z = self.ruf("wolke-starte", {"anbieter": "google"})[1]
        self.assertIn("nicht angemeldet", z[-1]["fehler"])
        self.assertEqual(self.ruf("wolke-verbinde", {"anbieter": "google"})[0], 0)
        z = self.ruf("wolke-starte", {"anbieter": "google"}, ORCHARD_WARTE_EINBINDEN="1")[1]
        self.assertIn("antwortet nicht", z[-1]["fehler"])
        ziel = os.path.join(self.t, "heim", "Cloud", "Google Drive")
        with open(self.env["ORCHARD_MOUNTINFO"], "w") as f:
            f.write("36 35 0:40 / " + ziel.replace(" ", "\\040") + " rw - fuse.rclone google: rw\n")
        code, z = self.ruf("wolke-starte", {"anbieter": "google"})
        self.assertEqual((code, z[-1]["ergebnis"]["pfad"]), (0, ziel))

    def test_abbruch_laesst_nichts_liegen(self):
        code, z = self.ruf("wolke-verbinde", {"anbieter": "onedrive"}, FAKE_RCLONE="abbruch")
        self.assertEqual(code, 1)
        self.assertIn("OneDrive", z[-1]["fehler"])
        self.assertEqual(self.abschnitt(self.ruf("liste")[1], "wolken"), [])

    def icloud(self, antworten, **env):
        """Meldet iCloud an; antworten: Liste, je Frage (schritt code/telefon) der nächste Eintrag an „wolke-code“."""
        ergebnis = {"codes": [], "zeilen": []}
        antworten = list(antworten)

        def anmelden():
            r = subprocess.Popen([HELFER, "wolke-verbinde", "-"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, env={**self.env, **env})
            r.stdin.write(json.dumps({"anbieter": "icloud", "appleid": "anna@example.org", "passwort": "geheim1"}).encode())
            r.stdin.close()
            for z in r.stdout:
                o = json.loads(z)
                ergebnis["zeilen"].append(o)
                if o.get("schritt") in ("code", "telefon") and antworten:
                    ergebnis["codes"].append(self.ruf("wolke-code", {"anbieter": "icloud", "code": antworten.pop(0)}))
            r.stdout.close()
            ergebnis["exit"] = r.wait(timeout=20)

        f = threading.Thread(target=anmelden)
        f.start()
        f.join(40)
        return ergebnis

    def schritte(self, e):
        return [z["schritt"] for z in e["zeilen"] if "schritt" in z]

    def test_icloud_mit_code(self):
        # rclone 1.76 über eine Leitung: keine Aufforderung „config_2fa> “ – das Code-Feld muss trotzdem kommen.
        e = self.icloud(["123456"])
        self.assertEqual(e["exit"], 0, e)
        self.assertEqual(e["codes"][0][0], 0)
        code = next(z for z in e["zeilen"] if z.get("schritt") == "code")
        self.assertEqual((code["art"], code["falsch"]), ("geraete", False))
        self.assertGreater(code["frist"], 0)
        self.assertIn("pruefe", self.schritte(e))
        self.assertEqual(e["zeilen"][-1]["ergebnis"]["id"], "icloud")
        with open(self.konf()) as f:
            inhalt = f.read()
        self.assertNotIn("geheim1", inhalt)  # nur verschleiert
        self.assertIn("password = VERSTECKT7", inhalt)
        # Zugangsdaten und Code nie als Argument.
        self.assertNotIn("geheim1", self.protokoll())
        self.assertNotIn("123456", self.protokoll())
        self.assertFalse(os.path.exists(os.path.join(self.t, "lauf", "orchard-wolke-icloud.code")))

    def test_icloud_alte_rclone_mit_aufforderung(self):
        e = self.icloud(["123456"], FAKE_RCLONE="alt")
        self.assertEqual(e["exit"], 0, e)

    def test_icloud_falscher_code_neuer_versuch(self):
        # Falscher Code: neue Anmeldung, neuer Code an die Geräte, Hinweis „falsch“ – kein Neustart von vorn nötig.
        e = self.icloud(["654321", "123456"])
        self.assertEqual(e["exit"], 0, e)
        codes = [z for z in e["zeilen"] if z.get("schritt") == "code"]
        self.assertEqual([c["falsch"] for c in codes], [False, True])

    def test_icloud_dreimal_falsch_raeumt_auf(self):
        e = self.icloud(["654321", "654321", "654321"])
        self.assertEqual(e["exit"], 1, e)
        self.assertIn("nicht angenommen", e["zeilen"][-1]["fehler"])
        self.assertEqual(self.abschnitt(self.ruf("liste")[1], "wolken"), [])

    def test_icloud_neuer_code(self):
        e = self.icloud(["neu", "123456"])
        self.assertEqual(e["exit"], 0, e)
        with open(os.path.join(self.t, "anmeldungen")) as f:
            self.assertEqual(f.read(), "2")  # zweite Anmeldung = neuer Code an die Geräte

    def test_icloud_per_sms(self):
        e = self.icloud(["sms", "123456"])
        self.assertEqual(e["exit"], 0, e)
        codes = [z for z in e["zeilen"] if z.get("schritt") == "code"]
        self.assertEqual([c["art"] for c in codes], ["geraete", "sms"])
        self.assertEqual(codes[1]["ziel"], "+49 ••••• ••12")

    def test_icloud_telefon_waehlen(self):
        e = self.icloud(["12_voice", "123456"], FAKE_2FA="telefone")
        self.assertEqual(e["exit"], 0, e)
        tel = next(z for z in e["zeilen"] if z.get("schritt") == "telefon")
        self.assertEqual(tel["nummern"], [{"wert": "11_sms", "name": "+49 ••••• ••12"}, {"wert": "12_voice", "name": "+49 ••••• ••34"}])

    def test_icloud_antwortet_nicht(self):
        code, z = self.ruf("wolke-verbinde", {"anbieter": "icloud", "appleid": "anna@example.org", "passwort": "geheim1"}, FAKE_RCLONE="stumm", ORCHARD_WARTE_ANMELDUNG="2")
        self.assertEqual(code, 1)
        self.assertIn("antwortet nicht", z[-1]["fehler"])
        self.assertLess(self.dauer, 10)
        self.assertEqual(self.abschnitt(self.ruf("liste")[1], "wolken"), [])

    def test_icloud_abbrechen_raeumt_auf(self):
        r = subprocess.Popen([HELFER, "wolke-verbinde", "-"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=self.env)
        r.stdin.write(json.dumps({"anbieter": "icloud", "appleid": "anna@example.org", "passwort": "geheim1"}).encode())
        r.stdin.close()
        self.assertEqual(json.loads(r.stdout.readline())["schritt"], "code")
        # Sobald das Code-Feld erscheint, nimmt die Leitung den Code an (kein verlorener Code bei schnellem Tippen).
        self.assertTrue(os.path.exists(os.path.join(self.t, "lauf", "orchard-wolke-icloud.code")))
        r.terminate()  # „Abbrechen“ in der Oberfläche
        r.wait(timeout=10)
        r.stdout.close()
        self.assertEqual(self.abschnitt(self.ruf("liste")[1], "wolken"), [])
        self.assertFalse(os.path.exists(os.path.join(self.t, "lauf", "orchard-wolke-icloud.code")))

    def test_code_ohne_wartende_anmeldung(self):
        z = self.ruf("wolke-code", {"anbieter": "icloud", "code": "123456"})[1]
        self.assertIn("wartet nicht mehr", z[-1]["fehler"])
        z = self.ruf("wolke-code", {"anbieter": "icloud", "code": "12ab"})[1]
        self.assertIn("sechs Ziffern", z[-1]["fehler"])
        z = self.ruf("wolke-verbinde", {"anbieter": "dropbox"})[1]
        self.assertIn("kennt Dateien nicht", z[-1]["fehler"])
        z = self.ruf("wolke-verbinde", {"anbieter": "icloud", "appleid": "anna@example.org"})[1]
        self.assertIn({"braucht": "passwort"}, z)


if __name__ == "__main__":
    unittest.main()
