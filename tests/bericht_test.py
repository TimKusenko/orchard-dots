#!/usr/bin/env python3
"""Tests für bin/orchard-bericht (Fehler-Sammler). Nur Attrappen (qs, pacman, journalctl, coredumpctl, systemctl,
notify-send, kitty, checkrebuild, wl-copy), eigenes HOME im Wegwerf-Ordner. Aufruf über tests/bericht_test.sh."""
import importlib.machinery
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap
import time
import unittest

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HELFER = os.path.join(WURZEL, "bin", "orchard-bericht")

# Jede Attrappe schreibt ihren Aufruf ins Protokoll; Verhalten über Umgebungsvariablen.
KOPF = '''#!/usr/bin/env python3
import os, sys, json
with open(os.environ["FAKE_LOG"], "a") as f:
    f.write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + "\\n")
a = sys.argv[1:]
'''
ATTRAPPEN = {
    "qs": '''
if a == ["--version"]:
    print("quickshell 0.3.2"); sys.exit(0)
if a and a[0] == "log":
    print("INFO: Launching config: \\"/home/user/.config/quickshell/orchard/notizen.qml\\"")
    print("  WARN scene: QML FileView at @bausteine/AppFenster.qml[110:5]: Cannot write file, as no path has been specified.")
    sys.exit(0)
sys.exit(1)
''',
    "pacman": '''
modus = os.environ.get("FAKE_PACMAN", "")
if a[:1] == ["-Qmq"]:
    sys.exit(0 if a[1] in os.environ.get("FAKE_FREMD", "").split() else 1)
if a == ["-Dk"]:
    if modus == "abh":
        print("warning: foo: requires libbar.so=3-64"); sys.exit(1)
    print("No dependency inconsistencies found"); sys.exit(0)
if a[:1] == ["-T"]:
    fehlt = [p for p in a[1:] if p in os.environ.get("FAKE_FEHLT", "").split()]
    print("\\n".join(fehlt)); sys.exit(127 if fehlt else 0)
if a[:1] == ["-Qoq"]:
    print("python-altlast"); sys.exit(0)
sys.exit(0)
''',
    "journalctl": '''
z = {"MESSAGE": "Failed to start orchard-wolke@icloud.service: token=abcdef123", "_SYSTEMD_USER_UNIT": "orchard-wolke@icloud.service", "__REALTIME_TIMESTAMP": str(int(os.environ.get("FAKE_JETZT", "0")) * 1000000)}
print(json.dumps(z)); print(json.dumps(z)); print("kein json")
''',
    "coredumpctl": '''
print(json.dumps([{"time": int(os.environ.get("FAKE_JETZT", "0")) * 1000000, "pid": 4242, "uid": 1000, "gid": 1000, "sig": 11, "corefile": "present", "exe": "/usr/bin/quickshell", "size": 1}]))
''',
    "systemctl": '''
print("orchard-wolke@google.service loaded failed failed Cloud")
''',
    "notify-send": '''
sys.exit(0)
''',
    "kitty": '''
sys.exit(0)
''',
    "checkrebuild": '''
print("foreign\\tyay-bin"); print("extra\\tqt6-kaputt")
''',
    "wl-copy": '''
with open(os.environ["FAKE_LOG"] + ".kopie", "w") as f:
    f.write(sys.stdin.read())
''',
    "orchard-app": '''
sys.exit(0)
''',
}


def pacman_db(ordner, name, version, gebaut):
    d = os.path.join(ordner, f"{name}-{version}")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "desc"), "w") as f:
        f.write(f"%NAME%\n{name}\n\n%VERSION%\n{version}\n\n%BUILDDATE%\n{gebaut}\n\n")


