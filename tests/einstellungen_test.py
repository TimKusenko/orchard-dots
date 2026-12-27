"""Prüft bin/orchard-system mit erfundenem System (Temp-Ordner, Attrappen für timedatectl, hostnamectl, pacman, lspci)."""
import json
import os
import stat
import subprocess
import tempfile
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-system")

TIMEDATECTL = r'''#!/bin/sh
echo "timedatectl $*" >> "$PROTOKOLL"
case "$1" in
  show) printf 'Timezone=Europe/Berlin\nNTP=yes\nNTPSynchronized=no\nCanNTP=yes\n' ;;
  list-timezones) printf 'Africa/Abidjan\nEurope/Berlin\nUTC\n' ;;
esac
'''
HOSTNAMECTL = '#!/bin/sh\necho "hostnamectl $*" >> "$PROTOKOLL"\n'
PACMAN = '#!/bin/sh\necho "pacman $*" >> "$PROTOKOLL"\n[ "$1" = -Qdtq ] && printf \'alt1\\nalt2\\n\'\nexit 0\n'
LSPCI = '#!/bin/sh\nprintf \'00:02.0 "VGA compatible controller" "Intel Corporation" "UHD Graphics 620" -r07 "Acer" "x"\\n00:1f.3 "Audio device" "Intel Corporation" "Sunrise" "" ""\\n\'\n'
LSCPU = '#!/bin/sh\nprintf "Architecture: aarch64\\nModel name: Cortex-A76\\n"\n'
XDGMIME = '#!/bin/sh\necho "xdg-mime $*" >> "$PROTOKOLL"\nexit 1\n'


def lesen(pfad):
    with open(pfad) as f:
        return f.read()


