"""Prüft den Bluetooth-Teil von bin/orchard-system mit falschem bluetoothctl und pkexec. Aufruf über bluetooth_test.sh."""
import json
import os
import subprocess
import sys

ROOT, TMP = sys.argv[1], os.path.realpath(sys.argv[2])
S = os.path.join(ROOT, "bin/orchard-system")
BIN = os.path.join(TMP, "bin")
WURZEL = os.path.join(TMP, "wurzel")
gut, schlecht = 0, 0


def pruefe(name, bedingung, zeig=""):
    global gut, schlecht
    if bedingung:
        gut += 1
    else:
        schlecht += 1
        print("FEHLER: %s %s" % (name, str(zeig)[:900]))


def datei(pfad, text, rechte=0o644):
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(pfad, "w", encoding="utf-8") as f:
        f.write(text)
    os.chmod(pfad, rechte)


INFO = {
    # Gekoppelt, aber ohne Namen: nur die Modalias verrät das Modell.
    "4C:87:5D:12:34:56": "Device 4C:87:5D:12:34:56 (public)\n\tAlias: 4C-87-5D-12-34-56\n\tClass: 0x00240418\n\tIcon: audio-headphones\n\tPaired: yes\n\tTrusted: yes\n\tConnected: yes\n\tModalias: bluetooth:v004Cp200Ed0B21\n\tBattery Percentage: 0x50 (80)\n",
    # Eigener Name vor Gerätename.
    "D0:3F:27:11:22:33": "Device D0:3F:27:11:22:33 (random)\n\tName: MX Master 3\n\tAlias: Meine Maus\n\tAppearance: 0x03c2\n\tIcon: input-mouse\n\tPaired: yes\n\tConnected: no\n",
    # Ohne Symbol: Typ aus der Geräteklasse.
    "E8:9F:6D:44:55:66": "Device E8:9F:6D:44:55:66 (public)\n\tName: K3\n\tAlias: K3\n\tClass: 0x00002540\n\tPaired: no\n\tConnected: no\n",
    # Nichts bekannt.
    "6A:11:22:33:44:01": "Device 6A:11:22:33:44:01 (random)\n\tAlias: 6A-11-22-33-44-01\n\tPaired: no\n",
}
datei(BIN + "/bluetoothctl", "#!" + sys.executable + "\nimport json, sys\nINFO = " + json.dumps(INFO) + "\na = sys.argv[1:]\n"
      "if a == ['devices']:\n    print('\\n'.join('Device %s x' % k for k in INFO))\n"
      "elif a[:1] == ['info'] and a[1] in INFO:\n    print(INFO[a[1]], end='')\nelse:\n    sys.exit(1)\n", 0o755)
datei(BIN + "/pkexec", "#!" + sys.executable + "\nimport json, os, sys\nopen(os.environ['PROTOKOLL'], 'a').write(json.dumps(sys.argv[1:]) + '\\n')\n", 0o755)


def rufe(*arg, pfad=None):
    e = dict(os.environ, PATH=pfad or (BIN + ":/usr/bin:/bin"), ORCHARD_WURZEL=WURZEL, PROTOKOLL=TMP + "/pkexec.log")
    r = subprocess.run([sys.executable, S] + list(arg), capture_output=True, text=True, env=e, timeout=60)
    try:
        return r, json.loads(r.stdout)
    except ValueError:
        return r, {}


