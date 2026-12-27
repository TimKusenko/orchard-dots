"""Prüft bin/orchard-vpn mit einer nmcli-Attrappe (kein Netz, keine echte Verbindung)."""
import json
import os
import stat
import subprocess
import sys
import tempfile
import unittest

HIER = os.path.dirname(os.path.abspath(__file__))
HELFER = os.path.join(HIER, "..", "bin", "orchard-vpn")
U1 = "11111111-2222-3333-4444-555555555555"
U2 = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
NEU = "99999999-8888-7777-6666-555555555555"
PRIV = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
PEER = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="

NMCLI = r'''#!/bin/sh
echo "nmcli $*" >> "$PROTOKOLL"
case "$*" in
  "-t -f NAME,UUID,TYPE,ACTIVE,DEVICE,STATE connection show")
    printf 'Heim\\:WLAN:00000000-0000-0000-0000-000000000000:802-11-wireless:yes:wlan0:activated\n'
    printf 'Büro VPN:%s:vpn:no::\n' "$U1"
    printf 'wg-urlaub:%s:wireguard:yes:wg-urlaub:activated\n' "$U2" ;;
  "-g vpn.service-type connection show uuid $U1") echo "org.freedesktop.NetworkManager.openvpn" ;;
  "connection up uuid $U1") echo "Error: Connection activation failed: Secrets were required, but not provided." >&2; exit 4 ;;
  "connection up uuid $U1 passwd-file "*) cp "$6" "$PROTOKOLL.geheim"; echo "Connection successfully activated" ;;
  "connection import type wireguard file "*) cp "$6" "$PROTOKOLL.conf"; basename "$6" >> "$PROTOKOLL.namen"; echo "Connection 'x' ($NEU) successfully added." ;;
  "connection import type openvpn file "*) echo "Connection 'x' ($NEU) successfully added." ;;
  *) exit 0 ;;
esac
'''


