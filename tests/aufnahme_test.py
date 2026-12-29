"""Prüft bin/orchard-aufnahme mit Attrappen für grim, slurp, wf-recorder, hyprctl, ffmpeg (nichts wird wirklich aufgenommen)."""
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest

sys.dont_write_bytecode = True
HELFER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bin", "orchard-aufnahme")
BIN = os.path.dirname(HELFER)

ATTRAPPEN = {
    # grim [-c] [-g geo|-o name] datei
    "grim": 'echo "grim $*" >>"$LOG"; for z; do :; done; printf "\\211PNG\\r\\n\\032\\n" >"$z"',
    "slurp": 'echo "slurp $*" >>"$LOG"; cat >"$LOG.slurp-ein" 2>/dev/null; [ -n "$SLURP_ABBRUCH" ] && exit 1; echo "10,20 300x200"',
    "hyprctl": 'case "$2" in monitors) echo \'[{"name":"eDP-1","focused":true,"activeWorkspace":{"id":1},"specialWorkspace":{"id":0}}]\';;'
               ' clients) echo \'[{"mapped":true,"hidden":false,"workspace":{"id":1},"at":[5,6],"size":[700,500]},'
               '{"mapped":true,"hidden":false,"workspace":{"id":4},"at":[0,0],"size":[9,9]}]\';; esac',
    "wl-copy": 'echo "wl-copy $*" >>"$LOG"; cat >/dev/null',
    "notify-send": 'echo "notify-send $*" >>"$LOG"',
    # Countdown (zaehler:N) endet gleich; mit ZAEHLER_ABBRUCH wie ein Klick auf „Abbrechen“.
    "qs": 'echo "qs $* $ORCHARD_ARGUMENT bild=$ORCHARD_VORSCHAU_BILD dauer=$ORCHARD_VORSCHAU_DAUER" >>"$LOG"; case "$ORCHARD_ARGUMENT" in zaehler:*)'
          ' [ -n "$ZAEHLER_ABBRUCH" ] && : >"$XDG_RUNTIME_DIR/orchard-aufnahme-abbruch"; exit 0;; esac;'
          ' case "$*" in *aufnahme.qml*) exec sleep 30;; esac',
    "pactl": 'case "$*" in "-f json list sources") echo \'[{"name":"alsa_output.x.monitor","description":"Mithören","monitor_of_sink":"alsa_output.x"},'
             '{"name":"alsa_input.usb-mikro","description":"USB-Mikrofon","monitor_of_sink":"n/a"}]\';;'
             ' get-default-source) echo alsa_input.usb-mikro;; *) echo "senke";; esac',
    "orchard-app": 'echo "orchard-app $*" >>"$LOG"',
    # wf-recorder -f datei …: läuft bis SIGINT, schreibt dann die Datei
    "wf-recorder": 'z="$2"; trap \'printf video >"$z"; exit 0\' INT; echo "wf-recorder $*" >>"$LOG"; while :; do sleep 0.1; done',
    "ffmpeg": 'echo "ffmpeg $*" >>"$LOG"; for z; do :; done; printf bild >"$z"',
    "ffprobe": 'echo "ffprobe $*" >>"$LOG"; echo \'{"streams":[{"width":1366,"height":768}],"format":{"duration":"12.5"}}\'',
}