class Basis(unittest.TestCase):
    def setUp(self):
        self.t = os.path.realpath(tempfile.mkdtemp(dir=os.environ.get("ORCHARD_TEST_ORDNER")))
        self.addCleanup(shutil.rmtree, self.t, True)
        self.heim = os.path.join(self.t, "heim")
        self.zustand = os.path.join(self.heim, ".local", "state", "orchard")
        self.konf = os.path.join(self.heim, ".config", "orchard")
        self.lauf = os.path.join(self.t, "lauf")
        self.db = os.path.join(self.t, "pacmandb")
        self.attrappen = os.path.join(self.t, "attrappen")
        for d in (self.zustand, self.konf, self.lauf, self.db, self.attrappen):
            os.makedirs(d, exist_ok=True)
        os.symlink(sys.executable, os.path.join(self.attrappen, "python3"))
        for name, inhalt in ATTRAPPEN.items():
            p = os.path.join(self.attrappen, name)
            with open(p, "w") as f:
                f.write(KOPF + textwrap.dedent(inhalt))
            os.chmod(p, 0o755)
        self.log = os.path.join(self.t, "aufrufe")
        self.jetzt = int(time.time())
        self.env = {"PATH": self.attrappen + ":/usr/bin:/bin", "HOME": self.heim, "XDG_RUNTIME_DIR": self.lauf,
                    "FAKE_LOG": self.log, "FAKE_JETZT": str(self.jetzt), "ORCHARD_PACMAN_DB": self.db,
                    "ORCHARD_LANG": "de", "PYTHONDONTWRITEBYTECODE": "1", "LANG": "C"}

    def ruf(self, *args, **env):
        r = subprocess.run([HELFER, *args], capture_output=True, timeout=60, env={**self.env, **env})
        return r.returncode, r.stdout.decode()

    def json(self, *args, **env):
        code, aus = self.ruf(*args, **env)
        self.assertEqual(code, 0, aus)
        return json.loads(aus.strip().splitlines()[-1])

    def aufrufe(self):
        try:
            with open(self.log) as f:
                return [json.loads(z) for z in f]
        except FileNotFoundError:
            return []

    def schreibe(self, name, text):
        p = os.path.join(self.zustand, name)
        with open(p, "w") as f:
            f.write(text)
        return p


class Schwaerzen(Basis):
    def test_persoenliches_weg(self):
        lader = importlib.machinery.SourceFileLoader("orchard_bericht", HELFER)
        B = importlib.util.module_from_spec(importlib.util.spec_from_loader("orchard_bericht", lader))
        lader.exec_module(B)
        s = B.schwaerze(f"{os.path.expanduser('~')}/Dokumente/a.txt /home/user/b anna@example.org token=geheim123 "
                        "password: hunter2 ip 192.0.2.7 fe80:0:0:0:1:2:3:4 aa:bb:cc:dd:ee:ff ?code=987654&x=1 "
                        "AbCdEfGhIjKlMnOpQrStUvWxYz0123456789 um 10:00:00 Qt 6.12.1 qml:110:5")
        for weg in ("anna@example.org", "geheim123", "hunter2", "192.0.2.7", "fe80:", "aa:bb:cc", "987654", "AbCdEfGh", "/home/user"):
            self.assertNotIn(weg, s)
        for bleibt in ("~/Dokumente/a.txt", "10:00:00", "Qt 6.12.1", "qml:110:5"):
            self.assertIn(bleibt, s)