class System(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        t = self.tmp.name
        self.bin = os.path.join(t, "bin")
        self.heim = os.path.join(t, "heim")
        self.wurzel = os.path.join(t, "wurzel")
        self.prot = os.path.join(t, "protokoll")
        os.makedirs(self.bin)
        os.makedirs(self.heim)
        for name, inhalt in (("timedatectl", TIMEDATECTL), ("hostnamectl", HOSTNAMECTL), ("pacman", PACMAN), ("lspci", LSPCI), ("xdg-mime", XDGMIME), ("lscpu", LSCPU)):
            p = os.path.join(self.bin, name)
            with open(p, "w") as f:
                f.write(inhalt)
            os.chmod(p, os.stat(p).st_mode | stat.S_IEXEC)
        self.datei("wurzel/proc/cpuinfo", "processor\t: 0\nmodel name\t: Intel(R) Core(TM) i3-8130U CPU @ 2.20GHz\nprocessor\t: 1\nmodel name\t: x\n")
        self.datei("wurzel/proc/meminfo", "MemTotal:        8000000 kB\nMemFree: 1 kB\n")
        self.datei("wurzel/proc/uptime", "3725.12 100.0\n")
        self.datei("wurzel/etc/os-release", 'NAME="Arch Linux"\nPRETTY_NAME="Arch Linux"\n')
        self.datei("wurzel/etc/hostname", "acer\n")
        self.datei("wurzel/sys/class/dmi/id/sys_vendor", "Acer\n")
        self.datei("wurzel/sys/class/dmi/id/product_name", "Aspire A315\n")
        self.datei("wurzel/sys/class/power_supply/BAT0/type", "Battery\n")
        self.datei("wurzel/sys/class/power_supply/BAT0/energy_full", "36000000\n")
        self.datei("wurzel/sys/class/power_supply/BAT0/energy_full_design", "40000000\n")
        self.datei("wurzel/sys/class/power_supply/BAT0/cycle_count", "212\n")
        self.datei("wurzel/usr/share/X11/xkb/rules/base.lst",
                   "! model\n  pc105  Generic\n\n! layout\n  us              English (US)\n  de              German\n\n"
                   "! variant\n  nodeadkeys      de: German (no dead keys)\n  intl            us: English (US, intl.)\n\n! option\n  grp  Switching\n")
        self.datei("wurzel/var/cache/pacman/pkg/a.pkg.tar.zst", "x" * 5000)
        self.datei("heim/.local/share/Trash/files/weg.txt", "weg")
        self.datei("heim/.local/share/Trash/info/weg.txt.trashinfo", "[Trash Info]\n")
        self.datei("heim/.local/share/recently-used.xbel", "<xbel/>")
        self.datei("heim/.cache/thumbnails/normal/a.png", "png")
        self.datei("heim/.local/state/orchard/stand", "0123456789abcdef\n")
        apps = "daten/applications"
        self.datei(f"{apps}/firefox.desktop", "[Desktop Entry]\nType=Application\nName=Firefox\nMimeType=text/html;x-scheme-handler/http;x-scheme-handler/https;\n")
        self.datei(f"{apps}/chromium.desktop", "[Desktop Entry]\nType=Application\nName=Chromium\nMimeType=x-scheme-handler/http;\n[Desktop Action neu]\nName=Neues Fenster\n")
        self.datei(f"{apps}/versteckt.desktop", "[Desktop Entry]\nType=Application\nName=Weg\nHidden=true\nMimeType=x-scheme-handler/http;\n")
        self.datei(f"{apps}/orchard-fotos.desktop", "[Desktop Entry]\nType=Application\nName=Fotos\nMimeType=image/png;image/jpeg;\n")

    def tearDown(self):
        self.tmp.cleanup()

    def datei(self, rel, inhalt):
        p = os.path.join(self.tmp.name, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write(inhalt)
        return p

    def lauf(self, *args, code=0):
        env = {"PATH": self.bin + ":/usr/bin:/bin", "HOME": self.heim, "PROTOKOLL": self.prot, "ORCHARD_WURZEL": self.wurzel,
               "XDG_DATA_DIRS": os.path.join(self.tmp.name, "daten"), "LC_ALL": "C"}
        r = subprocess.run(["python3", HELFER] + list(args), capture_output=True, text=True, env=env, timeout=30)
        self.assertEqual(r.returncode, code, r.stderr)
        return json.loads(r.stdout) if code == 0 else r

    def protokoll(self):
        return lesen(self.prot) if os.path.exists(self.prot) else ""

    def test_info(self):
        i = self.lauf("info")
        self.assertEqual(i["rechner"], "acer")
        self.assertEqual(i["cpu"], "Intel(R) Core(TM) i3-8130U CPU @ 2.20GHz")
        self.assertEqual(i["kerne"], 2)
        self.assertEqual(i["ram"], 8000000 * 1024)
        self.assertEqual(i["system"], "Arch Linux")
        self.assertEqual((i["hersteller"], i["modell"]), ("Acer", "Aspire A315"))
        self.assertEqual(i["gpu"], ["Intel UHD Graphics 620"])
        self.assertEqual(i["laufzeit"], 3725)
        self.assertEqual(i["akku"], {"gesundheit": 90, "zyklen": 212})
        self.assertEqual(i["orchard"], "0123456")

    def test_info_arm_und_doppelter_hersteller(self):
        self.datei("wurzel/proc/cpuinfo", "processor\t: 0\nCPU part\t: 0xd0b\n")
        self.datei("wurzel/sys/class/dmi/id/sys_vendor", "QEMU\n")
        self.datei("wurzel/sys/class/dmi/id/product_name", "QEMU Virtual Machine\n")
        i = self.lauf("info")
        self.assertEqual(i["cpu"], "Cortex-A76")
        self.assertEqual((i["hersteller"], i["modell"]), ("QEMU", "Virtual Machine"))

    def test_rechnername(self):
        self.assertEqual(self.lauf("rechnername", "mein-acer"), {"ok": True})
        self.assertIn("hostnamectl set-hostname mein-acer", self.protokoll())
        for schlecht in ("-boese", "a b", "x;rm", "ä", "a" * 64, ""):
            self.assertFalse(self.lauf("rechnername", schlecht)["ok"], schlecht)
        self.assertEqual(self.protokoll().count("hostnamectl"), 1)

    def test_speicher(self):
        s = self.lauf("speicher")
        self.assertTrue(s["platten"] and s["platten"][0]["groesse"] > 0)
        teile = {t["id"]: t for t in s["teile"]}
        self.assertGreater(teile["paketcache"]["groesse"], 0)
        self.assertGreater(teile["papierkorb"]["groesse"], 0)
        self.assertIn("vorschaubilder", teile)
        self.assertEqual(s["verwaist"], ["alt1", "alt2"])
        self.assertNotIn("sudo", self.protokoll())

    def test_speicher_aufteilung(self):
        # pacman-Datenbank: ein Programm mit Startereintrag, eine Bibliothek ohne.
        self.datei("wurzel/var/lib/pacman/local/firefox-1/desc", "%NAME%\nfirefox\n\n%SIZE%\n3000000\n")
        self.datei("wurzel/var/lib/pacman/local/firefox-1/files", "%FILES%\nusr/share/applications/firefox.desktop\n")
        self.datei("wurzel/var/lib/pacman/local/glibc-1/desc", "%NAME%\nglibc\n\n%SIZE%\n2000000\n")
        self.datei("wurzel/var/lib/pacman/local/glibc-1/files", "%FILES%\nusr/lib/libc.so.6\nusr/share/applications/\n")
        self.datei("heim/Bilder/a.jpg", "b" * 9000)
        self.datei("heim/Musik/a.flac", "m" * 20000)
        self.datei("heim/Schreibtisch/notiz.txt", "n" * 5000)
        self.datei("heim/.config/user-dirs.dirs", 'XDG_DOCUMENTS_DIR="$HOME/Akten"\nXDG_DOWNLOAD_DIR="$HOME"\n')
        self.datei("heim/Akten/brief.txt", "d" * 9000)
        self.datei("heim/Downloads/x.iso", "i" * 9000)  # Downloads ist abgeschaltet (user-dirs = HOME)
        self.assertIsNone(self.lauf("speicher")["aufteilung"])
        m = self.lauf("speicher-messen")
        k = {x["id"]: x["groesse"] for x in m["aufteilung"]}
        self.assertEqual(list(k), ["system", "programme", "fotos", "videos", "musik", "dokumente", "downloads", "cache", "papierkorb", "sonstiges"])
        self.assertEqual((k["system"], k["programme"]), (2000000, 3000000))
        self.assertGreaterEqual(k["fotos"], 9000)
        self.assertGreaterEqual(k["musik"], 20000)
        self.assertGreaterEqual(k["dokumente"], 9000 + 5000)  # Akten (user-dirs) und Schreibtisch
        self.assertEqual(k["downloads"], 0)
        self.assertGreater(k["cache"], 0)  # Paketcache und Vorschaubilder
        self.assertGreater(k["papierkorb"], 0)
        # Danach sofort aus dem Merker, ohne neu zu messen.
        s = self.lauf("speicher")
        self.assertEqual(s["aufteilung"], m["aufteilung"])
        self.assertLess(s["alter"], 60)

    def test_cache_leeren_laesst_orchard(self):
        self.datei("heim/.cache/fremd/x", "x")
        self.datei("heim/.cache/orchard/wolken/google/vfs/offen.txt", "noch nicht hochgeladen")
        self.datei("heim/.cache/rclone/x", "x")
        self.assertTrue(self.lauf("leere", "cache")["ok"])
        self.assertEqual(sorted(os.listdir(os.path.join(self.heim, ".cache"))), ["orchard", "rclone"])
        self.assertTrue(os.path.exists(os.path.join(self.heim, ".cache/orchard/wolken/google/vfs/offen.txt")))

    def test_leere(self):
        self.assertTrue(self.lauf("leere", "papierkorb")["ok"])
        trash = os.path.join(self.heim, ".local/share/Trash")
        self.assertEqual(os.listdir(os.path.join(trash, "files")), [])
        self.assertEqual(os.listdir(os.path.join(trash, "info")), [])
        self.assertTrue(self.lauf("leere", "zuletzt")["ok"])
        self.assertFalse(os.path.exists(os.path.join(self.heim, ".local/share/recently-used.xbel")))
        self.assertTrue(self.lauf("leere", "vorschaubilder")["ok"])
        self.assertFalse(os.path.exists(os.path.join(self.heim, ".cache/thumbnails")))
        self.assertTrue(os.path.isdir(os.path.join(self.heim, ".cache")))
        g = os.path.join(self.heim, ".local/share/orchard/gespraeche")
        self.datei("heim/.local/share/orchard/gespraeche/0123456789abcdef.json", "{}")
        self.datei("heim/.local/share/orchard/gespraeche/notiz.txt", "bleibt")
        self.assertTrue(self.lauf("leere", "gespraeche")["ok"])
        self.assertEqual(os.listdir(g), ["notiz.txt"])
        self.assertFalse(self.lauf("leere", "/")["ok"])
        self.lauf("leere", code=2)

    def test_standard(self):
        l = {a["art"]: a for a in self.lauf("standard")}
        self.assertEqual([w["id"] for w in l["browser"]["wahl"]], ["chromium.desktop", "firefox.desktop"])
        self.assertEqual([w["id"] for w in l["bilder"]["wahl"]], ["orchard-fotos.desktop"])
        self.assertEqual(l["browser"]["jetzt"], "")
        # Bestehende Datei: andere Abschnitte und Einträge bleiben, alter Browser wird ersetzt.
        self.datei("heim/.config/mimeapps.list", "[Added Associations]\ntext/html=chromium.desktop;\n\n[Default Applications]\nx-scheme-handler/http=chromium.desktop;\nimage/png=orchard-fotos.desktop;\n")
        self.assertTrue(self.lauf("standard-setze", "browser", "firefox.desktop")["ok"])
        text = lesen(os.path.join(self.heim, ".config/mimeapps.list"))
        self.assertIn("[Added Associations]\ntext/html=chromium.desktop;", text)
        self.assertIn("image/png=orchard-fotos.desktop;", text)
        for t in ("x-scheme-handler/http", "x-scheme-handler/https", "text/html"):
            self.assertEqual(text.count(f"{t}=firefox.desktop;"), 1, t)
        self.assertNotIn("x-scheme-handler/http=chromium", text)
        self.assertEqual({a["art"]: a for a in self.lauf("standard")}["browser"]["jetzt"], "firefox.desktop")
        # Unbekannt, versteckt oder seltsam: nichts wird geschrieben.
        for art, prog in (("browser", "weg.desktop"), ("browser", "versteckt.desktop"), ("quatsch", "firefox.desktop"), ("browser", "../x.desktop")):
            self.assertFalse(self.lauf("standard-setze", art, prog)["ok"])
        self.assertEqual(lesen(os.path.join(self.heim, ".config/mimeapps.list")), text)

    def test_standard_neue_datei(self):
        self.assertTrue(self.lauf("standard-setze", "bilder", "orchard-fotos.desktop")["ok"])
        text = lesen(os.path.join(self.heim, ".config/mimeapps.list"))
        self.assertTrue(text.startswith("[Default Applications]\nimage/png=orchard-fotos.desktop;"))

    def test_tastaturen(self):
        t = self.lauf("tastaturen")
        self.assertEqual(t["belegungen"], [{"id": "us", "name": "English (US)"}, {"id": "de", "name": "German"}])
        self.assertIn({"id": "nodeadkeys", "belegung": "de", "name": "German (no dead keys)"}, t["varianten"])
        self.assertEqual(len(t["varianten"]), 2)

    def test_zeit(self):
        z = self.lauf("zeit")
        self.assertEqual(z["zone"], "Europe/Berlin")
        self.assertTrue(z["ntp"])
        self.assertFalse(z["synchron"])
        self.assertEqual(z["zonen"], ["Africa/Abidjan", "Europe/Berlin", "UTC"])

    def test_hilfe(self):
        r = subprocess.run(["python3", HELFER, "--help"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0)
        self.assertIn("orchard-system info", r.stdout)


if __name__ == "__main__":
    unittest.main()
