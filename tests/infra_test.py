#!/usr/bin/env python3
"""Tests für bin/orchard-infra. Alles läuft in einem eigenen HOME, Programme sind Attrappen, Server nur auf 127.0.0.1."""
import hashlib
import http.server
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import signal
import socket
import ssl
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest

WURZEL = sys.argv.pop(1) if len(sys.argv) > 1 and os.path.isdir(sys.argv[1]) else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROGRAMM = WURZEL + "/bin/orchard-infra"
GEHEIM = "Sehr-Geheim-4711"

ATTRAPPEN = {
    "orchard-geheim": 'd="$HOME/geheim"; mkdir -p "$d"; case $1 in setze) cat >"$d/$2";; lies) cat "$d/$2" 2>/dev/null;; da) [ -f "$d/$2" ];; loesche) rm -f "$d/$2";; esac',
    "notify-send": 'while [ "$1" != -- ]; do shift; done; printf "%s|%s\\n" "$2" "$(printf "%s" "$3" | tr "\\n" ";")" >>"$HOME/mitteilungen"; [ ! -e "$HOME/stumm" ]',
    "ping": 'for h; do :; done; echo "$h" >>"$HOME/pings"; case $h in tot*|*.9) exit 1;; haengt) sleep 60;; esac; echo "64 bytes from $h: icmp_seq=1 ttl=64 time=3.21 ms"',
    "ssh": '''printf "%s\\n" "$*" >>"$HOME/ssh-aufrufe"
for h; do [ "$h" = "sh -s" ] || ziel="$h"; done
case $ziel in
  echt) exec sh -s ;;
  neu) echo "No ED25519 host key is known for neu and you have requested strict checking." >&2; exit 255 ;;
  anders) echo "@ WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED! @" >&2; echo "Host key verification failed." >&2; exit 255 ;;
  zu) echo "nutzer@zu: Permission denied (publickey)." >&2; exit 255 ;;
  haengt) sleep 60 ;;
  halb) cat "$HOME/antwort"; sleep 60 ;;
  flut) yes "dienst=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" ;;
  *) cat >"$HOME/skript"; cat "$HOME/antwort" ;;
esac''',
    "systemctl": 'echo "$*" >>"$HOME/systemctl"; case "$*" in *is-enabled*) grep -qs "enable $3" "$HOME/systemctl" && echo enabled;; *is-active*) [ -e "$HOME/fern-aktiv" ] && echo active;; esac; true',
    "systemd-run": 'printf "%s\\n" "$*" >>"$HOME/systemd-run"; mkdir -p "$XDG_RUNTIME_DIR/orchard-fernzugriff"; echo "{\\"adresse\\":\\"x\\"}" >"$XDG_RUNTIME_DIR/orchard-fernzugriff/stand.json"; touch "$HOME/fern-aktiv"',
    # gio hängt „nfs://host/x" als Verweis auf $HOME/nas/x ein.
    "gio": '''echo "$*" >>"$HOME/gio"
case $1 in
  mount) [ "$2" = -u ] && { rm -f "$XDG_RUNTIME_DIR/gvfs/nfs"; exit 0; }; [ -e "$HOME/gio-verweigert" ] && { echo "mount: permission denied" >&2; exit 2; }
    mkdir -p "$XDG_RUNTIME_DIR/gvfs"; ln -sfn "$HOME/nas/${3##*/}" "$XDG_RUNTIME_DIR/gvfs/nfs" ;;
  info) echo "display name: x"; echo "local path: $XDG_RUNTIME_DIR/gvfs/nfs" ;;
esac''',
    "wayvnc": "exit 0", "fusermount3": "exit 0", "kitty": 'echo "$*" >>"$HOME/kitty"', "xdg-open": 'echo "$*" >>"$HOME/geoeffnet"',
    "ip": '''case "$*" in
  *addr*) cat "$HOME/ip-addr" ;;
  *-6*) echo "[]" ;;
  *route*) cat "$HOME/ip-route" ;;
  *neigh*) cat "$HOME/ip-neigh" ;;
esac''',
    "ss": 'case "$2$3" in *l*) cat "$HOME/ss-ports";; *) cat "$HOME/ss-verbindungen";; esac',
    # rclone über lokale Ordner: „netz:pfad“ liegt unter $HOME/nas. Schreibt Argumente und prüft das Passwort in der Umgebung.
    "rclone": '''echo "$*" >>"$HOME/rclone"
w() { if [ "${RCLONE_CONFIG_NETZ_TYPE:-}" = alias ]; then echo "$1" | sed "s|^netz:|$RCLONE_CONFIG_NETZ_REMOTE/|"; else echo "$1" | sed "s|^netz:|$HOME/nas/|"; fi; }
case $1 in
  obscure) sed "s/^/VERSCHLEIERT-/" | tr a-z n-za-m ;;
  lsf) [ "${RCLONE_CONFIG_NETZ_TYPE:-}" != alias ] && [ -z "${RCLONE_CONFIG_NETZ_PASS:-}" ] && { echo "couldn't connect: logon failure" >&2; exit 1; }
    for x; do :; done; d=$(w "$x"); [ -d "$d" ] || { echo "directory not found" >&2; exit 3; }; ls "$d" ;;
  sync) echo "$*" >>"$HOME/sync"
    q=$(w "$2"); z="$3"; weg=""; max=0; while [ $# -gt 0 ]; do case $1 in --backup-dir) weg="$2";; --max-delete) max=$2;; --dry-run) probe=1;; esac; shift; done
    n=0; for f in "$z"/*; do [ -e "$f" ] && [ ! -e "$q/${f##*/}" ] && n=$((n + 1)) && { [ -n "$probe" ] && echo '{"level":"notice","msg":"x","skipped":"move into backup dir"}' >&2 || { mkdir -p "$weg"; mv "$f" "$weg/"; }; }; done
    [ -n "$probe" ] && exit 0
    cp "$q"/* "$z"/; echo '{"level":"notice","stats":{"bytes":5,"totalBytes":5,"transfers":1}}' >&2 ;;
esac''',
}

ADDR = [{"ifname": "lo", "flags": ["LOOPBACK", "UP"], "addr_info": [{"family": "inet", "local": "127.0.0.1", "prefixlen": 8, "scope": "host"}]},
        {"ifname": "wlan0", "flags": ["UP"], "address": "00:00:5e:00:53:aa", "addr_info": [{"family": "inet", "local": "10.9.8.7", "prefixlen": 16, "broadcast": "10.9.255.255", "scope": "global"}]},
        {"ifname": "docker0", "flags": ["UP"], "addr_info": [{"family": "inet", "local": "172.17.0.1", "prefixlen": 16, "scope": "global"}]},
        {"ifname": "wg0", "flags": ["UP"], "addr_info": [{"family": "inet", "local": "10.99.0.2", "prefixlen": 24, "scope": "global"}]}]