class Aufnahme(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        t = self.tmp.name
        self.bin = os.path.join(t, "bin")
        os.makedirs(self.bin)
        for n, rumpf in ATTRAPPEN.items():
            with open(os.path.join(self.bin, n), "w") as f:
                f.write("#!/bin/sh\n" + rumpf + "\n")
            os.chmod(os.path.join(self.bin, n), 0o755)
        os.symlink(os.path.join(BIN, "orchard-ordner"), os.path.join(self.bin, "orchard-ordner"))
        self.heim = os.path.join(t, "heim")
        self.konf = os.path.join(self.heim, ".config")
        os.makedirs(os.path.join(self.konf, "orchard"))
        os.makedirs(os.path.join(self.konf, "quickshell", "orchard"))
        open(os.path.join(self.konf, "quickshell", "orchard", "aufnahme.qml"), "w").close()
        self.lauf = os.path.join(t, "lauf")
        os.makedirs(self.lauf)
        self.log = os.path.join(t, "log")
        self.env = {"PATH": self.bin + ":/usr/bin:/bin", "HOME": self.heim, "XDG_CONFIG_HOME": self.konf, "XDG_RUNTIME_DIR": self.lauf,
                    "XDG_CACHE_HOME": os.path.join(t, "cache"), "LOG": self.log, "ORCHARD_LANG": "de", "HYPRLAND_INSTANCE_SIGNATURE": "x"}

    def tearDown(self):
        subprocess.run([sys.executable, HELFER, "stopp"], env=self.env, capture_output=True, timeout=20)
        self.tmp.cleanup()

    def ruf(self, *a, eingabe=None, **env):
        r = subprocess.run([sys.executable, HELFER, *a], input=eingabe, capture_output=True, text=True, env=dict(self.env, **env), timeout=30)
        return r.returncode, r.stdout.strip(), r.stderr.strip()

    def logzeilen(self):
        try:
            with open(self.log) as f:
                return f.read().splitlines()
        except OSError:
            return []

    def einstellen(self, **w):
        with open(os.path.join(self.konf, "orchard", "einstellungen.json"), "w") as f:
            json.dump({"aufnahme": w}, f)

    def test_foto_bereich(self):
        code, aus, _ = self.ruf("foto", "bereich")
        self.assertEqual(code, 0)
        self.assertTrue(aus.startswith(os.path.join(self.heim, "Bilder", "Screenshots") + "/"), aus)
        self.assertTrue(aus.endswith(".png"))
        with open(aus, "rb") as f:
            self.assertEqual(f.read(4), b"\x89PNG")
        l = self.logzeilen()
        self.assertIn("grim -g 10,20 300x200 ", " ".join(l) + " ")
        self.assertTrue(any(z.startswith("wl-copy --type image/png") for z in l))
        self.assertTrue(any("nachher:" + aus in z for z in l), l)  # Vorschaubild statt Mitteilung
        self.assertEqual([n for n in os.listdir(os.path.dirname(aus)) if n.startswith(".")], [])

    def test_foto_abbruch_und_einstellungen(self):
        code, aus, _ = self.ruf("foto", "bereich", SLURP_ABBRUCH="1")
        self.assertEqual((code, aus), (1, ""))
        self.assertFalse(any(z.startswith("grim") for z in self.logzeilen()))
        ziel = os.path.join(self.tmp.name, "Eigene")
        self.einstellen(ordner=ziel, kopieren=False, vorschauBild=False, zeiger=True)
        code, aus, _ = self.ruf("foto", "ganz")
        self.assertEqual(code, 0)
        self.assertEqual(os.path.dirname(aus), ziel)
        l = self.logzeilen()
        self.assertIn("grim -c -o eDP-1 ", " ".join(l) + " ")
        self.assertFalse(any(z.startswith("wl-copy") for z in l))
        self.assertTrue(any(z.startswith("notify-send") for z in l))

    def test_fenster_nur_sichtbare(self):
        code, _, _ = self.ruf("foto", "fenster", "--still")
        self.assertEqual(code, 0)
        with open(self.log + ".slurp-ein") as f:
            self.assertEqual(f.read(), "5,6 700x500\n")
        self.assertTrue(any(z.startswith("slurp") and z.endswith(" -r") for z in self.logzeilen()))
        self.assertFalse(any("nachher" in z for z in self.logzeilen()))  # --still

    def test_video_start_status_stopp(self):
        code, aus, _ = self.ruf("video", "bereich", "--ton", "system")
        self.assertEqual(code, 0)
        self.assertTrue(aus.endswith(".mp4"))
        self.assertIn("Bildschirmaufnahmen", aus)
        code, st, _ = self.ruf("status")
        st = json.loads(st)
        self.assertTrue(st["laeuft"])
        self.assertEqual(st["datei"], aus)
        self.assertEqual(st["ton"], "system")
        l = self.logzeilen()
        self.assertTrue(any(z.startswith("wf-recorder -f " + aus) and "--audio=senke.monitor" in z and "-g 10,20 300x200" in z for z in l), l)
        self.assertTrue(any("leiste:" in z for z in l))
        # Zweiter Aufruf beendet (Tastenkürzel zum Umschalten)
        code, aus2, _ = self.ruf("video", "bereich")
        self.assertEqual(code, 0)
        self.assertEqual(aus2, aus)
        with open(aus) as f:
            self.assertEqual(f.read(), "video")
        self.assertTrue(any("nachher:" + aus + " bild=" in z and ".jpg dauer=" in z for z in self.logzeilen()), self.logzeilen())  # mit Vorschaubild des Videos
        self.assertFalse(json.loads(self.ruf("status")[1])["laeuft"])
        code, aus3, _ = self.ruf("stopp")
        self.assertEqual((code, aus3), (0, "Keine Aufnahme läuft."))

    def test_toter_rekorder_zaehlt_nicht(self):
        with open(os.path.join(self.lauf, "orchard-aufnahme.json"), "w") as f:
            json.dump({"laeuft": True, "pid": 999999, "datei": "/x.mp4"}, f)
        self.assertFalse(json.loads(self.ruf("status")[1])["laeuft"])

    def test_rekorder_unterwegs_tot(self):
        # Leiste läuft noch, der Rekorder ist weg (z. B. Mikrofon fehlte): Stopp schließt die Leiste und räumt den Rest weg.
        leiste = subprocess.Popen(["sleep", "30"])
        kaputt = os.path.join(self.tmp.name, "kaputt.mp4")
        with open(kaputt, "w") as f:
            f.write("x" * 48)
        with open(os.path.join(self.lauf, "orchard-aufnahme.json"), "w") as f:
            json.dump({"laeuft": True, "pid": 999999, "datei": kaputt, "leiste": leiste.pid}, f)
        try:
            code, _, fehler = self.ruf("stopp")
            self.assertEqual(code, 1)
            self.assertIn("unterwegs abgebrochen", fehler)
            self.assertFalse(os.path.exists(kaputt))
            with open(os.path.join(self.lauf, "orchard-aufnahme.json")) as f:
                self.assertEqual(json.load(f), {"laeuft": False})
        finally:
            leiste.kill()
            leiste.wait()

    def test_verlauf_und_kuerzen(self):
        fotos = os.path.join(self.heim, "Bilder", "Screenshots")
        videos = os.path.join(self.heim, "Videos", "Bildschirmaufnahmen")
        os.makedirs(fotos)
        os.makedirs(videos)
        for i, p in enumerate([os.path.join(fotos, "alt.png"), os.path.join(videos, "film.mp4"), os.path.join(fotos, "neu.png"), os.path.join(fotos, ".teil-x.png"), os.path.join(fotos, "text.txt")]):
            with open(p, "w") as f:
                f.write("x")
            os.utime(p, (1000 + i, 1000 + i))
        code, aus, _ = self.ruf("verlauf")
        self.assertEqual(code, 0)
        z = [json.loads(x) for x in aus.splitlines()]
        l = [e for o in z if "teil" in o for e in o["teil"]]
        self.assertEqual([os.path.basename(e["p"]) for e in l], ["neu.png", "film.mp4", "alt.png"])
        self.assertEqual(l[1]["art"], "video")
        self.assertTrue(os.path.isfile(l[1]["v"]))
        self.assertEqual(l[1]["dauer"], 12.5)
        self.assertEqual((l[1]["b"], l[1]["h"], l[0]["g"]), (1366, 768, 1))
        # Zweiter Verlauf: Videodaten kommen aus dem Zwischenspeicher, ffprobe läuft nicht noch einmal.
        vorher = sum(z.startswith("ffprobe") for z in self.logzeilen())
        self.ruf("verlauf")
        self.assertEqual(sum(z.startswith("ffprobe") for z in self.logzeilen()), vorher)
        self.assertEqual(z[-1], {"fertig": True, "anzahl": 3})
        film = os.path.join(videos, "film.mp4")
        code, aus, _ = self.ruf("kuerzen", "-", eingabe=json.dumps({"pfad": film, "von": 1, "bis": 4.5}))
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(aus)["pfad"], os.path.join(videos, "film (gekürzt).mp4"))
        self.assertTrue(any("-ss 1.000 -to 4.500" in x for x in self.logzeilen()))
        for falsch in ({"pfad": film, "von": 5, "bis": 2}, {"pfad": film, "von": "x", "bis": 2}, {"pfad": "/gibtsnicht.mp4", "von": 0, "bis": 1}):
            code, aus, _ = self.ruf("kuerzen", "-", eingabe=json.dumps(falsch))
            self.assertEqual(code, 1, falsch)
            self.assertIn("fehler", json.loads(aus))

    def test_letzter_bereich(self):
        code, _, _ = self.ruf("foto", "letzter", "--still")  # noch keiner gemerkt: aufziehen
        self.assertEqual(code, 0)
        self.assertEqual(sum(z.startswith("slurp") for z in self.logzeilen()), 1)
        with open(os.path.join(self.heim, ".local", "state", "orchard", "aufnahme-bereich.json")) as f:
            self.assertEqual(json.load(f), {"g": "10,20 300x200"})
        code, _, _ = self.ruf("foto", "letzter", "--still")
        self.assertEqual(code, 0)
        l = self.logzeilen()
        self.assertEqual(sum(z.startswith("slurp") for z in l), 1)  # kein zweites Aufziehen
        self.assertEqual(sum(z.startswith("grim -g 10,20 300x200 ") for z in l), 2)
        # Fenster und Bildschirm verändern den gemerkten Bereich nicht; Unsinn in der Datei zählt nicht.
        with open(os.path.join(self.heim, ".local", "state", "orchard", "aufnahme-bereich.json"), "w") as f:
            json.dump({"g": "; rm -rf /"}, f)
        self.ruf("foto", "letzter", "--still")
        self.assertEqual(sum(z.startswith("slurp") for z in self.logzeilen()), 2)

    def test_countdown_und_abbruch(self):
        beginn = time.time()
        code, aus, _ = self.ruf("foto", "ganz", "--verzoegerung", "1", "--still")
        self.assertEqual(code, 0)
        self.assertGreaterEqual(time.time() - beginn, 0.9)  # die Zeit wird eingehalten, auch wenn die Anzeige früh endet
        self.assertTrue(any("zaehler:1" in z for z in self.logzeilen()))
        code, aus, _ = self.ruf("foto", "ganz", "--verzoegerung", "2", ZAEHLER_ABBRUCH="1")
        self.assertEqual((code, aus), (1, ""))
        self.assertEqual(sum(z.startswith("grim") for z in self.logzeilen()), 1)
        self.assertFalse(os.path.exists(os.path.join(self.lauf, "orchard-aufnahme-abbruch")))
        code, aus, _ = self.ruf("video", "ganz", "--verzoegerung", "2", ZAEHLER_ABBRUCH="1")
        self.assertEqual(code, 1)
        self.assertFalse(any(z.startswith("wf-recorder") for z in self.logzeilen()))

    def test_ziel_und_danach(self):
        self.einstellen(ziel="zwischenablage", nachher="mitteilung")
        code, aus, _ = self.ruf("foto", "bereich")
        self.assertEqual(code, 0)
        self.assertEqual(os.path.dirname(aus), os.path.join(self.lauf, "orchard-aufnahme-ablage"))
        self.assertFalse(os.path.isdir(os.path.join(self.heim, "Bilder", "Screenshots")) and os.listdir(os.path.join(self.heim, "Bilder", "Screenshots")))
        l = self.logzeilen()
        self.assertTrue(any(z.startswith("wl-copy --type image/png") for z in l))
        self.assertTrue(any(z.startswith("notify-send") for z in l))
        self.assertFalse(any("nachher:" in z for z in l))
        # Doch behalten: in den Fotoordner
        code, neu, fehler = self.ruf("behalten", aus)
        self.assertEqual(code, 0, fehler)
        self.assertEqual(os.path.dirname(neu), os.path.join(self.heim, "Bilder", "Screenshots"))
        self.assertFalse(os.path.exists(aus))
        self.assertEqual(self.ruf("behalten", neu)[0], 1)  # nur aus der Zwischenablage-Ablage
        self.assertEqual(self.ruf("behalten", "/etc/passwd")[0], 1)
        # Nur Ordner: keine Zwischenablage; danach gleich bearbeiten
        open(self.log, "w").close()
        self.einstellen(ziel="ordner", nachher="bearbeiten")
        code, aus, _ = self.ruf("foto", "ganz")
        for _ in range(40):  # orchard-app läuft losgelöst
            if "orchard-app aufnahme " + aus in self.logzeilen():
                break
            time.sleep(0.05)
        l = self.logzeilen()
        self.assertFalse(any(z.startswith("wl-copy") for z in l))
        self.assertIn("orchard-app aufnahme " + aus, l)
        # Vorschaubild bekommt die eingestellte Dauer
        open(self.log, "w").close()
        self.einstellen(vorschauDauer=10)
        self.ruf("foto", "ganz")
        self.assertTrue(any("nachher:" in z and z.endswith("dauer=10") for z in self.logzeilen()), self.logzeilen())

    def test_nur_ablage_behaelt_zehn(self):
        o = os.path.join(self.lauf, "orchard-aufnahme-ablage")
        os.makedirs(o)
        for i in range(14):
            p = os.path.join(o, f"alt{i:02d}.png")
            open(p, "w").close()
            os.utime(p, (1000 + i, 1000 + i))
        self.einstellen(ziel="zwischenablage")
        self.ruf("foto", "ganz", "--still")
        namen = sorted(os.listdir(o))
        self.assertEqual(len(namen), 10)
        self.assertNotIn("alt00.png", namen)

    def test_verwerfen_und_mikro(self):
        self.einstellen(mikro="alsa_input.usb-mikro")
        code, aus, _ = self.ruf("video", "ganz", "--ton", "mikro")
        self.assertEqual(code, 0)
        self.assertTrue(any(z.startswith("wf-recorder") and "--audio=alsa_input.usb-mikro" in z for z in self.logzeilen()))
        code, text, _ = self.ruf("verwerfen")
        self.assertEqual((code, text), (0, "Aufnahme verworfen."))
        self.assertFalse(os.path.exists(aus))
        self.assertFalse(json.loads(self.ruf("status")[1])["laeuft"])
        self.assertFalse(any("nachher:" in z for z in self.logzeilen()))
        # Ein Gerätename, der wie eine Option aussieht, wird nicht weitergegeben.
        open(self.log, "w").close()
        self.einstellen(mikro="-o eDP-1")
        self.ruf("video", "ganz", "--ton", "mikro")
        self.ruf("verwerfen")
        self.assertTrue(any(z.startswith("wf-recorder") and z.endswith(" --audio") for z in self.logzeilen()), self.logzeilen())

    def test_geraete(self):
        code, aus, _ = self.ruf("geraete")
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(aus), {"mikros": [{"name": "alsa_input.usb-mikro", "text": "USB-Mikrofon"}], "standard": "alsa_input.usb-mikro"})

    def test_gif(self):
        videos = os.path.join(self.heim, "Videos", "Bildschirmaufnahmen")
        os.makedirs(videos)
        film = os.path.join(videos, "film.mp4")
        open(film, "w").close()
        code, aus, _ = self.ruf("gif", "-", eingabe=json.dumps({"pfad": film, "von": 0.5, "bis": 3}))
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(aus)["pfad"], os.path.join(videos, "film.gif"))
        z = [x for x in self.logzeilen() if x.startswith("ffmpeg")][-1]
        self.assertIn("-ss 0.500 -to 3.000", z)
        self.assertIn("palettegen", z)
        self.assertIn("scale=640:-2", z)
        code, aus, _ = self.ruf("gif", "-", eingabe=json.dumps({"pfad": film, "von": 0, "bis": 3}))
        self.assertEqual(json.loads(aus)["pfad"], os.path.join(videos, "film (2).gif"))
        for falsch in ({"pfad": film, "von": 0, "bis": 90}, {"pfad": film, "von": 3, "bis": 1}, {"pfad": "/gibtsnicht.mp4", "von": 0, "bis": 1}):
            code, aus, _ = self.ruf("gif", "-", eingabe=json.dumps(falsch))
            self.assertEqual(code, 1, falsch)
            self.assertIn("fehler", json.loads(aus))
        self.assertEqual([n for n in os.listdir(videos) if n.startswith(".")], [])

    def test_aufrufe(self):
        self.assertEqual(self.ruf("foto", "quatsch")[0], 64)
        self.assertEqual(self.ruf("video", "ganz", "--ton", "laut")[0], 64)
        self.assertEqual(self.ruf("unbekannt")[0], 64)
        self.assertTrue(self.ruf("--help")[1].startswith("Aufruf:"))
        self.assertTrue(self.ruf("--help", ORCHARD_LANG="en")[1].startswith("Usage:"))

    def test_fehlendes_programm(self):
        os.unlink(os.path.join(self.bin, "grim"))
        env = dict(self.env, PATH=self.bin)
        r = subprocess.run([sys.executable, HELFER, "foto", "ganz"], capture_output=True, text=True, env=env, timeout=30)
        self.assertEqual(r.returncode, 3)
        self.assertIn("grim fehlt", r.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=1)
