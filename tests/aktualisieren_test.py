#!/usr/bin/env python3
"""Tests für bin/orchard-aktualisieren. Eigenes HOME, eigene Wurzel, Programme sind Attrappen, Orchard kommt aus einem lokalen git-Repo."""
import fcntl
import http.server
import json
import os
import pty
import select
import signal
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import unittest

WURZEL = sys.argv.pop(1) if len(sys.argv) > 1 and os.path.isdir(sys.argv[1]) else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROGRAMM = WURZEL + "/bin/orchard-aktualisieren"

ATTRAPPEN = {
    "checkupdates": 'echo "$*" >>"$HOME/aufrufe"; [ -e "$HOME/offline" ] && exit 1; [ -s "$HOME/arch" ] || exit 2; cat "$HOME/arch"',
    "pacman": 'echo "pacman $*" >>"$HOME/aufrufe"; case "$*" in *-Sup*) printf "linux 140000000\\nfirefox 70000000\\n";; esac',
    "yay": 'echo "yay $*" >>"$HOME/aufrufe"; case "$*" in -Qua) [ -s "$HOME/aur" ] || exit 1; cat "$HOME/aur";; *) [ ! -e "$HOME/aur-kaputt" ];; esac',
    # sudo: schreibt auf, fragt wie pacman und endet mit dem Wert aus $HOME/sudo-rc.
    "sudo": 'echo "sudo $*" >>"$HOME/aufrufe"; printf ":: Fortsetzen? [J/n] "; read a; echo "antwort=$a" >>"$HOME/aufrufe"; exit "$(cat "$HOME/sudo-rc" 2>/dev/null || echo 0)"',
    "uname": 'cat "$HOME/kern" 2>/dev/null || echo 6.12.4-arch1-1',
    "pgrep": 'exit 1',
    "busctl": 'echo "u $(cat "$HOME/getaktet" 2>/dev/null || echo 4)"',
}

ARCH = "linux 6.12.1.arch1-1 -> 6.12.4.arch1-1\nfirefox 133.0-1 -> 133.0.3-1\n$(touch /tmp/boese) 1 -> 2\n\x1b[31mzlib\x1b[0m 1.3-1 -> 1.3.1-1\n"
FEED = """<?xml version="1.0"?><rss><channel>
<item><title>Neu\u202ees zu pacman</title><link>https://archlinux.org/news/neu/</link><pubDate>{neu}</pubDate></item>
<item><title>Fremd</title><link>https://boese.example/x</link><pubDate>{neu}</pubDate></item>
<item><title>Alt</title><link>https://archlinux.org/news/alt/</link><pubDate>Mon, 01 Jan 2024 10:00:00 +0000</pubDate></item>
</channel></rss>"""


def schreibe(pfad, text):
    with open(pfad, "w") as f:
        f.write(text)


def sh(befehl, **kw):
    return subprocess.run(befehl, check=True, capture_output=True, text=True, **kw).stdout.strip()


