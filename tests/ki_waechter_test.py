"""Prüft bin/orchard-ki-waechter mit nachgebautem /proc und /sys und falschen Programmen. Aufruf über ki_test.sh."""
import json
import os
import subprocess
import sys
import time

ROOT, TMP = sys.argv[1], os.path.realpath(sys.argv[2])
W = os.path.join(ROOT, "bin/orchard-ki-waechter")
HEIM = os.path.join(TMP, "w-heim")
BIN = os.path.join(TMP, "w-bin")
SYS = os.path.join(TMP, "w-sys")
MERKER = HEIM + "/.local/state/orchard/ki-waechter.json"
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


def lies(pfad):
    try:
        with open(pfad, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""


os.makedirs(HEIM)
PY = "#!" + sys.executable + "\n"
datei(BIN + "/notify-send", PY + "import json, os, sys\nopen(os.environ['HOME'] + '/notify.log', 'a').write(json.dumps(sys.argv[1:]) + '\\n')\n", 0o755)
datei(BIN + "/ps", PY + "print('3000000 firefox')\n", 0o755)
datei(BIN + "/systemctl", PY + """
import json, os, sys
a = sys.argv[1:]; h = os.environ["HOME"]
open(h + "/systemctl.log", "a").write(json.dumps(a) + "\\n")
if "--failed" in a and "--user" not in a: print("kaputt.service loaded failed failed Kaputt")
if "is-enabled" in a: sys.exit(1)
""", 0o755)


def speicher(frei_kb):
    datei(SYS + "/proc/meminfo", "MemTotal: 8000000 kB\nMemFree: 100 kB\nMemAvailable: %d kB\nSwapTotal: 0 kB\nSwapFree: 0 kB\n" % frei_kb)


speicher(200000)
datei(SYS + "/proc/mounts", "")
datei(SYS + "/sys/class/power_supply/BAT0/energy_full", "50000\n")
datei(SYS + "/sys/class/power_supply/BAT0/energy_full_design", "100000\n")
datei(SYS + "/sys/class/thermal/thermal_zone0/temp", "95000\n")
UMG = {"HOME": HEIM, "PATH": BIN + ":" + os.environ["PATH"], "LANG": "de_DE.UTF-8", "ORCHARD_SYS": SYS, "PYTHONDONTWRITEBYTECODE": "1"}


def lauf(*arg, **umg):
    e = subprocess.run([W] + list(arg), capture_output=True, text=True, timeout=20, env=dict(UMG, **umg))
    return e.returncode, e.stdout, e.stderr


def meldungen():
    return [json.loads(z) for z in lies(HEIM + "/notify.log").splitlines()]


code, aus, _ = lauf("--zeige")
funde = {f["schluessel"] for f in json.loads(aus)}
pruefe("--zeige findet Speicher, Akku, Wärme und Dienst", code == 0 and {"speicher", "akku-gesundheit", "waerme", "dienst:kaputt.service"} <= funde, aus)
pruefe("--zeige meldet und merkt nichts", not meldungen() and not os.path.exists(MERKER))
code, _, _ = lauf()
m = meldungen()
titel = [x[x.index("--") + 1] for x in m]
pruefe("erste Runde meldet Auffälliges", code == 0 and {"Arbeitsspeicher fast voll", "Akku hat nachgelassen", "Computer wird sehr warm", "Systemdienst ausgefallen"} <= set(titel), titel)
pruefe("Mitteilung nennt den größten Verbraucher", any("firefox" in x[-1] for x in m), m)
pruefe("Merker nur für den Nutzer", os.path.exists(MERKER) and (os.stat(MERKER).st_mode & 0o077) == 0)
anzahl = len(m)
lauf("--jetzt")
pruefe("dasselbe nicht noch einmal", len(meldungen()) == anzahl, meldungen()[anzahl:])
speicher(4000000)
lauf("--jetzt")
pruefe("Behobenes wird vergessen", "speicher" not in json.load(open(MERKER))["gemeldet"], lies(MERKER))
speicher(200000)
lauf("--jetzt")
pruefe("kommt es wieder, wird es wieder gemeldet", len(meldungen()) == anzahl + 1 and "Arbeitsspeicher" in meldungen()[-1][meldungen()[-1].index("--") + 1], meldungen()[anzahl:])
os.unlink(MERKER)
open(HEIM + "/notify.log", "w").close()
datei(HEIM + "/.config/orchard/einstellungen.json", json.dumps({"assistent": {"waechter": False}}))
lauf()
pruefe("ausgeschaltet: keine Prüfung", not meldungen() and not os.path.exists(MERKER))
datei(HEIM + "/.config/orchard/einstellungen.json", json.dumps({"assistent": {"waechterMinuten": 60}, "sprache": "en"}))
lauf()
pruefe("Englisch nach Einstellung", any(x[x.index("--") + 1] == "Memory almost full" for x in meldungen()), meldungen())
n = len(meldungen())
o = json.load(open(MERKER))
o["gemeldet"] = {}
o["zuletzt"] = time.time() - 20 * 60
json.dump(o, open(MERKER, "w"))
lauf()
pruefe("Abstand wird eingehalten", len(meldungen()) == n, meldungen()[n:])
o["zuletzt"] = time.time() - 61 * 60
json.dump(o, open(MERKER, "w"))
lauf()
pruefe("nach dem Abstand wieder geprüft", len(meldungen()) > n)
datei(HEIM + "/.local/state/orchard/aktualisierung.json", json.dumps({"stand": {"zeit": time.time() - 15 * 86400, "arch": {"pakete": ["x"] * 90}, "neustart": "linux"}}))
funde = {f["schluessel"] for f in json.loads(lauf("--zeige")[1])}
pruefe("Updates: alt, viele, Neustart", {"updates-alt", "updates-viele", "neustart"} <= funde, funde)
code, _, _ = lauf("--schalte", "an")
pruefe("Timer einschalten", code == 0 and ["--user", "enable", "--now", "orchard-ki-waechter.timer"] in [json.loads(z) for z in lies(HEIM + "/systemctl.log").splitlines()])
pruefe("falscher Aufruf", lauf("--schalte", "rm")[0] == 64 and lauf("quatsch")[0] == 64)
print("ki_waechter_test.py: %d bestanden, %d fehlgeschlagen" % (gut, schlecht))
sys.exit(1 if schlecht else 0)
