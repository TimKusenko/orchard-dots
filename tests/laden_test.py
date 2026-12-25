"""Prüft bin/orchard-laden mit Attrappen für pacman, sudo, yay und flatpak (kein Netz, nichts wird installiert)."""
import json
import os
import stat
import subprocess
import sys
import tempfile
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-laden")

PACMAN = r'''#!/bin/sh
echo "pacman $*" >> "$PROTOKOLL"
case "$1" in
  -Qq) printf 'firefox\nhyprland\n' ;;
  -Ss) printf 'extra/htop 3.5.3-1\n    Interactive process viewer\nextra/bashtop 0.9-1 [installed]\n    Linux resource monitor\n' ;;
  -Si) [ "$3" = htop ] || exit 1; printf 'Repository      : extra\nName            : htop\nVersion         : 3.5.3-1\nDescription     : Interactive process viewer\nURL             : https://htop.dev/\nDownload Size   : 150.89 KiB\nInstalled Size  : 481.16 KiB\n' ;;
  -Qo) case "$*" in *dienst*) echo "pacman-Aufruf mit verstecktem Starter" >&2; exit 3 ;; esac; printf '/x/firefox.desktop is owned by firefox 1-1\n' ;;
  -Qei) printf 'Name            : firefox\nVersion         : 1-1\nDescription     : Browser\n\nName            : hyprland\nVersion         : 1-1\nDescription     : Compositor\n' ;;
  *) exit 0 ;;
esac
'''
SUDO = '#!/bin/sh\necho "sudo $*" >> "$PROTOKOLL"\nexec "$@"\n'