class Grund(unittest.TestCase):
    def setUp(self):
        self.ort = tempfile.mkdtemp()
        self.heim, self.w = self.ort + "/heim", self.ort + "/wurzel"
        b = self.ort + "/bin"
        for d in (self.heim, b, self.w + "/etc/pacman.d", self.w + "/var/log", self.w + "/var/lib/pacman", self.w + "/usr/lib/modules/6.12.4-arch1-1", self.w + "/proc"):
            os.makedirs(d)
        for n, text in ATTRAPPEN.items():
            with open(f"{b}/{n}", "w") as f:
                f.write("#!/bin/sh\n" + text + "\n")
            os.chmod(f"{b}/{n}", 0o755)
        schreibe(self.w + "/usr/lib/modules/6.12.4-arch1-1/pkgbase", "linux\n")
        schreibe(self.w + "/etc/pacman.d/mirrorlist.pacnew", "")
        schreibe(self.w + "/proc/stat", "cpu 1 2 3\nbtime 1700000000\n")
        schreibe(self.w + "/var/log/pacman.log", 
            "[2026-12-01T10:00:00+0100] [PACMAN] starting full system upgrade\n[2026-12-01T10:05:00+0100] [ALPM] upgraded linux (6.12.0-1 -> 6.12.4-1)\n[2026-12-01T10:05:00+0100] [ALPM] transaction completed\n"
            "[2026-12-10T10:00:00+0100] [PACMAN] starting full system upgrade\n")
        self.schreib("arch", ARCH)
        # Orchard: ein „GitHub“ als lokales Repo mit zwei Ständen, eingerichtet ist der erste.
        self.github = self.ort + "/github"
        sh(["git", "init", "-q", "-b", "main", self.github])
        git = ["git", "-C", self.github, "-c", "user.name=t", "-c", "user.email=t@t"]
        schreibe(self.github + "/install.sh", 'echo "install $*" >>"$HOME/aufrufe"; git -C "$ORCHARD_HOME" pull -q; mkdir -p "$HOME/.config/quickshell/orchard.neu"; rm -rf "$HOME/.config/quickshell/orchard"; mv "$HOME/.config/quickshell/orchard.neu" "$HOME/.config/quickshell/orchard"\n')
        sh(git + ["add", "."])
        sh(git + ["commit", "-qm", "eins"])
        self.alt = sh(["git", "-C", self.github, "rev-parse", "HEAD"])
        self.klon = self.heim + "/.local/share/orchard-dots"
        sh(["git", "clone", "-q", self.github, self.klon])
        sh(git + ["commit", "-q", "--allow-empty", "-m", "zwei"])
        self.neu = sh(["git", "-C", self.github, "rev-parse", "HEAD"])
        os.makedirs(self.heim + "/.config/quickshell/orchard")
        self.env = dict(os.environ, HOME=self.heim, PATH=b + ":" + os.environ["PATH"], ORCHARD_WURZEL=self.w, ORCHARD_REPO_URL=self.github,
                        ORCHARD_LANG="de", ORCHARD_FEED="http://127.0.0.1:1/", XDG_RUNTIME_DIR=self.ort + "/lauf", XDG_STATE_HOME=self.heim + "/.local/state",
                        XDG_CONFIG_HOME=self.heim + "/.config", XDG_CACHE_HOME=self.heim + "/.cache")
        for n in ("XDG_DATA_HOME", "LC_ALL", "LANG"):
            self.env.pop(n, None)

    def tearDown(self):
        shutil.rmtree(self.ort, ignore_errors=True)

    def schreib(self, name, text):
        with open(self.heim + "/" + name, "w") as f:
            f.write(text)

    def aufrufe(self):
        try:
            with open(self.heim + "/aufrufe") as f:
                return f.read()
        except FileNotFoundError:
            return ""

    def suche(self, *mehr):
        p = subprocess.run([PROGRAMM, "suche", *mehr], env=self.env, capture_output=True, text=True, timeout=60)
        self.assertEqual(p.returncode, 0, p.stderr)
        return json.loads(p.stdout)

    def im_terminal(self, was, antworten, zeit=40):
        """Startet im Pseudo-Terminal; antworten: [(warte auf, tippe)]. Gibt die ganze Ausgabe zurück."""
        pid, fd = pty.fork()
        if pid == 0:
            os.execve(PROGRAMM, [PROGRAMM, was], self.env)
        aus, ende, seit = b"", time.time() + zeit, 0
        antworten = list(antworten)
        while time.time() < ende:
            r, _, _ = select.select([fd], [], [], 0.2)
            if r:
                try:
                    stueck = os.read(fd, 4096)
                except OSError:
                    break
                if not stueck:
                    break
                aus += stueck
            text = aus.decode("utf-8", "replace")[seit:]
            # Die echte Platte der Testumgebung kann knapp sein: Die Platzwarnung gehört nicht zum Test.
            if "empfohlen sind" in text and text.rstrip().endswith("[j/N]"):
                aus += b"\n<<j>>\n"
                os.write(fd, b"j\n")
                seit = len(aus.decode("utf-8", "replace"))
            elif antworten and antworten[0][0] in text:
                aus += b"\n<<" + antworten[0][1].encode() + b">>\n"
                os.write(fd, antworten.pop(0)[1].encode() + b"\n")
                seit = len(aus.decode("utf-8", "replace"))
        # Hängt das Programm noch (wartet es auf eine Antwort, die nie kam), wird es beendet statt ewig zu warten.
        if os.waitpid(pid, os.WNOHANG) == (0, 0):
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
            aus += b"\n<<ZEIT ABGELAUFEN>>\n"
        os.close(fd)
        return aus.decode("utf-8", "replace")


