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


class Grund(unittest.TestCase):
    """Temp-Ordner mit Attrappen; die Tests stehen in den Unterklassen."""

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
        self.env = dict(os.environ, ORCHARD_LANG="de", ORCHARD_REPO=os.path.dirname(repo), PROTOKOLL=self.protokoll, PATH=self.bin + ":/usr/bin:/bin", ORCHARD_APPSTREAM=os.path.join(self.tmp.name, "appstream"), XDG_CACHE_HOME=os.path.join(self.tmp.name, "puffer"),
                        ORCHARD_NETZ="0", ORCHARD_PACMAN_SYNC=os.path.join(self.tmp.name, "sync"), ORCHARD_FLATHUB_XML=os.path.join(self.tmp.name, "flathub"))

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



class Laden(Grund):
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

    def test_kuratierte_liste_mit_diensten(self):
        repo = os.path.join(self.env["ORCHARD_REPO"], "packages")
        with open(os.path.join(repo, "laden.txt"), "w") as f:
            f.write("# Auswahl\nBüro|libreoffice|LibreOffice|repo|libreoffice-fresh\nInternet|firefox|Firefox|repo|firefox\n"
                    "Grafik|krita-flat|Krita|flatpak|org.kde.krita\nGrafik|boese|X|flatpak|kein.flatpak\n"
                    "+VPN|wireguard|WireGuard|repo|wireguard-tools\n+Hintergründe|arch|Arch|repo|archlinux-wallpaper\n")
        _, z = self.json("start", "-")
        o = z[0]
        self.assertEqual([t["name"] for t in o["themen"]], ["Büro", "Internet", "Grafik"])  # apps.txt zählt dann nicht
        self.assertEqual([a["paket"] for a in o["themen"][2]["apps"]], ["org.kde.krita"])
        self.assertEqual([t["name"] for t in o["dienste"]], ["VPN", "Hintergründe"])
        self.assertTrue(o["themen"][1]["apps"][0]["da"])
        self.assertEqual(o["drucker"], "fehlt")

    def test_echte_liste_ist_sauber(self):
        """packages/laden.txt im Repo: jede Zeile gültig, keine Dopplung, alle geforderten Kategorien."""
        import importlib.machinery, importlib.util
        sys.dont_write_bytecode = True
        lader = importlib.machinery.SourceFileLoader("laden", HELFER)
        m = importlib.util.module_from_spec(importlib.util.spec_from_loader("laden", lader))
        lader.exec_module(m)
        pakete, kategorien = set(), set()
        with open(os.path.join(HIER, "..", "packages", "laden.txt"), encoding="utf-8") as f:
            for z in f:
                z = z.strip()
                if not z or z.startswith("#"):
                    continue
                t = z.split("|")
                self.assertEqual(len(t), 5, z)
                self.assertIn(t[3], m.QUELLEN, z)
                self.assertTrue((m.FLATPAK if t[3] == "flatpak" else m.NAME).match(t[4]), z)
                self.assertNotIn(t[4], pakete, z)
                pakete.add(t[4])
                kategorien.add(t[0])
        for k in ("Büro", "Grafik", "Video", "Spiele", "Entwicklung", "Internet", "Sicherheit", "System", "Lernen", "+VPN", "+Drucker", "+Schriften", "+Hintergründe"):
            self.assertIn(k, kategorien)
        self.assertGreater(len(pakete), 100)
        with open(os.path.join(HIER, "..", "orchard", "apps", "laden", "katalog.json"), encoding="utf-8") as f:
            k = json.load(f)
        for n in kategorien:
            self.assertIn(n.lstrip("+"), k["kategorien"], n)

    def test_suche_mit_aur_ohne_sudo(self):
        self.attrappe("yay", '#!/bin/sh\necho "yay $*" >> "$PROTOKOLL"\nprintf \'aur/htop-vim 3.4-1 (+12 0.30)\\n    htop with vim keys\\naur/htop 1-1 (+1 0.0)\\n    doppelt\\naur/btop-bin 1.4-1 (+80 1.2) (Installed)\\n    Monitor\\n\'\n')
        code, z = self.json("suche", "-", eingabe='{"text": "htop"}')
        t = z[-1]["treffer"]
        aur = [x for x in t if x["quelle"] == "aur"]
        self.assertEqual([x["paket"] for x in aur], ["btop-bin", "htop-vim"])  # htop gibt es schon in Arch; nach Stimmen
        self.assertTrue(aur[0]["da"])
        self.assertEqual(aur[0]["stimmen"], 80)
        self.assertEqual(aur[0]["name"], "Btop")
        self.assertIn("yay -Ss --aur -- htop", self.befehle())
        self.assertNotIn("sudo", self.befehle())

    def test_bewertung_und_mehrere_bilder(self):
        import gzip
        o = os.path.join(self.tmp.name, "appstream")
        os.makedirs(o)
        with gzip.open(os.path.join(o, "extra.xml.gz"), "wt", encoding="utf-8") as f:
            f.write('<components origin="arch-extra"><component type="desktop-application"><id>org.htop.Htop</id><pkgname>htop</pkgname><name>Htop</name>'
                    '<icon type="cached" width="64" height="64">htop_htop.png</icon>'
                    '<screenshots><screenshot><image type="thumbnail" width="624">https://b.example/2.png</image></screenshot>'
                    '<screenshot type="default"><image type="thumbnail" width="624">https://b.example/1.png</image></screenshot></screenshots></component></components>')
        symbole = os.path.join(self.tmp.name, "icons", "arch-extra", "64x64")
        os.makedirs(symbole)
        open(os.path.join(symbole, "htop_htop.png"), "w").close()
        sterne = os.path.join(self.tmp.name, "odrs")
        os.makedirs(sterne)
        with open(os.path.join(sterne, "org.htop.Htop"), "w") as f:
            f.write('{"star0": 0, "star1": 1, "star2": 0, "star3": 0, "star4": 1, "star5": 2, "total": 4}')
        self.env["ORCHARD_ODRS"] = "file://" + sterne + "/"
        code, z = self.json("details", "-", eingabe='{"quelle": "repo", "paket": "htop", "bewertung": true}')
        d = z[-1]
        self.assertEqual(d["bilder"], ["https://b.example/1.png", "https://b.example/2.png"])
        self.assertEqual(d["bewertung"], {"schnitt": 3.8, "anzahl": 4, "verteilung": [1, 0, 0, 1, 2]})
        self.assertTrue(d["bilddatei"].endswith("arch-extra/64x64/htop_htop.png"))
        os.remove(os.path.join(sterne, "org.htop.Htop"))  # aus dem Zwischenspeicher, ohne neue Anfrage
        code, z = self.json("details", "-", eingabe='{"quelle": "repo", "paket": "htop", "bewertung": true}')
        self.assertEqual(z[-1]["bewertung"]["anzahl"], 4)
        code, z = self.json("details", "-", eingabe='{"quelle": "repo", "paket": "htop"}')
        self.assertIsNone(z[-1]["bewertung"])  # ausgeschaltet: keine Anfrage

    def test_bilder_nur_im_heimordner(self):
        heim = os.path.join(self.tmp.name, "heim")
        os.makedirs(heim)
        self.env["HOME"] = heim
        code, z = self.json("bilder", "-", eingabe=json.dumps({"ordner": "/etc"}))
        self.assertEqual(code, 1)
        code, z = self.json("bilder", "-", eingabe=json.dumps({"ordner": "~/Pictures/Wallpapers"}))
        self.assertEqual(code, 0)
        self.assertEqual(z[-1]["neu"], [] if not os.path.isdir("/usr/share/backgrounds/archlinux") else z[-1]["neu"])