datei(WURZEL + "/etc/bluetooth/main.conf", "[General]\n#Experimental = false\n#KernelExperimental = false\n[Policy]\n")
r, o = rufe("bluetooth")
g = {x["adresse"]: x for x in o.get("geraete", [])}
pruefe("alle Geräte gelesen", len(g) == 4 and o.get("bluetoothctl") is True, r.stdout + r.stderr)
a = g.get("4C:87:5D:12:34:56", {})
pruefe("ohne Namen: Modell aus der Modalias", a.get("anzeige") == "AirPods Pro" and a.get("name") == "" and a.get("alias") == "", a)
pruefe("Akkustand gelesen", a.get("akku") == 80, a)
pruefe("verbunden und gekoppelt", a.get("verbunden") is True and a.get("gekoppelt") is True, a)
m = g.get("D0:3F:27:11:22:33", {})
pruefe("eigener Name vor Gerätename", m.get("anzeige") == "Meine Maus" and m.get("name") == "MX Master 3" and m.get("icon") == "input-mouse", m)
pruefe("ohne Akku: null", m.get("akku") is None, m)
pruefe("Typ aus der Geräteklasse", g.get("E8:9F:6D:44:55:66", {}).get("icon") == "input-keyboard", g.get("E8:9F:6D:44:55:66"))
pruefe("nichts bekannt: leerer Name statt Adresse", g.get("6A:11:22:33:44:01", {}).get("anzeige") == "", g.get("6A:11:22:33:44:01"))
pruefe("Experimental noch aus", o.get("experimentell") is False, o)
r, o = rufe("bluetooth", "D0:3F:27:11:22:33", "kaputt; rm -rf /")
pruefe("nur gewünschte, gültige Adressen", [x["adresse"] for x in o.get("geraete", [])] == ["D0:3F:27:11:22:33"], o)
os.makedirs(TMP + "/leer")
r, o = rufe("bluetooth", pfad=TMP + "/leer")
pruefe("ohne bluetoothctl", o.get("bluetoothctl") is False and o.get("geraete") == [], o)

# Akkustand freischalten: einmal pkexec mit festem Skript
r, o = rufe("bluetooth-akku")
log = [json.loads(z) for z in open(TMP + "/pkexec.log").read().splitlines()]
pruefe("Freischalten über pkexec", o.get("ok") is True and len(log) == 1 and log[0][:2] == ["/bin/sh", "-c"], (o, log))
skript = log[0][2] if log else ""
pruefe("Skript nur für main.conf", "/etc/bluetooth/main.conf" in skript and "Experimental = true" in skript and "orchard-vorher" in skript)
# Das Skript an einer Kopie ausprobieren.
# Nur mit GNU sed (wie unter Arch); das sed auf dem Mac versteht -i anders.
if subprocess.run(["sed", "--version"], capture_output=True).returncode == 0:
    kopie = TMP + "/main.conf"
    datei(kopie, "[General]\n#Experimental = false\n#KernelExperimental = false\n[Policy]\n")
    subprocess.run(["sh", "-c", skript.replace("/etc/bluetooth/main.conf", kopie).replace("systemctl try-restart bluetooth.service", "true")], check=False)
    text = open(kopie).read()
    pruefe("Skript setzt Experimental", "\nExperimental = true\n" in text and "#KernelExperimental = false" in text, text)
    pruefe("Skript sichert das Original", os.path.exists(kopie + ".orchard-vorher"))
    datei(kopie, "[General]\nName = x\n")
    subprocess.run(["sh", "-c", skript.replace("/etc/bluetooth/main.conf", kopie).replace("systemctl try-restart bluetooth.service", "true")], check=False)
    pruefe("Skript ergänzt fehlende Zeile", open(kopie).read() == "[General]\nExperimental = true\nName = x\n", open(kopie).read())
datei(WURZEL + "/etc/bluetooth/main.conf", "[General]\nExperimental = true\n")
os.unlink(TMP + "/pkexec.log")
r, o = rufe("bluetooth-akku")
pruefe("schon an: kein pkexec", o.get("ok") is True and not os.path.exists(TMP + "/pkexec.log"), o)
r, o = rufe("bluetooth")
pruefe("Experimental erkannt", o.get("experimentell") is True, o)

print("bluetooth_test.py: %d bestanden, %d fehlgeschlagen" % (gut, schlecht))
sys.exit(1 if schlecht else 0)