class Suche(Grund):
    def test_alles_gefunden(self):
        self.schreib("aur", "visual-studio-code-bin 1.95-1 -> 1.96-1\n")
        os.makedirs(self.heim + "/.local/state/orchard")
        self.schreib(".local/state/orchard/stand", self.alt + "\n")
        e = self.suche()
        namen = [p["name"] for p in e["arch"]["pakete"]]
        self.assertEqual(namen, ["linux", "firefox", "zlib"], "Ein Name mit $( ) zählt nicht, Farbcodes werden entfernt")
        self.assertTrue(e["arch"]["pakete"][0]["wichtig"])
        self.assertEqual(e["arch"]["pakete"][0]["groesse"], 140000000)
        self.assertEqual(e["arch"]["laden"], 210000000)
        self.assertEqual(e["aur"]["pakete"][0]["neu"], "1.96-1")
        self.assertFalse(e["flatpak"]["da"])
        self.assertEqual((e["orchard"]["stand"], e["orchard"]["neu"]), (self.alt, self.neu))
        self.assertEqual(e["pacnew"], ["/etc/pacman.d/mirrorlist.pacnew"])
        self.assertEqual(e["neustart"], "", "Der laufende Kernel ist noch da")
        self.assertGreater(e["letztes"], 0)
        self.assertIn("--nocolor", self.aufrufe())
        self.assertNotIn("-Sy ", self.aufrufe(), "nie die echte Paketliste ohne -u auffrischen")
        self.assertFalse(os.path.exists("/tmp/boese") and os.path.getmtime("/tmp/boese") > time.time() - 60)

    def test_letztes_update_nur_wenn_abgeschlossen(self):
        e = self.suche()
        # Der zweite Lauf am 10. wurde nie abgeschlossen.
        self.assertEqual(time.strftime("%Y-%m-%d", time.localtime(e["letztes"])), "2026-12-01")

    def test_neustart_nach_neuem_kernel(self):
        self.schreib("kern", "6.12.1-arch1-1\n")
        self.assertEqual(self.suche()["neustart"], "kern")

    def test_orchard_weiter_als_github(self):
        sh(["git", "-C", self.klon, "pull", "-q"])
        sh(["git", "-C", self.klon, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "eigen"])
        self.assertEqual(self.suche()["orchard"]["neu"], "", "Wer weiter ist als GitHub, bekommt kein Update angeboten")

    def test_ohne_netz_und_ohne_werkzeug(self):
        self.schreib("offline", "")
        self.assertIn("nicht erreichbar", self.suche()["arch"]["fehler"]["de"])
        os.remove(self.env["PATH"].split(":")[0] + "/checkupdates")
        self.env["PATH"] = self.env["PATH"].split(":")[0] + ":/usr/bin:/bin"
        e = self.suche()
        self.assertIn("pacman-contrib", e["arch"]["fehler"]["de"])
        self.assertFalse(e["arch"]["da"])

    def test_getaktet_von_selbst_nicht(self):
        self.schreib("getaktet", "1")
        self.assertEqual(self.suche("--von-selbst"), {"ausgelassen": "getaktet"})
        self.assertNotIn("checkupdates", self.aufrufe() + " ")
        self.assertIn("arch", self.suche(), "Von Hand wird trotzdem gesucht")

    def test_nachrichten(self):
        jetzt = time.strftime("%a, %d %b %Y %H:%M:%S +0000", time.gmtime())
        inhalt = FEED.format(neu=jetzt).encode()

        class Feed(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200)
                self.end_headers()
                self.wfile.write(inhalt)

            def log_message(self, *_):
                pass
        server = http.server.HTTPServer(("127.0.0.1", 0), Feed)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.env["ORCHARD_FEED"] = f"http://127.0.0.1:{server.server_port}/"
        try:
            n = self.suche()["nachrichten"]
            self.assertEqual([x["titel"] for x in n], ["Neues zu pacman"], "Steuerzeichen weg, fremde Links und Altes nicht")
            os.makedirs(self.heim + "/.config/orchard")
            self.schreib(".config/orchard/einstellungen.json", '{"aktualisierung": {"nachrichten": false}}')
            self.assertEqual(self.suche()["nachrichten"], [])
        finally:
            server.shutdown()
            server.server_close()

    def test_hilfe_und_falscher_aufruf(self):
        self.assertTrue(subprocess.run([PROGRAMM, "--help"], env=self.env, capture_output=True, text=True).stdout.startswith("Aufruf:"))
        self.assertEqual(subprocess.run([PROGRAMM, "quatsch"], env=self.env, capture_output=True).returncode, 64)