LINUX = """os=Linux 6.12.1
kerne=4
last=2.00 1.00 0.50 1/300 1234
ramgesamt=8000000000
rambenutzt=2000000000
laufzeit=86400
temperatur=55000
platte=1000 {voll} {frei} /
{mehr}diensteda=1
updates=7
container=running web
container=exited alt
fertig=1
"""


class Antworten(http.server.BaseHTTPRequestHandler):
    wege, gesehen = {}, []

    def do_GET(self):
        type(self).gesehen.append((self.path, dict(self.headers)))
        w = self.wege.get(self.path.split("?")[0], (404, b"nein"))
        if w == "haengt":
            self.send_response(200)
            self.end_headers()
            try:
                for _ in range(100):  # tropft, damit ein Zeitlimit je Paket nicht reicht
                    self.wfile.write(b"x")
                    self.wfile.flush()
                    time.sleep(0.2)
            except OSError:
                pass
            return
        koerper = w[1] if isinstance(w[1], bytes) else json.dumps(w[1]).encode()
        self.send_response(w[0])
        if w[0] == 302:
            self.send_header("Location", "/geheim")
        if len(w) > 2:  # wie fast jeder echte Server: mit Länge (dann schließt http.client die Verbindung früher)
            self.send_header("Content-Length", str(len(koerper)))
        self.end_headers()
        self.wfile.write(koerper)

    def log_message(self, *_):
        pass


def server(wege, tls=None):
    h = type("A", (Antworten,), {"wege": wege, "gesehen": []})
    s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), h)
    s.daemon_threads = True
    s.handle_error = lambda *_: None
    if tls:
        k = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        k.load_cert_chain(tls)
        s.socket = k.wrap_socket(s.socket, server_side=True)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s, h, f"{'https' if tls else 'http'}://127.0.0.1:{s.server_address[1]}"


class Fall(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.basis = tempfile.mkdtemp()
        cls.bin = cls.basis + "/bin"
        os.mkdir(cls.bin)
        for n, t in ATTRAPPEN.items():
            with open(f"{cls.bin}/{n}", "w") as f:
                f.write("#!/bin/sh\n" + t + "\n")
            os.chmod(f"{cls.bin}/{n}", 0o755)
        cls.pem = cls.basis + "/tls.pem"
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "5", "-subj", "/CN=example.com", "-keyout", cls.pem, "-out", cls.pem + ".c"], check=True, capture_output=True)
        with open(cls.pem, "a") as f, open(cls.pem + ".c") as c:
            z = c.read()
            f.write(z)
        cls.abdruck = hashlib.sha256(ssl.PEM_cert_to_DER_cert(z)).hexdigest()

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.basis)

    def setUp(self):
        self.heim = tempfile.mkdtemp(dir=self.basis)
        os.mkdir(self.heim + "/lauf")
        os.mkdir(self.heim + "/strom")
        self.umwelt = {"HOME": self.heim, "PATH": f"{self.bin}:/usr/bin:/bin:/usr/sbin:/sbin:{os.path.dirname(sys.executable)}", "XDG_RUNTIME_DIR": self.heim + "/lauf",
                       "ORCHARD_LANG": "de", "ORCHARD_STROM": self.heim + "/strom", "PYTHONDONTWRITEBYTECODE": "1", "WAYLAND_DISPLAY": "wayland-9"}
        self.lege("ip-addr", json.dumps(ADDR))
        self.lege("ip-route", '[{"dst":"default","gateway":"10.9.8.1","dev":"wlan0","metric":600}]')
        self.lege("ip-neigh", "[]")

    def lege(self, name, text):
        os.makedirs(os.path.dirname(f"{self.heim}/{name}"), exist_ok=True)
        with open(f"{self.heim}/{name}", "w") as f:
            f.write(text)

    def lies(self, name):
        try:
            with open(f"{self.heim}/{name}") as f:
                return f.read()
        except FileNotFoundError:
            return ""

    def ruf(self, *arg, ein=None, frist=25):
        p = subprocess.run([sys.executable, PROGRAMM, *arg], input=json.dumps(ein) if ein is not None else "", capture_output=True, text=True, env=self.umwelt, timeout=frist)
        self.assertEqual(p.stderr, "", arg)
        self.assertNotIn(GEHEIM, p.stdout)
        l = [json.loads(z) for z in p.stdout.splitlines()]
        if p.returncode:
            self.assertIn("fehler", l[-1])
            self.assertIn("error", l[-1])
        return p.returncode, l

    def gut(self, *arg, **mehr):
        code, l = self.ruf(*arg, **mehr)
        self.assertEqual(code, 0, l)
        if arg[0] == "pruefe":
            # Verpackt, weil die App eine Zeile mit „fehler" sonst für einen Abbruch des Helfers hält.
            self.assertFalse([z for z in l if "fehler" in z])
            return [z["geraet"] for z in l]
        return l

    def schlecht(self, *arg, **mehr):
        code, l = self.ruf(*arg, **mehr)
        self.assertEqual(code, 1, l)
        return l[-1]["fehler"]

    def einstellungen(self, **w):
        self.lege(".config/orchard/einstellungen.json", json.dumps({"infrastruktur": w}))

    def neu(self, art, name="Gerät", **mehr):
        return self.gut("speichere", ein={"art": art, "name": name, **mehr})[0]["id"]

    def pruefe(self, kennung):
        return self.gut("pruefe", "--nur", kennung)[-1]

    def mitteilungen(self):
        return self.lies("mitteilungen").splitlines()