# Ein i3 mit 8 GB und Intel-Grafik wie Tims Laptop
I3 = {"arch": "x86_64", "kerne": 4, "ram": 7800, "gpu": "intel", "cpu": "Intel Core i3-6006U", "cpu_hersteller": "intel", "frei": 60000, "akku": True, "bluetooth": True}


def lade_helfer():
    """bin/orchard-laden als Modul (ohne .py-Endung), um einzelne Funktionen direkt zu prüfen."""
    import importlib.machinery
    import importlib.util
    lader = importlib.machinery.SourceFileLoader("orchard_laden", HELFER)
    spec = importlib.util.spec_from_loader("orchard_laden", lader)
    m = importlib.util.module_from_spec(spec)
    lader.exec_module(m)
    return m


class Katalog(Grund):
    """orchard-laden index: ganzer Katalog aus AppStream, pacman-Datenbank, Flathub-Liste und Sternen (alles Attrappen)."""

    def desc(self, name, text, isize, deps=()):
        return ("%%NAME%%\n%s\n\n%%VERSION%%\n1-1\n\n%%DESC%%\n%s\n\n%%ISIZE%%\n%d\n\n%%ARCH%%\nx86_64\n\n" % (name, text, isize)
                + ("%%DEPENDS%%\n%s\n\n" % "\n".join(deps) if deps else ""))

    def daten(self):
        import gzip
        import io
        import tarfile
        o = os.path.join(self.tmp.name, "appstream")
        os.makedirs(o)
        with gzip.open(os.path.join(o, "extra.xml.gz"), "wt", encoding="utf-8") as f:
            f.write('<components origin="arch-extra">'
                    '<component type="desktop-application"><id>org.gimp.GIMP</id><pkgname>gimp</pkgname><name>GIMP</name><summary>Edit images</summary>'
                    '<categories><category>Graphics</category><category>RasterGraphics</category></categories><keywords><keyword>photo</keyword></keywords></component>'
                    '<component type="desktop-application"><id>org.blender.Blender</id><pkgname>blender</pkgname><name>Blender</name><summary>3D creation</summary>'
                    '<categories><category>Graphics</category><category>3DGraphics</category></categories></component>'
                    '<component type="desktop-application"><id>htop.desktop</id><pkgname>htop</pkgname><name>Htop</name><summary>Process viewer</summary>'
                    '<categories><category>System</category><category>Monitor</category></categories><recommends><memory>200</memory></recommends></component>'
                    '<component type="desktop-application"><id>nur.testing</id><pkgname>fehlt-in-quellen</pkgname><name>Weg</name></component>'
                    '<component type="addon"><id>org.gimp.GIMP.Plugin.Resynthesizer</id><pkgname>gimp-plugin-resynth</pkgname><name>Resynthesizer</name>'
                    '<summary>Fill areas</summary><extends>org.gimp.GIMP</extends></component></components>')
        sync = os.path.join(self.tmp.name, "sync")
        os.makedirs(sync)
        with tarfile.open(os.path.join(sync, "extra.db"), "w:gz") as tf:
            for name, text, gr, deps in [("gimp", "GNU Image Manipulation Program", 120_000_000, ["gtk3", "babl>=0.1"]),
                                         ("blender", "3D suite", 400_000_000, ["python"]), ("htop", "Process viewer", 500_000, ["ncurses"]),
                                         ("gimp-plugin-resynth", "Resynthesizer", 1_000_000, []), ("ttf-jetbrains-mono", "Typeface for developers", 9_000_000, []),
                                         ("otf-jetbrains-mono", "Typeface for developers (OTF)", 9_000_000, []), ("noto-fonts-cjk", "Chinese, Japanese, Korean", 300_000_000, []),
                                         ("papirus-icon-theme", "Papirus icons", 50_000_000, []), ("vulkan-intel", "Intel Vulkan", 20_000_000, []),
                                         ("nvidia-utils", "NVIDIA", 600_000_000, []), ("libfoo-docs", "Doku", 1, [])]:
                roh = self.desc(name, text, gr, deps).encode()
                info = tarfile.TarInfo(name + "-1-1/desc")
                info.size = len(roh)
                tf.addfile(info, io.BytesIO(roh))
        netz = os.path.join(self.tmp.name, "netz")
        os.makedirs(os.path.join(netz, "collection"))
        with open(os.path.join(netz, "collection", "popular"), "w") as f:
            json.dump({"totalPages": 1, "hits": [
                {"app_id": "org.gimp.GIMP", "name": "GIMP", "type": "desktop-application", "installs_last_month": 90000, "main_categories": "graphics"},
                {"app_id": "com.example.Neu", "name": "Neuling", "summary": "Ganz neu", "type": "desktop-application", "installs_last_month": 50,
                 "added_at": "1798000000", "main_categories": "office", "sub_categories": ["WordProcessor"], "arches": ["x86_64"],
                 "runtime": "org.gnome.Platform/x86_64/50", "icon": "https://dl.flathub.example/neu.png", "verification_verified": "True"},
                {"app_id": "org.arm.NurArm", "name": "Nur ARM", "type": "desktop-application", "arches": ["aarch64"], "main_categories": "utility"},
                {"app_id": "kaputt;rm", "name": "X", "type": "desktop-application"},
                {"app_id": "org.example.Konsole", "type": "console-application"}]}, f)
        with open(os.path.join(netz, "ratings"), "w") as f:
            json.dump({"org.gimp.GIMP.desktop": {"star1": 1, "star5": 9}, "com.example.Neu": {"star4": 2}, "kaputt id": {"star5": 3}}, f)
        with open(os.path.join(netz, "pkgstats"), "w") as f:
            json.dump({"packagePopularities": [{"name": "htop", "popularity": 40.5}, {"name": "gimp", "popularity": 20}]}, f)
        self.env.update(ORCHARD_NETZ="1", ORCHARD_FLATHUB_API="file://" + netz, ORCHARD_ODRS="file://" + netz + "/ratings/",
                        ORCHARD_PKGSTATS="file://" + netz + "/pkgstats", ORCHARD_FAKTEN=json.dumps(I3))
        with open(os.path.join(self.tmp.name, "repo", "packages", "laden.txt"), "w") as f:
            f.write("Grafik|gimp|GIMP|repo|gimp\n")
        return netz

    def katalog(self):
        with open(os.path.join(self.tmp.name, "puffer", "orchard", "laden-katalog.json"), encoding="utf-8") as f:
            f.readline()
            return json.loads(f.readline())

    def test_index_baut_katalog(self):
        self.daten()
        code, z = self.json("index", "-")
        self.assertEqual(code, 0, z)
        self.assertTrue(z[-1]["neu"])
        k = self.katalog()
        p = {f: i for i, f in enumerate(k["felder"])}
        apps = {r[p["paket"]]: r for r in k["apps"]}
        # Arch-Programme aus AppStream (nur, was die Quellen kennen), Flathub dazu; GIMP nur einmal, mit Flathub als zweitem Weg
        self.assertEqual(sorted(apps), ["blender", "com.example.Neu", "gimp", "htop", "org.arm.NurArm"])
        g = apps["gimp"]
        self.assertEqual((g[p["quelle"]], g[p["kat"]], g[p["unter"]], g[p["fp"]], g[p["groesse"]]), ("repo", "grafik", "malen", "org.gimp.GIMP", 120_000_000))
        self.assertEqual((g[p["sterne"]], g[p["stimmen"]]), (46, 10))  # 4,6 Sterne aus der Gesamtliste
        self.assertIn("a", g[p["merk"]])  # aus der Orchard-Auswahl
        self.assertIn("w", g[p["merk"]])  # GTK3: läuft unter Wayland
        self.assertIn("photo", g[p["worte"]])
        n = apps["com.example.Neu"]
        self.assertEqual((n[p["quelle"]], n[p["kat"]], n[p["unter"]], n[p["neu"]], n[p["bild"]]), ("flatpak", "buero", "text", 1798000000, "https://dl.flathub.example/neu.png"))
        self.assertIn("v", n[p["merk"]])
        # Beliebtheit: pkgstats und Flathub-Installationen; sortiert, Beliebtestes zuerst
        self.assertEqual(k["apps"][0][p["paket"]], "gimp")
        self.assertGreater(apps["htop"][p["pop"]], apps["com.example.Neu"][p["pop"]])
        # Läuft bei dir? Blender: 3D auf Intel → gelb; Programm nur für ARM → rot; htop → grün und „passt gut“
        self.assertEqual(apps["blender"][p["ampel"]], 1)
        self.assertEqual(apps["org.arm.NurArm"][p["ampel"]], 2)
        self.assertEqual((apps["htop"][p["ampel"]], apps["htop"][p["grund"]]), (0, "Läuft gut"))
        # „Passt gut“ nur leicht und sicher unter Wayland: Neuling (GNOME-Laufzeit) ja, htop (Wayland unklar) und Blender nicht
        self.assertIn("p", apps["com.example.Neu"][p["merk"]])
        self.assertNotIn("p", apps["htop"][p["merk"]])
        self.assertNotIn("p", apps["blender"][p["merk"]])
        # Kategorien mit Anzahl und nur belegten Unterkategorien
        kats = {x["id"]: x for x in k["kategorien"]}
        self.assertEqual(kats["grafik"]["anzahl"], 2)
        self.assertEqual([u["id"] for u in kats["grafik"]["unter"]], ["malen", "3d"])
        # Bereiche: Schriften (eine je Familie), Themes, Treiber (passend zum Gerät empfohlen), Erweiterungen
        b = k["bereiche"]
        self.assertEqual(sorted(r[0] for r in b["schriften"]), ["noto-fonts-cjk", "ttf-jetbrains-mono"])
        self.assertEqual({r[0]: r[p["unter"]] for r in b["schriften"]}, {"noto-fonts-cjk": "sprachen", "ttf-jetbrains-mono": "code"})
        self.assertEqual([(r[0], r[p["unter"]]) for r in b["themes"]], [("papirus-icon-theme", "symbole")])
        treiber = {r[0]: r for r in b["treiber"]}
        self.assertEqual(sorted(treiber), ["nvidia-utils", "vulkan-intel"])  # nur, was es in den Quellen gibt
        self.assertIn("r", treiber["vulkan-intel"][p["merk"]])
        self.assertNotIn("r", treiber["nvidia-utils"][p["merk"]])
        self.assertEqual([(r[0], r[p["grund"]]) for r in b["erweiterungen"]], [("gimp-plugin-resynth", "Für GIMP")])
        self.assertEqual(k["quellen"]["pakete"], 11)
        # Zweiter Lauf: nichts geändert → sofort fertig, ohne neu zu bauen
        code, z = self.json("index", "-")
        self.assertFalse(z[-1]["neu"])
        # Ohne Flathub: nur Arch
        code, z = self.json("index", "-", eingabe='{"flathub": false}')
        self.assertTrue(z[-1]["neu"])
        self.assertEqual(sorted(r[p["paket"]] for r in self.katalog()["apps"]), ["blender", "gimp", "htop"])

    def test_index_ohne_netz_mit_altem_stand(self):
        netz = self.daten()
        self.json("index", "-")
        import shutil
        shutil.rmtree(netz)  # Netz weg: der gemerkte Stand bleibt, der Katalog auch
        code, z = self.json("index", "-", eingabe='{"neu": true}')
        self.assertEqual(code, 0)
        self.assertIn("com.example.Neu", [r[6] for r in self.katalog()["apps"]])
        # „netz: false“ fragt nie nach, auch wenn nichts gemerkt ist
        shutil.rmtree(os.path.join(self.tmp.name, "puffer"))
        code, z = self.json("index", "-", eingabe='{"netz": false}')
        self.assertEqual(z[-1]["quellen"]["flathub"], 0)
        self.assertEqual(z[-1]["quellen"]["sterne"], 0)

    def test_index_ohne_quellen(self):
        self.env["ORCHARD_FAKTEN"] = json.dumps(I3)
        code, z = self.json("index", "-")
        self.assertEqual((code, z[-1]["anzahl"]), (0, 0))

    def test_details_laeuft_bei_dir(self):
        self.daten()
        self.json("index", "-")
        code, z = self.json("details", "-", eingabe='{"quelle": "repo", "paket": "htop"}')
        lb = z[-1]["laeuft"]
        self.assertEqual((lb["ampel"], lb["satz"]), (0, "Läuft gut auf deinem Laptop"))
        self.assertTrue(any("Platz reicht" in x["text"] for x in lb["punkte"]))
        self.assertTrue(any("Arbeitsspeicher" in x["text"] for x in lb["punkte"]))

    def test_details_flatpak_ohne_flatpak(self):
        code, z = self.json("details", "-", eingabe='{"quelle": "flatpak", "paket": "org.example.App"}')
        d = z[-1]
        self.assertTrue(d["flatpakFehlt"])
        self.assertFalse(d["gibt"])  # ohne Netz und ohne Flatpak: nicht holbar
        self.assertIn("laeuft", d)

    def test_start_nennt_installierte_pakete(self):
        _, z = self.json("start", "-")
        self.assertEqual(z[0]["pakete"], ["firefox", "hyprland"])
        self.assertTrue(z[0]["katalog"].endswith("orchard/laden-katalog.json"))