class Sammeln(Basis):
    def test_gruppen_brueche_abstuerze(self):
        self.schreibe("notizen.log", "[orchard-app] Start 2026-12-28 10:00:00\n"
                      "  WARN: Quickshell was built against Qt 6.12.0 but the system has updated to Qt 6.12.1 without rebuilding the package.\n"
                      "  WARN qml: file:///x/Notizen.qml:12: TypeError: Cannot read property 'text' of null\n"
                      "  WARN qml: file:///x/Notizen.qml:12: TypeError: Cannot read property 'text' of null\n"
                      "  INFO: Configuration Loaded\n")
        self.schreibe("musik.vorher.log", "ERROR scene: ReferenceError: spieler is not defined\n")
        self.ruf("absturz", "musik", "139")
        d = self.json("sammeln")
        b = d["brueche"][0]
        self.assertEqual((b["id"], b["schwere"], b["alt"], b["neu"]), ("quickshell-qt", "hoch", "6.12.0", "6.12.1"))
        g = {(x["app"], x["art"]): x for x in d["gruppen"]}
        self.assertEqual(g[("notizen", "qml")]["anzahl"], 2)
        self.assertIn(("musik", "qml"), g)  # aus musik.vorher.log
        self.assertTrue(any(x["app"] == "orchard-wolke@icloud" and x["anzahl"] == 2 and "abcdef123" not in x["meldung"] for x in d["gruppen"]))
        self.assertTrue(any("orchard-wolke@google.service" in x["meldung"] for x in d["gruppen"]))  # fehlgeschlagener Dienst
        self.assertTrue(any(x["app"] == "notizen" and x["quelle"] == "qs" for x in d["gruppen"]))  # aus Quickshells eigenem Protokoll (qs log)
        apps = [(a["app"], a["quelle"]) for a in d["abstuerze"]]
        self.assertIn(("musik", "orchard"), apps)
        self.assertIn(("quickshell", "coredump"), apps)
        self.assertGreater(d["neu"], 0)
        self.assertNotIn(self.heim, json.dumps(d))

    def setUp(self):
        super().setUp()
        # Quickshells eigenes, binäres Protokoll: „qs log“ liest es.
        p = os.path.join(self.lauf, "quickshell", "by-id", "abc", "log.qslog")
        os.makedirs(os.path.dirname(p))
        open(p, "wb").close()

    def test_farbige_protokolle(self):
        # Quickshell färbt die Stufen: „\x1b[33m  WARN\x1b[0m: \x1b[31mQuickshell was built against Qt …“
        self.schreibe("monitor.log", "\x1b[32m  INFO\x1b[0m: Configuration Loaded\n"
                      "\x1b[33m  WARN\x1b[0m: \x1b[31mQuickshell was built against Qt 6.12.0 but the system has updated to Qt 6.12.1 without rebuilding\n"
                      "\x1b[33m  WARN\x1b[97m qml\x1b[0m: TypeError: x is not a function\n")
        d = self.json("sammeln")
        self.assertEqual(d["brueche"][0]["id"], "quickshell-qt")
        m = [g["meldung"] for g in d["gruppen"] if g["app"] == "monitor"]
        self.assertIn("qml: TypeError: x is not a function", m)
        self.assertFalse(any("\x1b" in x or "Configuration Loaded" in x for x in m))

    def test_qt_aus_paketdaten(self):
        pacman_db(self.db, "quickshell", "0.3.2-1", 1000)
        pacman_db(self.db, "qt6-base", "6.12.1-1", 900000)
        b = self.json("pruefen")["brueche"]
        self.assertEqual([(x["id"], x["schwere"]) for x in b], [("quickshell-qt", "mittel")])
        pacman_db(self.db, "quickshell", "0.3.2-1", 990000)
        shutil.rmtree(os.path.join(self.db, "quickshell-0.3.2-1"))
        pacman_db(self.db, "quickshell", "0.3.2-2", 990000)
        self.assertEqual(self.json("pruefen")["brueche"], [])

    def test_gruendlich_python_abhaengigkeiten(self):
        alt = os.path.join(self.heim, ".local", "lib", "python3.1", "site-packages", "paket")
        os.makedirs(alt)
        with open(os.path.join(self.konf, "repo"), "w") as f:
            f.write(WURZEL)
        b = self.json("pruefen", "--gruendlich", FAKE_PACMAN="abh", FAKE_FEHLT="rclone", FAKE_FREMD="yay-bin")
        ids = [x["id"] for x in b["brueche"]]
        self.assertIn("python-nutzer-3.1", ids)
        self.assertIn("abhaengigkeiten", ids)
        self.assertIn("orchard-pakete", ids)
        self.assertIn("neubau:yay-bin", ids)
        self.assertIn("neubau:qt6-kaputt", ids)
        fremd = {x["id"]: x.get("fremd") for x in b["brueche"]}
        self.assertEqual((fremd["neubau:yay-bin"], fremd["neubau:qt6-kaputt"]), (True, False))
        # Ohne --gruendlich kein checkrebuild (langsam).
        self.json("pruefen")
        self.assertEqual(sum(1 for x in self.aufrufe() if x[0] == "checkrebuild"), 1)