class Laden(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.bin = os.path.join(self.tmp.name, "bin")
        os.makedirs(self.bin)
        self.protokoll = os.path.join(self.tmp.name, "protokoll")
        self.attrappe("pacman", PACMAN)
        self.attrappe("sudo", SUDO)
        repo = os.path.join(self.tmp.name, "repo", "packages")
        os.makedirs(repo)
        with open(os.path.join(repo, "apps.txt"), "w") as f:
            f.write("# Kommentar\nBrowser|firefox|Firefox|repo|firefox\nBrowser|chrome|Google Chrome|aur|google-chrome\nKaputt|x|X|repo|$(rm -rf ~)\n")
        with open(os.path.join(repo, "pacman.txt"), "w") as f:
            f.write("# Orchard\nhyprland\n")
        self.env = dict(os.environ, ORCHARD_LANG="de", ORCHARD_REPO=os.path.dirname(repo), PROTOKOLL=self.protokoll, PATH=self.bin + ":/usr/bin:/bin", ORCHARD_APPSTREAM=os.path.join(self.tmp.name, "appstream"), XDG_CACHE_HOME=os.path.join(self.tmp.name, "puffer"))

    def tearDown(self):
        self.tmp.cleanup()

    def attrappe(self, name, inhalt):
        p = os.path.join(self.bin, name)
        with open(p, "w") as f:
            f.write(inhalt)
        os.chmod(p, os.stat(p).st_mode | stat.S_IEXEC)

    def rufe(self, *argv, eingabe="{}"):
        r = subprocess.run([sys.executable, HELFER, *argv], input=eingabe, capture_output=True, text=True, env=self.env)
        return r.returncode, r.stdout

    def json(self, *argv, eingabe="{}"):
        code, aus = self.rufe(*argv, eingabe=eingabe)
        return code, [json.loads(z) for z in aus.splitlines() if z.startswith("{")]

    def befehle(self):
        try:
            with open(self.protokoll) as f:
                return f.read()
        except OSError:
            return ""

    def test_start(self):
        _, z = self.json("start", "-")
        o = z[0]
        self.assertEqual([t["name"] for t in o["themen"]], ["Browser"])  # kaputte Zeile fällt weg
        ff = o["themen"][0]["apps"][0]
        self.assertTrue(ff["da"])
        self.assertEqual(o["aur"], "")
        self.assertFalse(o["flatpak"])

    def test_suche(self):
        _, z = self.json("suche", "-", eingabe='{"text": "htop"}')
        t = z[0]["treffer"]
        self.assertEqual(t[0]["paket"], "htop")
        self.assertFalse(t[0]["da"])
        self.assertTrue(t[1]["da"])

    def test_suche_lehnt_sonderzeichen_ab(self):
        _, z = self.json("suche", "-", eingabe='{"text": "a; rm -rf /"}')
        self.assertEqual(z[0]["treffer"], [])
        self.assertNotIn("-Ss", self.befehle())

    def test_details(self):
        _, z = self.json("details", "-", eingabe='{"quelle": "repo", "paket": "htop"}')
        d = z[0]
        self.assertEqual((d["version"], d["groesse"], d["herkunft"], d["da"], d["gibt"]), ("3.5.3-1", "493 kB", "extra", False, True))
        _, z = self.json("details", "-", eingabe='{"quelle": "repo", "paket": "hyprland"}')
        self.assertTrue(z[0]["schutz"])

    def test_namen_streng(self):
        for paket in ["-Syu", "a b", "x;y", "$(id)", "../x", "", "A" * 200]:
            code, z = self.json("details", "-", eingabe=json.dumps({"quelle": "repo", "paket": paket}))
            self.assertEqual(code, 1, paket)
            self.assertIn("fehler", z[0])
        code, _ = self.rufe("tun", "installiere", "repo", "-Syu", eingabe="\n")
        self.assertEqual(code, 2)
        self.assertEqual(self.befehle(), "")

    def test_installieren_ohne_noconfirm(self):
        code, aus = self.rufe("tun", "installiere", "repo", "htop", eingabe="\n")
        self.assertEqual(code, 0)
        self.assertIn("sudo pacman -S --needed -- htop", self.befehle())
        self.assertNotIn("noconfirm", self.befehle())
        self.assertIn("$ sudo pacman -S --needed -- htop", aus)

    def test_orchard_pakete_bleiben(self):
        code, aus = self.rufe("tun", "entferne", "repo", "hyprland", eingabe="\n")
        self.assertEqual(code, 1)
        self.assertNotIn("-Rs", self.befehle())

    def test_aur_nur_mit_helfer(self):
        code, aus = self.rufe("tun", "installiere", "aur", "google-chrome", eingabe="\n")
        self.assertEqual(code, 1)
        self.assertIn("yay oder paru", aus)
        self.attrappe("yay", '#!/bin/sh\necho "yay $*" >> "$PROTOKOLL"\n')
        code, aus = self.rufe("tun", "installiere", "aur", "google-chrome", eingabe="\n")
        self.assertEqual(code, 0)
        self.assertIn("ACHTUNG", aus)
        self.assertIn("yay -S --needed -- google-chrome", self.befehle())
        self.assertNotIn("sudo yay", self.befehle())

    def ohne_checkout(self, konf_repo=None):
        """Helfer außerhalb des Checkouts, ohne ORCHARD_REPO und ohne ~/.local/share/orchard-dots."""
        weg = os.path.join(self.tmp.name, "woanders")
        os.makedirs(weg)
        kopie = os.path.join(weg, "orchard-laden")
        with open(HELFER) as q, open(kopie, "w") as z:
            z.write(q.read())
        env = dict(self.env, HOME=os.path.join(self.tmp.name, "heim"), XDG_CONFIG_HOME=os.path.join(self.tmp.name, "konf"))
        env.pop("ORCHARD_REPO")
        env.pop("ORCHARD_HOME", None)
        if konf_repo:
            os.makedirs(os.path.join(env["XDG_CONFIG_HOME"], "orchard"))
            with open(os.path.join(env["XDG_CONFIG_HOME"], "orchard", "repo"), "w") as f:
                f.write(konf_repo + "\n")
        return kopie, env

    def test_k8_ohne_liste_wird_nichts_entfernt(self):
        kopie, env = self.ohne_checkout()
        r = subprocess.run([sys.executable, kopie, "tun", "entferne", "repo", "htop"], input="\n", capture_output=True, text=True, env=env)
        self.assertEqual(r.returncode, 1)
        self.assertIn("nicht zu finden", r.stdout)
        self.assertNotIn("-Rs", self.befehle())
        r = subprocess.run([sys.executable, kopie, "details", "-"], input='{"quelle": "repo", "paket": "htop"}', capture_output=True, text=True, env=env)
        d = json.loads(r.stdout)
        self.assertTrue(d["schutz"])
        self.assertTrue(d["ohneListe"])

    def test_k8_repo_pfad_aus_konfiguration(self):
        kopie, env = self.ohne_checkout(konf_repo=self.env["ORCHARD_REPO"])
        r = subprocess.run([sys.executable, kopie, "start", "-"], input="{}", capture_output=True, text=True, env=env)
        o = json.loads(r.stdout)
        self.assertEqual([t["name"] for t in o["themen"]], ["Browser"])
        self.assertEqual(o["schutz"], ["hyprland"])
        r = subprocess.run([sys.executable, kopie, "tun", "entferne", "repo", "hyprland"], input="\n", capture_output=True, text=True, env=env)
        self.assertEqual(r.returncode, 1)
        self.assertIn("braucht Orchard selbst", r.stdout)
        r = subprocess.run([sys.executable, kopie, "tun", "entferne", "repo", "htop"], input="\n", capture_output=True, text=True, env=env)
        self.assertEqual(r.returncode, 0)
        self.assertIn("sudo pacman -Rs -- htop", self.befehle())

    def test_groesse_deutsch(self):
        import importlib.machinery, importlib.util
        sys.dont_write_bytecode = True  # kein __pycache__ in bin/
        lader = importlib.machinery.SourceFileLoader("laden", HELFER)
        m = importlib.util.module_from_spec(importlib.util.spec_from_loader("laden", lader))
        lader.exec_module(m)
        m.DE = True
        self.assertEqual(m.groesse_text("157.72 MiB"), "165 MB")
        self.assertEqual(m.groesse_text("1.10 GiB"), "1,2 GB")
        self.assertEqual(m.groesse_text("481.16 KiB"), "493 kB")
        self.assertEqual(m.groesse_text(""), "")
        self.assertTrue(m.beiwerk("gimp-help-de"))
        self.assertTrue(m.beiwerk("python-requests"))
        self.assertTrue(m.beiwerk("htop-git"))
        self.assertFalse(m.beiwerk("gimp"))
        self.assertFalse(m.beiwerk("firefox"))
        self.assertTrue(m.beiwerk("vlc-plugin-aom", {"vlc", "vlc-plugin-aom"}))
        self.assertFalse(m.beiwerk("vlc-plugin-aom", {"vlc-plugin-aom"}))
        self.assertFalse(m.beiwerk("vlc", {"vlc", "vlc-cli"}))

    def test_suche_ordnet_programme_vor_beiwerk(self):
        self.attrappe("pacman", PACMAN.replace("extra/bashtop 0.9-1 [installed]", "extra/htop-git 0.9-1"))
        code, z = self.json("suche", "-", eingabe='{"text": "htop"}')
        t = z[-1]["treffer"]
        self.assertEqual([x["paket"] for x in t], ["htop", "htop-git"])
        self.assertTrue(t[0]["programm"])
        self.assertFalse(t[1]["programm"])
        self.assertEqual(t[0]["name"], "Htop")

    def test_hole_mit_pkexec_fester_pfad_ohne_entfernen(self):
        self.attrappe("pkexec", '#!/bin/sh\necho "pkexec $*" >> "$PROTOKOLL"\necho ":: Retrieving packages..."\necho " htop-3.5 downloading..."\necho "(1/1) checking package integrity"\necho "(1/1) installing htop"\necho ":: Running post-transaction hooks..."\n')
        code, z = self.json("hole", "-", eingabe='{"paket": "htop"}')
        self.assertEqual(code, 0)
        self.assertTrue(z[-1]["fertig"])
        self.assertEqual(z[-1]["code"], 0)
        self.assertTrue(any(x.get("prozent", 0) >= 70 for x in z))
        b = self.befehle()
        self.assertIn("pkexec /usr/bin/pacman -S --needed --noconfirm --noprogressbar --color never -- htop", b)
        self.assertNotIn("-R", b)
        self.assertNotIn("sudo", b)

    def test_hole_meldet_abbruch(self):
        self.attrappe("pkexec", '#!/bin/sh\nexit 126\n')
        code, z = self.json("hole", "-", eingabe='{"paket": "htop"}')
        self.assertEqual(z[-1]["code"], 126)
        self.assertIn("Abgebrochen", z[-1]["fehler"])

    def test_hole_ohne_passwortabfrage_will_terminal(self):
        self.attrappe("pkexec", '#!/bin/sh\nexit 127\n')
        code, z = self.json("hole", "-", eingabe='{"paket": "htop"}')
        self.assertEqual(code, 1)
        self.assertIn({"terminal": True}, z)
        self.assertEqual(z[-1]["code"], 127)

    def test_hole_nur_gueltige_namen_und_nicht_doppelt(self):
        code, z = self.json("hole", "-", eingabe='{"paket": "--root=/"}')
        self.assertEqual(code, 1)
        self.assertIn("fehler", z[-1])
        code, z = self.json("hole", "-", eingabe='{"paket": "firefox"}')
        self.assertEqual(z[-1], {"fertig": True, "code": 0, "prozent": 100})
        self.assertNotIn("pkexec", self.befehle())

    def test_appstream_namen_und_zwischenspeicher(self):
        import gzip
        o = os.path.join(self.tmp.name, "appstream")
        os.makedirs(o)
        with gzip.open(os.path.join(o, "extra.xml.gz"), "wt", encoding="utf-8") as f:
            f.write('<components><component type="desktop-application"><id>htop.desktop</id><pkgname>htop</pkgname>'
                    '<name>Htop</name><name xml:lang="de">Htop-Anzeige</name><summary>Process viewer</summary>'
                    '<summary xml:lang="de">Zeigt laufende Prozesse</summary><icon type="stock">htop</icon></component></components>')
        code, z = self.json("suche", "-", eingabe='{"text": "htop"}')
        t = z[-1]["treffer"]
        self.assertEqual((t[0]["name"], t[0]["text"], t[0]["programm"]), ("Htop-Anzeige", "Zeigt laufende Prozesse", True))
        self.assertFalse(t[1]["programm"])  # bashtop hat keinen AppStream-Eintrag
        self.assertTrue(os.path.isfile(os.path.join(self.tmp.name, "puffer", "orchard", "laden-appstream.json")))

    def test_appstream_beschreibung_und_bild(self):
        import gzip
        o = os.path.join(self.tmp.name, "appstream")
        os.makedirs(o)
        with gzip.open(os.path.join(o, "extra.xml.gz"), "wt", encoding="utf-8") as f:
            f.write('<components><component type="desktop-application"><id>htop.desktop</id><pkgname>htop</pkgname><name>Htop</name>'
                    '<summary>Process viewer</summary><description><p>Shows   processes.</p><ul><li>Sort</li></ul></description>'
                    '<description xml:lang="de"><p>Zeigt Prozesse.</p><ul><li>Sortieren</li></ul></description>'
                    '<screenshots><screenshot type="default"><image type="source" width="1920">https://bild.example/gross.png</image>'
                    '<image type="thumbnail" width="624">https://bild.example/klein.png</image></screenshot>'
                    '<screenshot><image type="source">http://unsicher.example/x.png</image></screenshot></screenshots></component></components>')
        code, z = self.json("details", "-", eingabe='{"quelle": "repo", "paket": "htop"}')
        self.assertEqual(z[-1]["lang"], "Zeigt Prozesse.\n• Sortieren")
        self.assertEqual(z[-1]["bild"], "https://bild.example/klein.png")

    def test_installiert_programme_haben_starter(self):
        o = os.path.join(self.tmp.name, "starter")
        os.makedirs(o)
        open(os.path.join(o, "firefox.desktop"), "w").close()
        with open(os.path.join(o, "dienst.desktop"), "w") as f:
            f.write("[Desktop Entry]\nNoDisplay=true\n")
        self.env["ORCHARD_STARTER"] = o
        code, z = self.json("installiert", "-")
        p = {x["paket"]: x["programm"] for x in z[-1]["treffer"]}
        self.assertEqual(p, {"firefox": True, "hyprland": False})
        self.assertEqual(z[-1]["treffer"][0]["name"], "Firefox")  # aus der Vorschlagsliste

    def test_installiert(self):
        _, z = self.json("installiert", "-")
        self.assertEqual([t["paket"] for t in z[0]["treffer"]], ["firefox", "hyprland"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