class Vpn(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        t = self.tmp.name
        self.bin = os.path.join(t, "bin")
        os.makedirs(self.bin)
        self.prot = os.path.join(t, "protokoll")
        self.zusaetze = os.path.join(t, "vpn-zusaetze")
        os.makedirs(self.zusaetze)
        p = os.path.join(self.bin, "nmcli")
        with open(p, "w") as f:
            f.write(NMCLI)
        os.chmod(p, os.stat(p).st_mode | stat.S_IEXEC)
        self.env = dict(os.environ, PATH=self.bin + os.pathsep + os.environ.get("PATH", ""), PROTOKOLL=self.prot,
                        ORCHARD_NM_VPN=self.zusaetze, U1=U1, U2=U2, NEU=NEU, TMPDIR=t)

    def tearDown(self):
        self.tmp.cleanup()

    def rufe(self, befehl, auftrag):
        r = subprocess.run([sys.executable, HELFER, befehl, "-"], input=json.dumps(auftrag), capture_output=True, text=True, env=self.env)
        return r.returncode, [json.loads(z) for z in r.stdout.splitlines() if z.strip()]

    def befehle(self):
        try:
            with open(self.prot) as f:
                return f.read()
        except OSError:
            return ""

    def test_liste_nur_vpn_mit_art(self):
        code, z = self.rufe("liste", {})
        self.assertEqual(code, 0)
        v = z[-1]["verbindungen"]
        self.assertEqual([x["name"] for x in v], ["wg-urlaub", "Büro VPN"])
        self.assertEqual(v[0]["art"], "wireguard")
        self.assertTrue(v[0]["aktiv"])
        self.assertEqual(v[1]["art"], "openvpn")
        self.assertFalse(z[-1]["zusaetze"]["openvpn"])

    def test_passwort_nur_ueber_datei(self):
        code, z = self.rufe("an", {"uuid": U1})
        self.assertEqual(code, 1)
        self.assertTrue(z[0]["passwort"])
        self.assertIn("Passwort", z[-1]["fehler"])
        code, z = self.rufe("an", {"uuid": U1, "passwort": "geheim123"})
        self.assertEqual(code, 0)
        self.assertNotIn("geheim123", self.befehle())  # nie als Argument
        with open(self.prot + ".geheim") as f:
            self.assertEqual(f.read(), "vpn.secrets.password:geheim123\n")
        # Temp-Ordner ist wieder weg
        self.assertEqual([n for n in os.listdir(self.tmp.name) if n.startswith("orchard-vpn-")], [])

    def test_ungueltige_kennung(self):
        code, z = self.rufe("aus", {"uuid": "$(rm -rf ~)"})
        self.assertEqual(code, 1)
        self.assertEqual(self.befehle(), "")

    def test_neu_wireguard_baut_datei_ohne_schluessel_im_protokoll(self):
        code, z = self.rufe("neu", {"name": "Mein VPN (Urlaub)", "privat": PRIV, "peer": PEER, "adresse": "192.0.2.2/32", "dns": "1.1.1.1", "endpunkt": "vpn.example.org:51820", "wach": 25})
        self.assertEqual(code, 0, z)
        with open(self.prot + ".conf") as f:
            conf = f.read()
        self.assertIn("PrivateKey = " + PRIV, conf)
        self.assertIn("Endpoint = vpn.example.org:51820", conf)
        self.assertIn("AllowedIPs = 0.0.0.0/0, ::/0", conf)
        self.assertIn("PersistentKeepalive = 25", conf)
        self.assertNotIn(PRIV, self.befehle())
        with open(self.prot + ".namen") as f:
            self.assertEqual(f.read().strip(), "MeinVPNUrlaub.conf")  # gültiger Schnittstellenname, höchstens 15 Zeichen
        self.assertIn("connection.autoconnect no", self.befehle())
        self.assertIn("connection.id Mein VPN (Urlaub)", self.befehle())
        self.assertEqual(z[-1]["uuid"], NEU)

    def test_neu_prueft_felder(self):
        code, z = self.rufe("neu", {"name": "x", "privat": "kurz", "peer": PEER, "adresse": "192.0.2.2/32", "endpunkt": "a:1"})
        self.assertEqual(code, 1)
        self.assertEqual(z[0]["feld"], "privat")
        code, z = self.rufe("neu", {"name": "x", "privat": PRIV, "peer": PEER, "adresse": "192.0.2.2/32", "endpunkt": "a;rm:1"})
        self.assertEqual(z[0]["feld"], "endpunkt")
        code, z = self.rufe("neu", {"name": "x", "privat": PRIV, "peer": PEER, "adresse": "nix", "endpunkt": "a:1"})
        self.assertEqual(z[0]["feld"], "adresse")
        self.assertNotIn("import", self.befehle())

    def test_import_wireguard_und_openvpn(self):
        d = os.path.join(self.tmp.name, "Mein Büro-Zugang!.conf")
        with open(d, "w") as f:
            f.write("[Interface]\nPrivateKey = %s\nAddress = 192.0.2.2/32\n\n[Peer]\nPublicKey = %s\nEndpoint = a:1\nAllowedIPs = 0.0.0.0/0\n" % (PRIV, PEER))
        code, z = self.rufe("importiere", {"datei": d})
        self.assertEqual(code, 0, z)
        with open(self.prot + ".namen") as f:
            self.assertEqual(f.read().strip(), "MeinBro-Zugang.conf")
        self.assertIn("connection.id Mein Büro-Zugang!", self.befehle())
        o = os.path.join(self.tmp.name, "arbeit.ovpn")
        with open(o, "w") as f:
            f.write("client\nremote vpn.example.org 1194\n")
        code, z = self.rufe("importiere", {"datei": o})
        self.assertEqual(code, 1)
        self.assertEqual(z[0]["fehlt"], "networkmanager-openvpn")
        open(os.path.join(self.zusaetze, "nm-openvpn-service.name"), "w").close()
        code, z = self.rufe("importiere", {"datei": o})
        self.assertEqual(code, 0, z)
        self.assertIn("import type openvpn file " + o, self.befehle())

    def test_import_falsche_datei(self):
        d = os.path.join(self.tmp.name, "notiz.txt")
        with open(d, "w") as f:
            f.write("hallo")
        code, z = self.rufe("importiere", {"datei": d})
        self.assertEqual(code, 1)
        code, z = self.rufe("importiere", {"datei": "relativ.conf"})
        self.assertEqual(code, 1)
        self.assertNotIn("import", self.befehle())


if __name__ == "__main__":
    unittest.main()
