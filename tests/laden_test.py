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
        self.env = dict(os.environ, ORCHARD_LANG="de", ORCHARD_REPO=os.path.dirname(repo), PROTOKOLL=self.protokoll, PATH=self.bin + ":/usr/bin:/bin")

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
        self.assertEqual((d["version"], d["groesse"], d["herkunft"], d["da"], d["gibt"]), ("3.5.3-1", "481.16 KiB", "extra", False, True))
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

    def test_installiert(self):
        _, z = self.json("installiert", "-")
        self.assertEqual([t["paket"] for t in z[0]["treffer"]], ["firefox", "hyprland"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