class Installieren(Grund):
    def setUp(self):
        super().setUp()
        os.makedirs(self.heim + "/.local/state/orchard")
        self.schreib(".local/state/orchard/stand", self.alt + "\n")
        self.schreib("aur", "visual-studio-code-bin 1.95-1 -> 1.96-1\n")

    def lauf(self):
        with open(self.heim + "/.local/state/orchard/aktualisierung-lauf.json") as f:
            return json.load(f)["ergebnis"]

    def test_alles_der_reihe_nach(self):
        aus = self.im_terminal("alles", [("Weiter mit Enter", ""), ("Fortsetzen?", ""), ("Mit Enter schließen", "")])
        a = self.aufrufe()
        self.assertIn("sudo pacman -Syu\n", a)
        self.assertNotIn("noconfirm", a)
        self.assertIn("yay -Sua\n", a)
        self.assertNotIn("sudo yay", a)
        self.assertIn("install --keine-apps --ohne-login", a)
        self.assertLess(a.index("sudo pacman"), a.index("yay -Sua"))
        self.assertLess(a.index("yay -Sua"), a.index("install"))
        self.assertEqual(sh(["cat", self.heim + "/.local/state/orchard/stand"]), self.neu, "Der neue Stand ist vermerkt")
        self.assertIn("✓", aus)
        self.assertIn("pacdiff", aus)
        self.assertEqual(self.lauf(), "fertig")

    def test_nein_bei_pacman_stoppt_alles(self):
        self.schreib("sudo-rc", "1")
        aus = self.im_terminal("alles", [("Weiter mit Enter", ""), ("Fortsetzen?", "n"), ("Mit Enter schließen", "")])
        self.assertNotIn("yay -Sua", self.aufrufe())
        self.assertNotIn("install", self.aufrufe())
        self.assertIn("nicht gemacht", aus)
        self.assertEqual(self.lauf(), "fehler")

    def test_abbruch_vor_dem_start(self):
        self.im_terminal("alles", [("Weiter mit Enter", "\x03"), ("Mit Enter schließen", "")])
        self.assertNotIn("sudo", self.aufrufe())
        self.assertEqual(self.lauf(), "abgebrochen")

    def test_fremde_sperre_wird_nicht_geloescht(self):
        schreibe(self.w + "/var/lib/pacman/db.lck", "")
        aus = self.im_terminal("arch", [("Weiter mit Enter", ""), ("Mit Enter schließen", "")])
        self.assertTrue(os.path.exists(self.w + "/var/lib/pacman/db.lck"))
        self.assertNotIn("sudo", self.aufrufe())
        self.assertIn("sudo rm", aus)

    def test_akku_knapp(self):
        bat = self.w + "/sys/class/power_supply/BAT0"
        os.makedirs(bat)
        for n, w in (("type", "Battery"), ("capacity", "18"), ("status", "Discharging")):
            schreibe(f"{bat}/{n}", w + "\n")
        aus = self.im_terminal("arch", [("Trotzdem weitermachen?", "n"), ("Mit Enter schließen", "")])
        self.assertIn("Akku bei 18 %", aus)
        self.assertNotIn("sudo", self.aufrufe())

    def test_nur_einmal_gleichzeitig(self):
        os.makedirs(self.env["XDG_RUNTIME_DIR"], exist_ok=True)
        with open(self.env["XDG_RUNTIME_DIR"] + "/orchard-aktualisieren.lock", "w") as f:
            fcntl.flock(f, fcntl.LOCK_EX)
            aus = self.im_terminal("alles", [("Mit Enter schließen", "")])
            self.assertTrue(self.suche()["laeuft"])
        self.assertIn("läuft schon", aus)
        self.assertNotIn("sudo", self.aufrufe())

    def test_nur_im_terminal(self):
        p = subprocess.run([PROGRAMM, "alles"], env=self.env, stdin=subprocess.DEVNULL, capture_output=True, text=True)
        self.assertEqual(p.returncode, 1)
        self.assertNotIn("sudo", self.aufrufe())

    def test_nichts_zu_tun(self):
        self.schreib("arch", "")
        self.schreib("aur", "")
        self.schreib(".local/state/orchard/stand", self.neu + "\n")
        aus = self.im_terminal("alles", [("Mit Enter schließen", "")])
        self.assertIn("Alles ist aktuell", aus)
        self.assertEqual(self.lauf(), "fertig")