class Melden(Basis):
    def qt_bruch(self):
        self.schreibe("shell.log", "WARN: Quickshell was built against Qt 6.12.0 but the system has updated to Qt 6.12.1 without rebuilding the package.\n")

    def mitteilungen(self):
        return [x for x in self.aufrufe() if x[0] == "sh" or x[0] == "notify-send"]

    def test_einmal_melden(self):
        self.qt_bruch()
        self.json("pruefen", "--melden")
        time.sleep(0.6)
        self.assertEqual(len([x for x in self.aufrufe() if x[0] == "notify-send"]), 1)
        self.json("pruefen", "--melden")
        time.sleep(0.3)
        self.assertEqual(len([x for x in self.aufrufe() if x[0] == "notify-send"]), 1)  # nicht noch einmal

    def test_abschaltbar(self):
        self.qt_bruch()
        with open(os.path.join(self.konf, "einstellungen.json"), "w") as f:
            json.dump({"fehler": {"mitteilung": False}}, f)
        self.json("pruefen", "--melden")
        self.ruf("absturz", "notizen", "134")
        time.sleep(0.3)
        self.assertEqual([x for x in self.aufrufe() if x[0] == "notify-send"], [])

    def test_absturz(self):
        self.schreibe("notizen.log", "letzte Zeile\n")
        code, _ = self.ruf("absturz", "notizen", "139")
        self.assertEqual(code, 0)
        with open(os.path.join(self.zustand, "abstuerze.jsonl")) as f:
            e = json.loads(f.read().splitlines()[-1])
        self.assertEqual((e["app"], e["code"]), ("notizen", 139))
        self.assertTrue(os.path.isfile(os.path.join(self.zustand, "notizen-absturz.log")))
        time.sleep(0.3)
        n = [x for x in self.aufrufe() if x[0] == "notify-send"]
        self.assertEqual(len(n), 1)
        self.assertIn("Notizen ist abgestürzt", n[0])
        self.assertEqual(self.ruf("absturz", "../böse", "1")[0], 64)


class BerichtUndReparatur(Basis):
    def test_text_kopieren_datei(self):
        self.schreibe("mail.log", f"ERROR: Failed to log in as anna@example.org from {self.heim}/x with password=abc12345\n")
        code, text = self.ruf("text")
        self.assertEqual(code, 0)
        self.assertIn("Orchard-Fehlerbericht", text)
        for weg in ("anna@example.org", self.heim, "abc12345"):
            self.assertNotIn(weg, text)
        self.assertEqual(self.json("kopieren")["ergebnis"]["kopiert"] > 0, True)
        with open(self.log + ".kopie") as f:
            self.assertIn("Fehlermeldungen", f.read())
        p = self.json("datei")["ergebnis"]["datei"]
        self.assertEqual(oct(os.stat(p).st_mode & 0o777), "0o600")

    def test_gesehen(self):
        self.schreibe("uhr.log", "ERROR qml: TypeError: x is not a function\n")
        self.assertTrue(self.json("sammeln")["gruppen"][0]["neu"])
        time.sleep(1.1)
        self.json("gesehen")
        self.assertFalse(any(g["neu"] for g in self.json("sammeln")["gruppen"] if g["app"] == "uhr"))

    def kitty(self, n):
        for _ in range(50):  # das Terminal startet losgelöst
            k = [x for x in self.aufrufe() if x[0] == "kitty"]
            if len(k) >= n:
                return k[n - 1]
            time.sleep(0.1)
        self.fail("kitty wurde nicht gestartet")

    def test_reparieren(self):
        code, aus = self.ruf("reparieren", "quickshell-qt")
        self.assertEqual(code, 1)
        self.assertIn("nicht (mehr) da", aus)
        self.schreibe("shell.log", "WARN: Quickshell was built against Qt 6.12.0 but the system has updated to Qt 6.12.1 without rebuilding the package.\n")
        self.assertEqual(self.json("reparieren", "quickshell-qt")["ergebnis"]["gestartet"], True)
        k = self.kitty(1)
        skript = k[k.index("-c") + 1]
        self.assertIn("sudo pacman -Syu", skript)
        self.assertIn("gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git", skript)
        self.assertIn("makepkg -si", skript)
        self.assertNotIn("sudo makepkg", skript)
        self.assertNotIn("-Sy ", skript.replace("-Syu", ""))
        self.assertEqual(self.json("reparieren", "neubau:yay-bin", FAKE_FREMD="yay-bin")["ergebnis"]["gestartet"], True)
        k = self.kitty(2)
        self.assertIn("yay -S --rebuild", k[k.index("-c") + 1])
        self.assertEqual(k[-3:-1], ["yay-bin", "fremd"])
        self.assertEqual(self.ruf("reparieren", "neubau:; rm -rf ~")[0], 1)  # nur gefundene Brüche


if __name__ == "__main__":
    unittest.main()