class Geraete(Fall):
    def test_anlegen_aendern_loeschen(self):
        k = self.neu("proxmox", "Großer Server", url="https://pve.example.com:8006", token="orchard@pve!lesen", geheim=GEHEIM)
        self.assertEqual(k, "grosser-server")
        datei = self.heim + "/.config/orchard/geraete.json"
        self.assertEqual(stat.S_IMODE(os.stat(datei).st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(os.stat(os.path.dirname(datei)).st_mode), 0o700)
        self.assertNotIn(GEHEIM, self.lies(".config/orchard/geraete.json"))
        self.assertEqual(self.lies("geheim/infra-" + k), GEHEIM)
        self.assertTrue(self.gut("liste")[0]["geheim_da"])
        # Ändern ohne neuen Schlüssel behält den alten, gleicher Name bekommt eine neue Kennung.
        self.gut("speichere", ein={"id": k, "art": "proxmox", "name": "Anders", "url": "https://pve.example.com:8006", "token": "a@pve!b"})
        self.assertEqual(self.lies("geheim/infra-" + k), GEHEIM)
        self.assertEqual(self.neu("ping", "Großer Server", host="a.example.com"), "grosser-server-2")
        self.gut("loesche", k)
        self.assertEqual([g["id"] for g in self.gut("liste")], ["grosser-server-2"])
        self.assertEqual(self.lies("geheim/infra-" + k), "")

    def test_ungueltiges(self):
        for o in ({"art": "quatsch", "name": "a"}, {"art": "ping", "name": "", "host": "a"}, {"art": "ping", "name": "a"}, {"art": "ping", "name": "a", "host": "-oProxyCommand=x"},
                  {"art": "ssh", "name": "a", "host": "a b"}, {"art": "ssh", "name": "a", "host": "a;id"}, {"art": "http", "name": "a", "url": "file:///etc/passwd"},
                  {"art": "http", "name": "a", "url": "https://u:p@example.com"}, {"art": "proxmox", "name": "a", "url": "http://pve.example.com", "token": "a@b!c"},
                  {"art": "http", "name": "a", "url": "https://example.com", "fingerabdruck": "abc"}, {"art": "ping", "name": "a", "host": "a", "mac": "00:11"}):
            self.schlecht("speichere", ein=o)
        self.assertFalse(os.path.exists(self.heim + "/.config/orchard/geraete.json"))

    def test_kaputte_datei_bleibt(self):
        self.lege(".config/orchard/geraete.json", "{kaputt")
        self.assertIn("beschädigt", self.schlecht("speichere", ein={"art": "ping", "name": "a", "host": "a"}))
        self.assertEqual(self.lies(".config/orchard/geraete.json"), "{kaputt")

    def test_unbekannte_eintraege_bleiben(self):
        self.lege(".config/orchard/geraete.json", '{"geraete":[{"id":"x","art":"spaeter","name":"X"}]}')
        self.neu("ping", "a", host="a")
        self.assertIn("spaeter", self.lies(".config/orchard/geraete.json"))
        self.assertEqual(len(self.gut("pruefe")), 1)


class Arten(Fall):
    def test_jede_art_ist_vollstaendig(self):
        l = self.gut("arten")
        self.assertEqual([a["id"] for a in l[:-1]], ["ping", "http", "ssh", "proxmox", "strom", "modelle"])
        for a in l[:-1]:
            self.assertIn(a["kurve"], [w[0] for w in l[-1]["werte"]])

    def test_http(self):
        s, h, url = server({"/": (200, b"ok"), "/kaputt": (503, b""), "/um": (302, b""), "/tropf": "haengt", "/laenge": (200, b"ok", "laenge")})
        self.assertEqual(self.pruefe(self.neu("http", "a", url=url))["werte"]["status"], 200)
        self.assertTrue(self.pruefe(self.neu("http", "l", url=url + "/laenge"))["bereit"])
        g = self.pruefe(self.neu("http", "b", url=url + "/kaputt"))
        self.assertEqual((g["bereit"], g["fehler"], g["werte"]["status"]), (False, "Antwortet mit Status 503.", 503))
        self.assertTrue(self.pruefe(self.neu("http", "c", url=url + "/um"))["bereit"])
        self.assertNotIn("/geheim", [p for p, _ in h.gesehen])
        self.assertFalse(self.pruefe(self.neu("http", "d", url=url, erwartet="204"))["bereit"])
        # Ein hängender Server darf die Prüfung nicht aufhalten: Die Frist (10 s) greift. Gemessen wird nur die
        # Prüfung selbst, ohne Anlegen; Spielraum für eine stark belastete Maschine (Programmstart, Planer).
        k = self.neu("http", "e", url=url + "/tropf")
        los = time.monotonic()
        g = self.pruefe(k)
        self.assertFalse(g["bereit"])
        self.assertLess(time.monotonic() - los, 22)
        s.shutdown()

    def test_tls(self):
        s, h, url = server({"/": (200, b"ok")}, self.pem)
        g = self.pruefe(self.neu("http", "a", url=url))
        self.assertIn("nicht vertraut", g["fehler"])
        z = self.gut("zertifikat", ein={"url": url})[0]
        self.assertEqual(z["fingerabdruck"].replace(":", "").lower(), self.abdruck)
        g = self.pruefe(self.neu("http", "b", url=url, fingerabdruck=z["fingerabdruck"]))
        self.assertTrue(g["bereit"])
        self.assertEqual(g["werte"]["tls_tage"], 4)
        self.assertEqual([w["regel"] for w in g["warnungen"]], ["tls"])
        s.shutdown()

    def test_proxmox(self):
        daten = {"data": [{"type": "node", "node": "a", "status": "online", "cpu": 0.5, "maxcpu": 4, "mem": 1, "maxmem": 4}, {"type": "node", "node": "b", "status": "offline"},
                          {"type": "qemu", "vmid": 100, "name": "web", "status": "running"}, {"type": "lxc", "vmid": 101, "name": "dns", "status": "stopped"},
                          {"type": "qemu", "vmid": 900, "template": 1}, {"type": "storage", "node": "a", "storage": "lokal", "disk": 95, "maxdisk": 100}]}
        s, h, url = server({"/api2/json/cluster/resources": (200, daten)}, self.pem)
        k = self.neu("proxmox", "pve", url=url, token="o@pve!l", geheim=GEHEIM, fingerabdruck=self.abdruck)
        g = self.pruefe(k)
        self.assertEqual((g["werte"]["vms"], g["werte"]["vms_an"], g["werte"]["container"], g["werte"]["container_an"], g["werte"]["knoten_an"], g["werte"]["platte"]), (1, 1, 1, 0, 1, 95))
        self.assertEqual(sorted(w["regel"] for w in g["warnungen"]), ["knoten:b", "platte:a/lokal", "tls"])
        self.assertEqual(h.gesehen[-1][1]["Authorization"], "PVEAPIToken=o@pve!l=" + GEHEIM)
        # Anderes Zertifikat: Der Schlüssel darf den Rechner nicht verlassen.
        n = len(h.gesehen)
        g = self.pruefe(self.neu("proxmox", "falsch", url=url, token="o@pve!l", geheim=GEHEIM, fingerabdruck="ab" * 32))
        self.assertIn("anderes", g["fehler"])
        self.assertEqual(len(h.gesehen), n)
        self.assertNotIn(GEHEIM, self.lies(".local/state/orchard/infrastruktur.json"))
        s.shutdown()

    def test_strom(self):
        s, h, url = server({"/shelly": (200, {"type": "SHPLG-S"}), "/status": (200, {"meters": [{"power": 12.34, "total": 600000}], "relays": [{"ison": True}], "temperature": 40}),
                            "/api/states/sensor.haus": (200, {"state": "1.5", "attributes": {"unit_of_measurement": "kW"}}),
                            "/cm": (200, {"StatusSNS": {"ENERGY": {"Power": 7, "Today": 0.12, "Total": 99}}})})
        g = self.pruefe(self.neu("strom", "a", typ="shelly", url=url))["werte"]
        self.assertEqual((g["watt"], g["kwh"], g["schalter"], g["temperatur"]), (12.3, 10, True, 40))
        g = self.pruefe(self.neu("strom", "b", typ="tasmota", url=url))["werte"]
        self.assertEqual((g["watt"], g["kwh_heute"], g["kwh"]), (7, 0.12, 99))
        g = self.pruefe(self.neu("strom", "c", typ="homeassistant", url=url, entitaet="sensor.haus", geheim=GEHEIM))["werte"]
        self.assertEqual(g["watt"], 1500)
        self.assertEqual(h.gesehen[-1][1]["Authorization"], "Bearer " + GEHEIM)
        s.shutdown()
        s, h, url = server({"/shelly": (200, {"gen": 2}), "/rpc/Shelly.GetStatus": (200, {"switch:0": {"apower": 5.5, "output": False, "aenergy": {"total": 2500}, "temperature": {"tC": 99}}, "sys": {}})})
        g = self.pruefe(self.neu("strom", "d", typ="shelly", url=url))
        self.assertEqual((g["werte"]["watt"], g["werte"]["kwh"], g["werte"]["schalter"]), (5.5, 2.5, False))
        self.assertEqual([w["regel"] for w in g["warnungen"]], ["temperatur"])
        s.shutdown()

    def test_modelle(self):
        s, _, url = server({"/api/tags": (200, {"models": [{"name": "klein:1b"}]}), "/api/ps": (200, {"models": []})})
        g = self.pruefe(self.neu("modelle", "a", url=url))["werte"]
        self.assertEqual((g["modelle"], g["geladen"], g["modellnamen"]), (1, 0, ["klein:1b"]))
        s.shutdown()
        s, h, url = server({"/v1/models": (200, {"data": [{"id": "x"}, {"id": "y"}]})})
        self.assertEqual(self.pruefe(self.neu("modelle", "b", url=url + "/v1", geheim=GEHEIM))["werte"]["modelle"], 2)
        self.assertEqual(h.gesehen[-1][1]["Authorization"], "Bearer " + GEHEIM)
        s.shutdown()

    def test_ssh(self):
        self.lege("antwort", LINUX.format(voll=920, frei=80, mehr="dienst=nginx.service\n"))
        k = self.neu("ssh", "srv", host="srv")
        g = self.pruefe(k)
        w = g["werte"]
        self.assertEqual((w["prozessor"], w["ram"], w["platte"], w["temperatur"], w["updates"], w["container"], w["container_an"], w["dienste_fehler"]), (50, 25, 92, 55, 7, 2, 1, 1))
        self.assertEqual(sorted(x["regel"] for x in g["warnungen"]), ["dienst:nginx.service", "platte:/"])
        aufruf = self.lies("ssh-aufrufe")
        for t in ("BatchMode=yes", "ConnectTimeout=5", "StrictHostKeyChecking=yes", "ForwardAgent=no", "-- srv sh -s"):
            self.assertIn(t, aufruf)
        # 89 % ist unter der Schwelle, aber noch im Puffer: keine ständigen Wechsel. Darunter ist sie weg.
        self.lege("antwort", LINUX.format(voll=890, frei=110, mehr=""))
        self.assertEqual([x["regel"] for x in self.pruefe(k)["warnungen"]], ["platte:/"])
        self.lege("antwort", LINUX.format(voll=800, frei=200, mehr=""))
        self.assertEqual(self.pruefe(k)["warnungen"], [])

    def test_ssh_fehler(self):
        for host, text in (("neu", "ssh neu"), ("anders", "Achtung"), ("zu", "ssh-copy-id zu")):
            self.assertIn(text, self.pruefe(self.neu("ssh", host, host=host))["fehler"])

    def test_ssh_flut(self):
        g = self.pruefe(self.neu("ssh", "f", host="flut"))
        self.assertFalse(g["bereit"])
        self.assertLess(len(json.dumps(g)), 5000)

    def test_lesender_block_laeuft_hier_wirklich(self):
        g = self.pruefe(self.neu("ssh", "e", host="echt"))
        self.assertTrue(g["bereit"], g)
        for w in ("prozessor", "ram", "platte", "laufzeit", "system"):
            self.assertIn(w, g["werte"])
        self.assertTrue(0 < g["werte"]["ram"] <= 100 and 0 < g["werte"]["platte"] <= 100, g)


class Waechter(Fall):
    def test_weg_erst_beim_zweiten_mal_und_genau_eine_mitteilung(self):
        k = self.neu("ping", "Heimserver <b>", host="tot.example.com")
        g = self.pruefe(k)
        self.assertEqual((g["bereit"], g["warnungen"], self.mitteilungen()), (False, [], []))
        for _ in range(3):
            g = self.pruefe(k)
        self.assertEqual([w["regel"] for w in g["warnungen"]], ["weg"])
        self.assertEqual(self.mitteilungen(), ["Heimserver <b>|Nicht erreichbar: Keine Antwort auf Ping."])
        self.gut("speichere", ein={"id": k, "art": "ping", "name": "Heimserver", "host": "da.example.com"})
        self.pruefe(k)
        self.pruefe(k)
        self.assertEqual(self.mitteilungen()[1:], ["Wieder in Ordnung|Heimserver"])
        z = json.loads(self.lies(".local/state/orchard/infrastruktur.json"))
        self.assertEqual((z["geraete"][0]["werte"]["antwort"], z["geraete"][0]["warnungen"]), (3.2, []))
        self.assertEqual(stat.S_IMODE(os.stat(self.heim + "/.local/state/orchard/infrastruktur.json").st_mode), 0o600)

    def test_mehrere_auf_einmal_sind_eine_mitteilung(self):
        for i in range(5):
            self.neu("ping", f"G{i}", host=f"tot{i}")
        self.gut("pruefe")
        self.gut("pruefe")
        self.assertEqual(len(self.mitteilungen()), 1)
        self.assertTrue(self.mitteilungen()[0].startswith("5 Geräte|"))

    def test_nicht_angekommen_wird_wiederholt(self):
        k = self.neu("ping", "a", host="tot")
        self.lege("stumm", "")
        self.pruefe(k)
        self.pruefe(k)
        os.unlink(self.heim + "/stumm")
        self.pruefe(k)
        self.pruefe(k)
        self.assertEqual(len(self.mitteilungen()), 2)  # ein vergeblicher Versuch, ein gelungener

    def test_fehlschlag_ist_keine_entwarnung(self):
        self.lege("antwort", LINUX.format(voll=950, frei=50, mehr=""))
        k = self.neu("ssh", "srv", host="srv")
        self.pruefe(k)
        self.gut("speichere", ein={"id": k, "art": "ssh", "name": "srv", "host": "zu"})
        self.pruefe(k)
        self.assertEqual(sorted(w["regel"] for w in self.pruefe(k)["warnungen"]), ["platte:/", "weg"])
        self.assertEqual(len(self.mitteilungen()), 2)

    def test_hartes_limit(self):
        self.lege("antwort", "os=Linux 6\nkerne=2\nlast=1.0 1 1\n")
        for n, h in (("a", "haengt"), ("b", "halb")):
            self.neu("ssh", n, host=h)
        self.neu("ping", "c", host="da")
        los = time.monotonic()
        l = {g["name"]: g for g in self.gut("pruefe")}
        self.assertLess(time.monotonic() - los, 20)
        self.assertEqual([l[n]["bereit"] for n in "abc"], [False, True, True])
        self.assertEqual(l["b"]["werte"]["prozessor"], 50)
        self.assertEqual(subprocess.run(["pgrep", "-f", self.basis + "/bin/ssh"], capture_output=True).stdout, b"")

    def test_verlauf_gedeckelt(self):
        k = self.neu("ping", "a", host="da")
        jetzt = int(time.time())
        self.lege(".local/state/orchard/infrastruktur-verlauf.json", json.dumps({k: [[jetzt - 90000 + i * 100, 1] for i in range(890)], "weg": [[jetzt, 1]]}))
        self.pruefe(k)
        v = json.loads(self.lies(".local/state/orchard/infrastruktur-verlauf.json"))
        self.assertEqual(list(v), [k])
        self.assertLessEqual(len(v[k]), 360)
        self.assertGreater(v[k][0][0], jetzt - 86400)
        self.assertEqual(v[k][-1][1:], [3.2, 1])

    def test_laeuft_nur_wenn_erlaubt(self):
        self.neu("ping", "a", host="da")
        self.assertEqual(self.gut("waechter"), [{"uebersprungen": "aus"}])
        self.assertIn("disable --now orchard-waechter.timer", self.lies("systemctl"))
        self.einstellungen(an=True)
        self.lege("strom/AC/type", "Mains")
        self.lege("strom/AC/online", "0")
        self.lege("strom/BAT0/type", "Battery")
        self.assertEqual(self.gut("waechter"), [{"uebersprungen": "akku"}])
        self.lege("strom/AC/online", "1")
        self.assertEqual(self.gut("waechter")[0]["geprueft"], 1)
        self.lege("ip-route", "[]")
        self.assertEqual(self.gut("waechter"), [{"uebersprungen": "kein netz"}])

    def test_abgleich(self):
        self.gut("abgleich", "1", "1", "15")
        self.assertIn("OnCalendar=*:0/15", self.lies(".config/systemd/user/orchard-waechter.timer.d/abstand.conf"))
        self.assertIn("enable orchard-waechter.timer", self.lies("systemctl"))
        self.gut("abgleich", "1", "1", "1440")
        self.assertIn("OnCalendar=0/12:00", self.lies(".config/systemd/user/orchard-waechter.timer.d/abstand.conf"))
        self.gut("abgleich", "0")
        self.assertIn("disable --now orchard-waechter.timer", self.lies("systemctl"))
        self.assertIn("stop orchard-fernzugriff.service", self.lies("systemctl"))

    def test_aktionen(self):
        k = self.neu("ssh", "a", host="srv", mac="00:00:5e:00:53:01", oberflaeche="https://a.example.com")
        for was in ("neustart", "wecken"):
            self.assertIn("Bestätigung", self.schlecht("aktion", k, was))
        self.assertEqual(self.lies("ssh-aufrufe"), "")
        self.lege("antwort", "los\n")
        self.gut("aktion", k, "neustart", "--ja")
        self.assertIn("shutdown -r now", self.lies("skript"))
        self.lege("antwort", "rechte\n")
        self.assertIn("sudo", self.schlecht("aktion", k, "neustart", "--ja"))
        self.gut("aktion", k, "terminal")
        self.gut("aktion", k, "oberflaeche")
        for _ in range(50):
            if self.lies("kitty") and self.lies("geoeffnet"):
                break
            time.sleep(0.1)
        self.assertEqual((self.lies("kitty"), self.lies("geoeffnet")), ("--title a ssh -- srv\n", "https://a.example.com\n"))
        self.schlecht("aktion", self.neu("ping", "b", host="b"), "neustart", "--ja")

    def test_weckpaket(self):
        l = importlib.machinery.SourceFileLoader("infra", PROGRAMM)
        m = importlib.util.module_from_spec(importlib.util.spec_from_loader("infra", l))
        l.exec_module(m)
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.bind(("127.0.0.1", 0))
            s.settimeout(3)
            m.wecke("00:00:5e:00:53:01", [s.getsockname()])
            self.assertEqual(s.recv(200), b"\xff" * 6 + bytes.fromhex("00005e005301") * 16)


class Netz(Fall):
    def test_netz(self):
        o = self.gut("netz")[0]
        self.assertEqual([(s["name"], s["art"], s["ipv4"]) for s in o["schnittstellen"]], [("wlan0", "wlan", "10.9.8.7"), ("wg0", "vpn", "10.99.0.2")])
        self.assertEqual(o["router"], "10.9.8.1")

    def test_ports_und_verbindungen(self):
        self.lege("ss-ports", 'tcp LISTEN 0 128 0.0.0.0:22 0.0.0.0:*\ntcp LISTEN 0 128 [::]:22 [::]:*\nudp UNCONN 0 0 127.0.0.53%lo:53 0.0.0.0:*\ntcp LISTEN 0 5 *:8080 *:* users:(("python3",pid=1,fd=3))\n')
        self.assertEqual([(p["port"], p["offen"], p["programm"]) for p in self.gut("ports")], [(22, True, ""), (8080, True, "python3"), (53, False, "")])
        self.lege("ss-verbindungen", 'tcp ESTAB 0 0 10.9.8.7:5000 192.0.2.1:443 users:(("firefox",pid=9,fd=1),("firefox",pid=9,fd=2))\ntcp ESTAB 0 0 [2001:db8::2]:50 [2001:db8::1]:443 users:(("firefox",pid=9,fd=4))\ntcp ESTAB 0 0 10.9.8.7:22 192.0.2.7:999\n')
        l = self.gut("verbindungen")
        self.assertEqual((l[0]["programm"], l[0]["anzahl"], l[0]["ziele"]), ("firefox", 2, ["192.0.2.1:443", "[2001:db8::1]:443"]))
        self.assertEqual(l[1]["programm"], "")

    def test_nachbarn(self):
        self.lege("ip-neigh", json.dumps([{"dst": "10.9.8.1", "dev": "wlan0", "lladdr": "00:00:5E:00:53:01", "state": ["REACHABLE"]}, {"dst": "10.9.8.50", "dev": "wlan0", "lladdr": "02:00:5e:00:53:02", "state": ["STALE"]},
                                          {"dst": "10.9.8.51", "dev": "wlan0", "state": ["FAILED"]}, {"dst": "172.17.0.2", "dev": "docker0", "lladdr": "02:00:5e:00:53:03", "state": ["STALE"]}]))
        l = self.gut("nachbarn")
        self.assertEqual([(n["ip"], n["router"], n["bekannt"], n["wechselnd"]) for n in l], [("10.9.8.1", True, False, False), ("10.9.8.50", False, False, True)])
        self.gut("nachbar", ein={"macs": ["00:00:5e:00:53:01"], "name": "Router"})
        self.assertEqual([(n["name"], n["bekannt"]) for n in self.gut("nachbarn")], [("Router", True), ("", False)])
        self.lege("ip-neigh", "[]")
        self.assertEqual([(n["name"], n["da"]) for n in self.gut("nachbarn")], [("Router", False)])

    def test_suche_bleibt_im_eigenen_netz(self):
        self.gut("scan")
        ziele = self.lies("pings").split()
        self.assertEqual(len(ziele), 253)  # /16 wird auf das eigene /24 begrenzt, ohne die eigene Adresse
        self.assertTrue(all(re.fullmatch(r"10\.9\.8\.\d+", z) for z in ziele))
        for text in (json.dumps(ADDR).replace("10.9.8.7", "203.0.113.5"), json.dumps(ADDR).replace("wlan0", "wg1")):
            self.lege("ip-addr", text)
            self.lege("ip-route", '[{"dst":"default","dev":"%s"}]' % ("wg1" if "wg1" in text else "wlan0"))
            self.schlecht("scan")
        self.assertEqual(len(self.lies("pings").split()), 253)

    def test_latenz(self):
        self.einstellungen(internetZiel="tot.example.com")
        l = self.gut("latenz")
        self.assertEqual((l[0]["ms"], l[1]["ms"]), (3.2, None))


class Ordner(Fall):
    def setUp(self):
        super().setUp()
        self.s = socket.create_server(("127.0.0.1", 0))
        self.port = self.s.getsockname()[1]
        os.makedirs(self.heim + "/nas/daten/Bilder")

    def tearDown(self):
        self.s.close()

    def ordner(self, **mehr):
        return self.gut("ordner-speichere", ein={"art": "smb", "name": "Heim Speicher", "host": "127.0.0.1", "port": str(self.port), "benutzer": "ich", "pfad": "daten", "geheim": GEHEIM, "offline": ["Bilder"], **mehr})[0]["id"]

    def test_einrichten(self):
        k = self.ordner()
        self.assertEqual(k, "heim-speicher")
        self.assertNotIn(GEHEIM, self.lies(".config/orchard/netzordner.json"))
        self.assertEqual(json.loads(self.lies(".config/orchard/netzorte.json")), [])
        self.gut("ordner-schalte", k, "1")
        self.assertEqual(json.loads(self.lies(".config/orchard/netzorte.json")), [{"name": "Heim Speicher", "pfad": self.heim + "/Netz/Heim Speicher"}])
        self.assertIn("enable orchard-netzordner@heim-speicher.service", self.lies("systemctl"))
        self.gut("ordner-pruefe", k)
        self.assertEqual(self.gut("ordner-inhalt", k), [{"name": "Bilder", "pfad": "Bilder"}])
        self.assertNotIn(GEHEIM, self.lies("rclone"))
        self.schlecht("ordner-inhalt", k, "../..")
        self.assertEqual(self.gut("ordner")[0]["an"], True)

    def test_ungueltiges(self):
        for m in ({"name": "../x"}, {"name": ".versteckt"}, {"name": ""}, {"pfad": "a/../../b"}, {"pfad": ""}, {"host": "-x"}, {"port": "99999"}, {"offline": ["../.."]},
                  {"art": "webdav", "url": "http://nas.example.com/dav"}, {"art": "ftp"}, {"geheim": "a\nb"}):
            self.schlecht("ordner-speichere", ein={"art": "smb", "name": "a", "host": "127.0.0.1", "pfad": "daten", **m})
        self.assertFalse(os.path.exists(self.heim + "/.config/orchard/netzordner.json"))

    def test_offline_kopie_loescht_nie(self):
        k = self.ordner()
        ziel = self.heim + "/Netz-Offline/Heim Speicher/Bilder"
        for i in range(30):
            self.lege(f"nas/daten/Bilder/{i}.jpg", "x")
        self.gut("offline", k)
        self.assertEqual(len(os.listdir(ziel)), 30)
        # Ein paar fehlen: Sie wandern in die Ablage.
        for i in range(3):
            os.unlink(f"{self.heim}/nas/daten/Bilder/{i}.jpg")
        self.gut("offline", k)
        alle = lambda: sum(len(d) for _, _, d in os.walk(self.heim + "/Netz-Offline"))
        self.assertEqual((len(os.listdir(ziel)), alle()), (27, 30))
        # Viele fehlen: Nichts passiert ohne ausdrückliches Ja.
        for i in range(3, 25):
            os.unlink(f"{self.heim}/nas/daten/Bilder/{i}.jpg")
        n = self.lies("sync").count("--delete-after")
        self.assertIn("nichts verändert", self.schlecht("offline", k))
        self.assertEqual((self.lies("sync").count("--delete-after"), len(os.listdir(ziel))), (n, 27))
        self.assertTrue(self.gut("ordner")[0]["kopie"]["viele"])
        # Leer, fehlend, nicht da: Es wird gar nicht erst abgeglichen, auch nicht mit Ja.
        n = self.lies("sync").count("\n")
        for i in range(25, 30):
            os.unlink(f"{self.heim}/nas/daten/Bilder/{i}.jpg")
        self.assertIn("leer", self.schlecht("offline", k, "--ja"))
        os.rename(self.heim + "/nas/daten/Bilder", self.heim + "/nas/daten/B")
        self.assertIn("gibt es", self.schlecht("offline", k, "--ja"))
        self.s.close()
        self.assertIn("nicht da", self.schlecht("offline", k, "--ja"))
        self.assertEqual((self.lies("sync").count("\n"), len(os.listdir(ziel)), alle()), (n, 27, 30))

    def test_loeschen_der_einrichtung_laesst_kopie_liegen(self):
        k = self.ordner()
        self.lege("nas/daten/Bilder/a.jpg", "x")
        self.gut("offline", k)
        self.gut("ordner-loesche", k)
        self.assertEqual(self.lies("Netz-Offline/Heim Speicher/Bilder/a.jpg"), "x")
        self.assertEqual(self.lies("geheim/netz-" + k), "")
        self.assertEqual(self.gut("ordner"), [])

    def test_umbenennen_nimmt_kopie_mit(self):
        k = self.ordner()
        self.lege("nas/daten/Bilder/a.jpg", "x")
        self.gut("offline", k)
        self.ordner(id=k, name="Neu", geheim="")
        self.assertEqual(self.lies("Netz-Offline/Neu/Bilder/a.jpg"), "x")

    def test_dienst_wartet_ohne_speicher_und_endet_sofort(self):
        k = self.ordner()
        self.s.close()
        p = subprocess.Popen([sys.executable, PROGRAMM, "ordner-laufen", k], env=self.umwelt, stdout=subprocess.DEVNULL)
        for _ in range(50):
            if "wartet" in self.lies(f".local/state/orchard/netzordner/{k}.json"):
                break
            time.sleep(0.1)
        self.assertFalse(os.path.exists(self.heim + "/Netz/Heim Speicher"))
        los = time.monotonic()
        p.send_signal(signal.SIGTERM)
        self.assertEqual(p.wait(5), 0)
        self.assertLess(time.monotonic() - los, 2)

    def test_falsches_passwort_wird_nicht_wiederholt(self):
        k = self.ordner(geheim="")
        p = subprocess.run([sys.executable, PROGRAMM, "ordner-laufen", k], env=self.umwelt, capture_output=True, timeout=15)
        self.assertEqual(p.returncode, 78)
        self.assertIn("Anmeldung", self.lies(f".local/state/orchard/netzordner/{k}.json"))

    def test_nfs_ueber_gio(self):
        k = self.ordner(art="nfs", name="Archiv", benutzer="", geheim="")
        self.assertEqual(self.gut("ordner-inhalt", k), [{"name": "Bilder", "pfad": "Bilder"}])
        self.assertIn("mount -- nfs://127.0.0.1/daten", self.lies("gio"))
        self.lege("nas/daten/Bilder/a.jpg", "x")
        self.gut("offline", k)
        self.assertEqual(self.lies("Netz-Offline/Archiv/Bilder/a.jpg"), "x")
        self.gut("ordner-schalte", k, "1")
        pfad = self.heim + "/Netz/Archiv"
        p = subprocess.Popen([sys.executable, PROGRAMM, "ordner-laufen", k], env=self.umwelt, stdout=subprocess.DEVNULL)
        for _ in range(50):
            if os.path.islink(pfad):
                break
            time.sleep(0.1)
        self.assertEqual(os.readlink(pfad), self.heim + "/lauf/gvfs/nfs")
        self.assertEqual(self.lies("Netz/Archiv/Bilder/a.jpg"), "x")
        self.assertTrue(self.gut("ordner")[0]["eingehaengt"])
        p.send_signal(signal.SIGTERM)
        self.assertEqual(p.wait(5), 0)
        self.assertFalse(os.path.lexists(pfad))
        self.assertIn("mount -u -- nfs://127.0.0.1/daten", self.lies("gio"))
        self.schlecht("ordner-speichere", ein={"art": "nfs", "name": "x", "host": "127.0.0.1", "pfad": ""})

    def test_nfs_verweigert_wird_nicht_wiederholt(self):
        k = self.ordner(art="nfs", name="Archiv", benutzer="", geheim="")
        self.lege("gio-verweigert", "")
        p = subprocess.run([sys.executable, PROGRAMM, "ordner-laufen", k], env=self.umwelt, capture_output=True, timeout=15)
        self.assertEqual(p.returncode, 78)
        self.assertIn("exports", self.lies(f".local/state/orchard/netzordner/{k}.json"))


class Fern(Fall):
    def test_adressen_und_rueckfrage(self):
        o = self.gut("fern")[0]
        self.assertFalse(o["an"])
        self.assertEqual([(a["adresse"], a["art"]) for a in o["adressen"]], [("10.99.0.2", "vpn"), ("127.0.0.1", "lokal"), ("10.9.8.7", "netz")])
        for a in ("0.0.0.0", "192.0.2.1", "::"):
            self.assertIn("gehört", self.schlecht("fern-an", a, "30", "1", "--ja"))
        self.assertIn("Bestätigung", self.schlecht("fern-an", "10.9.8.7", "30", "1"))
        self.assertEqual(self.lies("systemd-run"), "")

    def test_an(self):
        self.gut("fern-an", "10.99.0.2", "45", "0")
        a = self.lies("systemd-run")
        self.assertIn("RuntimeMaxSec=2700", a)
        self.assertTrue(a.strip().endswith("fern-laufen 10.99.0.2 45 0"), a)
        passwort = self.gut("fern-passwort")[0]["passwort"]
        self.assertRegex(passwort, r"^([a-z2-9]{4}-){3}[a-z2-9]{4}$")
        self.assertNotIn(passwort, a)
        self.assertIn("ausschalten", self.schlecht("fern-passwort", "--neu"))
        os.unlink(self.heim + "/fern-aktiv")
        self.assertNotEqual(self.gut("fern-passwort", "--neu")[0]["passwort"], passwort)

    def test_ssh_ziele_aus_der_konfiguration(self):
        offen = socket.create_server(("127.0.0.1", 0))
        port = offen.getsockname()[1]
        zu = socket.create_server(("127.0.0.1", 0))
        tot = zu.getsockname()[1]
        zu.close()
        self.lege(".ssh/config", f"""# Kommentar
Host *
  User alle
Host server nas-? !boese
  HostName 127.0.0.1
  Port {port}
  User ich
Host weg
  HostName 127.0.0.1
  Port={tot}
Match host irgendwas
  User nein
Include conf.d/*
Host server
  User zweiter
""")
        self.lege(".ssh/conf.d/sprung", "Host hinten\n  ProxyJump server\nHost -boese\n")
        self.neu("ssh", "Server", host="server")
        l = {x["name"]: x for x in self.gut("ssh-ziele", "--pruefe")}
        offen.close()
        self.assertEqual(sorted(l), ["hinten", "server", "weg"])
        self.assertEqual((l["server"]["benutzer"], l["server"]["port"], l["server"]["da"], l["server"]["geraet"]), ("ich", port, True, "server"))
        self.assertEqual((l["weg"]["da"], l["weg"]["benutzer"]), (False, ""))
        self.assertEqual((l["hinten"]["sprung"], l["hinten"]["da"]), (True, None))
        self.assertEqual([x["da"] for x in self.gut("ssh-ziele")], [None, None, None])
        self.gut("ssh-verbinde", "weg")
        for _ in range(50):
            if self.lies("kitty"):
                break
            time.sleep(0.1)
        self.assertEqual(self.lies("kitty"), "--title weg ssh -- weg\n")
        for n in ("fremd", "-oProxyCommand=x", "nas-?"):
            self.assertIn("Konfiguration", self.schlecht("ssh-verbinde", n))

    def test_ssh_ohne_konfiguration(self):
        self.assertEqual(self.gut("ssh-ziele"), [])


class Ueberblick(Fall):
    """Welle 10: Gruppen, ssh-Schnellzugriff, Pause (Wartung), Ereignisse und einstellbare Mitteilungen."""

    def ereignisse(self, k):
        return [e[1] for e in json.loads(self.lies(".local/state/orchard/infrastruktur-ereignisse.json") or "{}").get(k, [])]

    def test_gruppe_und_ssh_schnellzugriff(self):
        felder = {a["id"]: [f["id"] for f in a["felder"]] for a in self.gut("arten")[:-1]}
        self.assertIn("gruppe", felder["ping"])
        self.assertIn("sshname", felder["ping"])
        self.assertNotIn("sshname", felder["ssh"])
        self.schlecht("speichere", ein={"art": "ping", "name": "a", "host": "a", "sshname": "a;id"})
        k = self.neu("ping", "NAS", host="192.0.2.20", gruppe="Keller", sshname="nas")
        g = self.gut("liste")[0]
        self.assertEqual((g["gruppe"], g["aktionen"]), ("Keller", ["terminal"]))
        self.gut("aktion", k, "terminal")
        for _ in range(50):
            if self.lies("kitty"):
                break
            time.sleep(0.1)
        self.assertEqual(self.lies("kitty"), "--title NAS ssh -- nas\n")
        self.schlecht("aktion", k, "neustart", "--ja")  # Neustart nur bei Rechnern über ssh

    def test_pause(self):
        k = self.neu("ping", "Drucker", host="tot.example.com")
        self.gut("pause", k, "1")
        self.assertEqual(self.gut("pruefe"), [])
        self.assertEqual(self.lies("pings"), "")
        self.assertTrue(self.gut("liste")[0]["pause"])
        # Bearbeiten hebt die Pause nicht auf; ausdrücklich prüfen geht, gemeldet wird nichts.
        self.gut("speichere", ein={"id": k, "art": "ping", "name": "Drucker", "host": "tot.example.com"})
        self.assertTrue(self.gut("liste")[0]["pause"])
        for _ in range(3):
            self.pruefe(k)
        self.assertEqual(self.mitteilungen(), [])
        self.gut("pause", k, "0")
        self.assertNotIn("pause", self.gut("liste")[0])
        self.gut("pruefe")
        self.assertEqual(len(self.mitteilungen()), 1)
        self.assertEqual(self.ereignisse(k), ["pause", "weg", "weiter"])
        self.schlecht("pause", k, "ja")
        self.schlecht("pause", "gibts-nicht", "1")

    def test_ereignisse(self):
        k = self.neu("ping", "Server", host="tot.example.com")
        self.pruefe(k)
        self.assertEqual(self.ereignisse(k), [])  # ein verlorenes Paket ist noch kein Ausfall
        self.pruefe(k)
        self.gut("speichere", ein={"id": k, "art": "ping", "name": "Server", "host": "da.example.com"})
        self.pruefe(k)
        self.assertEqual(self.ereignisse(k), ["weg", "zurueck"])
        e = json.loads(self.lies(".local/state/orchard/infrastruktur-ereignisse.json"))[k]
        self.assertTrue(e[0][2].startswith("Nicht erreichbar") and abs(e[0][0] - time.time()) < 60, e)
        # Gedeckelt, und mit dem Gerät verschwinden auch seine Ereignisse.
        self.lege(".local/state/orchard/infrastruktur-ereignisse.json", json.dumps({k: [[1, "weg", "a", "a"]] * 80, "alt": [[1, "weg", "a", "a"]]}))
        self.gut("pause", k, "1")
        v = json.loads(self.lies(".local/state/orchard/infrastruktur-ereignisse.json"))
        self.assertEqual((list(v), len(v[k]), v[k][-1][1]), ([k], 50, "pause"))
        self.gut("loesche", k)
        self.assertEqual(json.loads(self.lies(".local/state/orchard/infrastruktur-ereignisse.json")), {})

    def test_mitteilungen_einstellbar(self):
        self.einstellungen(fehlschlaege=1, entwarnung=False)
        k = self.neu("ping", "Router", host="tot.example.com")
        self.assertEqual([w["regel"] for w in self.pruefe(k)["warnungen"]], ["weg"])
        self.assertEqual(len(self.mitteilungen()), 1)
        self.gut("speichere", ein={"id": k, "art": "ping", "name": "Router", "host": "da.example.com"})
        self.assertTrue(self.pruefe(k)["bereit"])
        self.assertEqual(len(self.mitteilungen()), 1)  # keine Entwarnung
        self.einstellungen(fehlschlaege="quatsch")
        self.gut("speichere", ein={"id": k, "art": "ping", "name": "Router", "host": "tot.example.com"})
        self.assertEqual(self.pruefe(k)["warnungen"], [])  # ungültig: wie vorgegeben erst beim zweiten Mal


if __name__ == "__main__":
    # Die Tests warten oft nur auf Zeitlimits, darum laufen die Gruppen nebeneinander.
    gruppen = (Geraete, Arten, Waechter, Netz, Ordner, Fern, Ueberblick)
    if len(sys.argv) > 1:
        unittest.main()
    ergebnisse = []

    def arbeite(g):
        ergebnisse.append(unittest.TextTestRunner(stream=open(os.devnull, "w")).run(unittest.defaultTestLoader.loadTestsFromTestCase(g)))

    faeden = [threading.Thread(target=arbeite, args=(g,)) for g in gruppen]
    for f in faeden:
        f.start()
    for f in faeden:
        f.join()
    schlecht = [(t, x) for e in ergebnisse for t, x in e.errors + e.failures]
    for t, x in schlecht:
        print(f"FEHLER: {t}\n{x}")
    print(f"infra_test.py: {sum(e.testsRun for e in ergebnisse)} Tests, {len(schlecht)} fehlgeschlagen")
    sys.exit(1 if schlecht or len(ergebnisse) != len(gruppen) else 0)