# Für den Lauf im Hintergrund: pkexec führt nichts aus, sondern schreibt auf und spielt pacman.
HINTERGRUND = {
    "pkexec": 'echo "pkexec $*" >>"$HOME/aufrufe"; echo "LC_ALL=$LC_ALL" >>"$HOME/aufrufe"; if [ -e "$HOME/pkexec-rc" ]; then cat "$HOME/pkexec-aus" 2>/dev/null; exit "$(cat "$HOME/pkexec-rc")"; fi; '
              'printf ":: Synchronizing package databases...\nPackages (2) linux-6.12.4 firefox-133.0.3\n linux-6.12.4 downloading...\n firefox downloading...\n( 1/2) upgrading linux\n( 2/2) upgrading firefox\n:: Running post-transaction hooks...\n"',
    "pacman": 'echo "pacman $*" >>"$HOME/aufrufe"; case "$1" in -Sup) printf "linux 140000000\nfirefox 70000000\n";; -Qq) exit 1;; -T) shift; for n in "$@"; do grep -qx -- "$n" "$HOME/vorhanden" 2>/dev/null || echo "$n"; done | grep . && exit 127; exit 0;; esac',
    "flatpak": 'echo "flatpak $*" >>"$HOME/aufrufe"; case "$1" in remote-ls) cat "$HOME/flatpak" 2>/dev/null;; update) echo "Updating app/org.gimp.GIMP/x86_64/stable";; esac',
    "notify-send": 'echo "notify-send $*" >>"$HOME/aufrufe"',
    "Hyprland": 'echo "Hyprland $*" >>"$HOME/aufrufe"; [ ! -e "$HOME/hypr-kaputt" ]',
    "systemctl": 'exit 0',
    "qs": 'exit 0',
}