class Einschaetzung(unittest.TestCase):
    """„Läuft bei dir?“ für einen i3 mit 8 GB und Intel-Grafik."""

    @classmethod
    def setUpClass(cls):
        os.environ["ORCHARD_LANG"] = "de"
        cls.m = lade_helfer()

    def an(self, kats, paket, deps=(), text=""):
        return self.m.anspruch(kats, paket, paket, deps, paket, text)

    def test_ampel(self):
        m = self.m
        leicht = m.einschaetzung(self.an(["Utility"], "gnome-calculator", ["gtk4"]), I3)
        self.assertEqual((leicht["ampel"], leicht["kurz"]), (0, "Läuft gut"))
        self.assertTrue(any("Wayland" in p["text"] for p in leicht["punkte"]))
        blender = m.einschaetzung(self.an(["Graphics", "3DGraphics"], "blender"), I3)
        self.assertEqual(blender["ampel"], 1)
        self.assertTrue(any(p["stufe"] == 1 and "3D" in p["text"] for p in blender["punkte"]))
        resolve = m.einschaetzung(self.an(["AudioVideo", "Video", "AudioVideoEditing"], "davinci-resolve"), I3)
        self.assertEqual((resolve["ampel"], resolve["kurz"]), (2, "Braucht NVIDIA"))
        self.assertEqual(m.einschaetzung(self.an(["Graphics", "3DGraphics"], "blender"), dict(I3, gpu="nvidia", kerne=16, ram=32000))["ampel"], 0)
        studio = m.einschaetzung(self.an(["Development", "IDE"], "android-studio"), I3)
        self.assertEqual((studio["ampel"], studio["kurz"]), (2, "Zu wenig Arbeitsspeicher"))
        arm = m.einschaetzung(self.an(["Utility"], "x"), I3, 0, ["aarch64"])
        self.assertEqual(arm["ampel"], 2)
        voll = m.einschaetzung(self.an(["Utility"], "x"), dict(I3, frei=100), 500 * 1024 * 1024)
        self.assertEqual((voll["ampel"], voll["kurz"]), (2, "Zu wenig Platz"))
        electron = m.einschaetzung(self.an(["Network", "Chat"], "discord", ["electron37"]), I3)
        self.assertEqual(electron["ampel"], 0)
        self.assertTrue(any(p["stufe"] == 3 and "XWayland" in p["text"] for p in electron["punkte"]))
        # Eigene Angabe des Programms (<requires><memory>) geht vor der Schätzung
        self.assertEqual(m.einschaetzung(m.anspruch(["Utility"], "x", "x", (), "x", "", "", 9000), I3)["kurz"], "Zu wenig Arbeitsspeicher")
        self.assertEqual(m.einschaetzung(m.anspruch(["Utility"], "x", "x", (), "x", "", "", 5000), I3)["ampel"], 1)
        # Gründe: Probleme zuerst, Hinweise zuletzt
        self.assertEqual([p["stufe"] for p in blender["punkte"]][0], 1)

    def test_kategorie(self):
        m = self.m
        self.assertEqual(m.kategorie(["Game", "Graphics", "ActionGame"]), ("spiele", "action"))
        self.assertEqual(m.kategorie(["Network", "WebBrowser"]), ("internet", "browser"))
        self.assertEqual(m.kategorie(["Audio", "Sequencer"]), ("medien", "musik"))
        self.assertEqual(m.kategorie(["Qt"]), ("werkzeuge", ""))

    def test_treiber_empfehlung(self):
        m = self.m
        self.assertTrue(m.treiber_empfohlen("intel amd", I3))
        self.assertFalse(m.treiber_empfohlen("nvidia", I3))
        self.assertTrue(m.treiber_empfohlen("cpu-intel akku", I3))
        self.assertFalse(m.treiber_empfohlen("cpu-intel akku", dict(I3, akku=False)))
        self.assertFalse(m.treiber_empfohlen("", I3))
        self.assertTrue(m.treiber_empfohlen("immer", {}))


if __name__ == "__main__":
    unittest.main(verbosity=1)