class ImHintergrund(Grund):
    def setUp(self):
        super().setUp()
        b = self.env["PATH"].split(":")[0]
        for n, text in HINTERGRUND.items():
            with open(f"{b}/{n}", "w") as f:
                f.write("#!/bin/sh\n" + text + "\n")
            os.chmod(f"{b}/{n}", 0o755)
        os.makedirs(self.heim + "/.local/state/orchard")
        self.schreib(".local/state/orchard/stand", self.alt + "\n")
        self.schreib("aur", "visual-studio-code-bin 1.95-1 -> 1.96-1\n")
        self.schreib("flatpak", "org.gimp.GIMP\t3.0.2\t120.5 MB\tGIMP\n")
        self.schreib("vorhanden", "git\n")
        # Der neue Stand auf „GitHub“ bringt Oberfläche, Programme, Hyprland und eine längere Paketliste mit.
        g = self.github
        for d in ("orchard", "packages", "bin", "hypr", "menue"):
            os.makedirs(f"{g}/{d}", exist_ok=True)
        schreibe(g + "/orchard/shell.qml", "// neu\n")
        schreibe(g + "/packages/pacman.txt", "git\nneues-paket  # neu\n--overwrite=*\n$(touch /tmp/boese2)\n")
        schreibe(g + "/bin/orchard-probe", "#!/bin/sh\n")
        schreibe(g + "/hypr/hyprland.lua", "-- neu\n")
        schreibe(g + "/menue/orchard-probe.desktop", "[Desktop Entry]\n")
        git = ["git", "-C", g, "-c", "user.name=t", "-c", "user.email=t@t"]
        sh(git + ["add", "."])
        sh(git + ["commit", "-qm", "drei"])
        self.neu = sh(["git", "-C", g, "rev-parse", "HEAD"])
        os.makedirs(self.heim + "/.config/quickshell/orchard", exist_ok=True)
        schreibe(self.heim + "/.config/quickshell/orchard/shell.qml", "// alt\n")

    def los(self, *mehr):
        p = subprocess.run([PROGRAMM, "los", *mehr], env=self.env, capture_output=True, text=True, timeout=60)
        with open(self.heim + "/.local/state/orchard/aktualisierung-lauf.json") as f:
            return p.returncode, json.load(f)

    def pkexec(self):
        return [z for z in self.aufrufe().splitlines() if z.startswith("pkexec ")]

    def test_ein_knopf_alles(self):
        rc, z = self.los("--trotzdem")
        self.assertEqual((rc, z["ergebnis"]), (0, "fertig"), z)
        self.assertEqual(self.pkexec(), ["pkexec /usr/bin/pacman -Syu --noconfirm --noprogressbar --color never --needed -- neues-paket"],
                         "genau ein Aufruf als root, feste Argumente, nur saubere Paketnamen")
        a = self.aufrufe()
        self.assertIn("LC_ALL=C", a)
        self.assertNotIn("sudo", a)
        self.assertIn("flatpak update -y --noninteractive", a)
        self.assertNotIn("yay -S", a, "AUR braucht einen eigenen Blick im Terminal")
        self.assertEqual([s["id"] + ":" + s["zustand"] for s in z["schritte"]], ["arch:fertig", "flatpak:fertig", "orchard:fertig", "aur:selbst"])
        self.assertEqual((z["aur"], z["prozent"]), (1, 100))
        self.assertLess(a.index("pkexec"), a.index("flatpak update"))
        # Orchard ist eingerichtet und das Alte gesichert.
        self.assertEqual(sh(["cat", self.heim + "/.local/state/orchard/stand"]), self.neu)
        self.assertEqual(sh(["cat", self.heim + "/.config/quickshell/orchard/shell.qml"]), "// neu")
        self.assertTrue(os.access(self.heim + "/.local/bin/orchard-probe", os.X_OK))
        self.assertTrue(os.path.isfile(self.heim + "/.config/hypr/hyprland.lua"))
        self.assertTrue(os.path.isfile(self.heim + "/.local/share/applications/orchard-probe.desktop"))
        sicher = self.heim + "/.local/share/orchard-dots-backup"
        alt = [d for d in os.listdir(sicher) if d.startswith("vorher-")]
        self.assertEqual(sh(["cat", f"{sicher}/{alt[0]}/quickshell-orchard/shell.qml"]), "// alt")
        self.assertIn("Hyprland --verify-config", a)
        self.assertIn("upgrading firefox", sh(["cat", self.heim + "/.local/state/orchard/aktualisierung-protokoll.txt"]))
        self.assertIn("notify-send", a)
        self.assertFalse(os.path.exists("/tmp/boese2") and os.path.getmtime("/tmp/boese2") > time.time() - 60)

    def test_hyprland_lehnt_ab_nichts_ersetzt(self):
        self.schreib("hypr-kaputt", "")
        rc, z = self.los("--trotzdem")
        self.assertEqual((z["ergebnis"], z["meldung"]["art"]), ("fehler", "orchard"))
        self.assertEqual(sh(["cat", self.heim + "/.config/quickshell/orchard/shell.qml"]), "// alt")
        self.assertEqual(sh(["cat", self.heim + "/.local/state/orchard/stand"]), self.alt)

    def test_konflikt_haelt_an(self):
        self.schreib("pkexec-rc", "1")
        self.schreib("pkexec-aus", ":: foo and bar are in conflict. Remove bar? [y/N]\nerror: unresolvable package conflicts detected\n")
        rc, z = self.los("--trotzdem")
        self.assertEqual((rc, z["ergebnis"], z["meldung"]["art"]), (1, "fehler", "konflikt"))
        self.assertNotIn("flatpak update", self.aufrufe(), "auf ein halb aktualisiertes System kommt nichts weiter")
        self.assertEqual(sh(["cat", self.heim + "/.config/quickshell/orchard/shell.qml"]), "// alt")
        self.assertEqual(z["schritte"][0]["zustand"], "fehler")

    def test_passwort_abgebrochen(self):
        self.schreib("pkexec-rc", "126")
        rc, z = self.los("--trotzdem")
        self.assertEqual((z["ergebnis"], z["meldung"]["art"]), ("abgebrochen", "abgebrochen"))
        self.assertNotIn("notify-send", self.aufrufe())

    def test_fremde_sperre(self):
        schreibe(self.w + "/var/lib/pacman/db.lck", "")
        rc, z = self.los("--trotzdem")
        self.assertEqual((z["ergebnis"], z["meldung"]["art"]), ("gestoppt", "sperre"))
        self.assertEqual(self.pkexec(), [])
        self.assertTrue(os.path.exists(self.w + "/var/lib/pacman/db.lck"))

    def test_akku_knapp_warnt(self):
        bat = self.w + "/sys/class/power_supply/BAT0"
        os.makedirs(bat)
        for n, w in (("type", "Battery"), ("capacity", "18"), ("status", "Discharging")):
            schreibe(f"{bat}/{n}", w + "\n")
        rc, z = self.los()
        self.assertEqual((z["ergebnis"], z["meldung"]["art"]), ("gestoppt", "warnung"))
        self.assertEqual(self.pkexec(), [])
        self.assertEqual(self.los("--trotzdem")[1]["ergebnis"], "fertig", "nach ausdrücklichem Ja geht es")

    def test_nachricht_mit_handgriff(self):
        jetzt = time.strftime("%a, %d %b %Y %H:%M:%S +0000", time.gmtime())
        inhalt = ('<?xml version="1.0"?><rss><channel><item><title>glibc 2.41 update requires manual intervention</title>'
                  f'<link>https://archlinux.org/news/glibc/</link><pubDate>{jetzt}</pubDate><description>Bitte vorher lesen.</description></item>'
                  f'<item><title>Neue Spiegel</title><link>https://archlinux.org/news/spiegel/</link><pubDate>{jetzt}</pubDate></item></channel></rss>').encode()

        class Feed(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200)
                self.end_headers()
                self.wfile.write(inhalt)

            def log_message(self, *_):
                pass
        server = http.server.HTTPServer(("127.0.0.1", 0), Feed)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.env["ORCHARD_FEED"] = f"http://127.0.0.1:{server.server_port}/"
        try:
            self.assertEqual([n["hand"] for n in self.suche()["nachrichten"]], [True, False])
            rc, z = self.los("--trotzdem")
            self.assertEqual((z["ergebnis"], z["meldung"]["art"], z["meldung"]["adresse"]), ("gestoppt", "nachricht", "https://archlinux.org/news/glibc/"))
            self.assertEqual(self.pkexec(), [])
            self.assertNotEqual(subprocess.run([PROGRAMM, "gelesen", "https://boese.example/"], env=self.env).returncode, 0)
            subprocess.run([PROGRAMM, "gelesen", "https://archlinux.org/news/glibc/"], env=self.env, check=True)
            self.assertEqual(self.los("--trotzdem")[1]["ergebnis"], "fertig", "erledigt und gelesen: weiter")
        finally:
            server.shutdown()
            server.server_close()

    def test_nur_einmal_gleichzeitig(self):
        os.makedirs(self.env["XDG_RUNTIME_DIR"], exist_ok=True)
        with open(self.env["XDG_RUNTIME_DIR"] + "/orchard-aktualisieren.lock", "w") as f:
            fcntl.flock(f, fcntl.LOCK_EX)
            p = subprocess.run([PROGRAMM, "los"], env=self.env, capture_output=True, timeout=30)
        self.assertEqual(p.returncode, 0)
        self.assertEqual(self.pkexec(), [])

    def test_nichts_zu_tun(self):
        for n in ("arch", "aur", "flatpak"):
            self.schreib(n, "")
        self.schreib(".local/state/orchard/stand", self.neu + "\n")
        rc, z = self.los("--trotzdem")
        self.assertEqual((z["ergebnis"], z["schritte"]), ("fertig", []))
        self.assertEqual(self.pkexec(), [])

    def test_link_wird_nicht_ersetzt(self):
        os.rename(self.heim + "/.config/quickshell/orchard", self.heim + "/eigen")
        os.symlink(self.heim + "/eigen", self.heim + "/.config/quickshell/orchard")
        p = subprocess.run([PROGRAMM, "dateien"], env=self.env, capture_output=True, text=True)
        self.assertEqual(p.returncode, 1)
        self.assertTrue(os.path.islink(self.heim + "/.config/quickshell/orchard"))


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0], "-q"], verbosity=1)
