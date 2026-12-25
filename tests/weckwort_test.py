"""Prüft bin/orchard-weckwort ohne Mikrofon, ohne Netz und ohne echte Spracherkennung (Attrappe: „Ton“ ist Text).
Aufruf über weckwort_test.sh."""
import hashlib
import json
import os
import struct
import subprocess
import sys
import zipfile

ROOT, TMP = sys.argv[1], os.path.realpath(sys.argv[2])
W = os.path.join(ROOT, "bin/orchard-weckwort")
HEIM = os.path.join(TMP, "heim")
BIN = os.path.join(TMP, "bin")
LAUF = os.path.join(TMP, "lauf")
DATEN = HEIM + "/.local/share/orchard/weckwort"
gut, schlecht = 0, 0


def pruefe(name, bedingung, zeig=""):
    global gut, schlecht
    if bedingung:
        gut += 1
    else:
        schlecht += 1
        print("FEHLER: %s %s" % (name, str(zeig)[:900]))


def datei(pfad, inhalt, rechte=0o644):
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(pfad, "wb" if isinstance(inhalt, bytes) else "w") as f:
        f.write(inhalt)
    os.chmod(pfad, rechte)


def lies(pfad):
    try:
        with open(pfad, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""


def einstellungen(o):
    datei(HEIM + "/.config/orchard/einstellungen.json", json.dumps(o))


def rufe(*arg, umg=None, attrappe=True):
    e = dict(os.environ, HOME=HEIM, XDG_RUNTIME_DIR=LAUF, PATH=BIN + ":" + os.environ["PATH"], ORCHARD_LANG="de")
    for k in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME"):
        e.pop(k, None)
    if attrappe:
        e["ORCHARD_WECKWORT_ATTRAPPE"] = "1"
    e.update(umg or {})
    r = subprocess.run([sys.executable, W] + list(arg), capture_output=True, text=True, env=e, timeout=60)
    zeilen = []
    for z in r.stdout.splitlines():
        try:
            zeilen.append(json.loads(z))
        except ValueError:
            pass
    return r, zeilen


os.makedirs(HEIM)
os.makedirs(LAUF, mode=0o700)
PY = "#!" + sys.executable + "\n"
for name in ("qs", "systemctl", "systemd-run"):
    datei(BIN + "/" + name, PY + "import json, os, sys\nopen(os.environ['HOME'] + '/aufrufe.log', 'a').write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + '\\n')\n"
          "sys.exit(1 if 'is-active' in sys.argv or 'is-enabled' in sys.argv else 0)\n", 0o755)


def aufrufe():
    return [json.loads(z) for z in lies(HEIM + "/aufrufe.log").splitlines()]


# ── Ohne Einrichtung: klare Meldung, Dienst bleibt aus ──
r, z = rufe("status", attrappe=False)
pruefe("status ohne Einrichtung", r.returncode == 0 and z and z[0]["status"]["eingerichtet"] is False, r.stdout + r.stderr)
r, z = rufe("hoere", attrappe=False)
pruefe("hoere ohne Einrichtung meldet sich", r.returncode == 1 and "noch nicht geladen" in z[-1].get("fehler", ""), r.stdout)
r, _ = rufe("--schalte", "an", attrappe=False)
pruefe("schalte an ohne Einrichtung: 3, nichts gestartet", r.returncode == 3 and ["systemctl", "--user", "enable", "--now", "orchard-weckwort.service"] not in aufrufe(), aufrufe())

# ── Einrichten aus erfundenen Quellen (file://), Prüfsumme und Wortliste ──
quelle = os.path.join(TMP, "quelle")
os.makedirs(quelle)
rad = os.path.join(quelle, "vosk.whl")
with zipfile.ZipFile(rad, "w") as zf:
    zf.writestr("vosk/libvosk.so", b"\x7fELF erfunden")
    zf.writestr("vosk/__init__.py", "")


def fst(woerter):
    """Kleinstes OpenFst-Kopfstück mit Ausgabe-Symboltabelle, wie es woerter_aus_fst liest."""
    def s(t):
        b = t.encode()
        return struct.pack("<i", len(b)) + b
    kopf = struct.pack("<i", 2125659606) + s("const") + s("standard") + struct.pack("<ii", 1, 2) + struct.pack("<Q", 0) + struct.pack("<qqq", 0, 1, 0)
    tab = struct.pack("<i", 2125658996) + s("words") + struct.pack("<q", len(woerter)) + struct.pack("<q", len(woerter))
    for i, w in enumerate(woerter):
        tab += s(w) + struct.pack("<q", i)
    return kopf + tab


modell = os.path.join(quelle, "modell.zip")
with zipfile.ZipFile(modell, "w") as zf:
    n = "vosk-model-small-de-0.15/"
    zf.writestr(n + "am/final.mdl", b"a")
    zf.writestr(n + "conf/mfcc.conf", b"c")
    zf.writestr(n + "graph/HCLr.fst", b"h")
    zf.writestr(n + "graph/Gr.fst", fst(["<eps>", "hey", "york", "hart", "computer", "wie", "spät", "ist", "es", "ich", "[unk]"]))
    zf.writestr("../boese.txt", b"nein")


def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()


import platform  # noqa: E402
m = {"amd64": "x86_64", "arm64": "aarch64"}.get(platform.machine().lower(), platform.machine().lower())
q = os.path.join(TMP, "quellen.json")
datei(q, json.dumps({"bibliothek": {m: ["file://" + rad, os.path.getsize(rad), sha(rad)]},
                     "modelle": {"de": ["vosk-model-small-de-0.15", "file://" + modell, os.path.getsize(modell), sha(modell)]}}))
falsch = os.path.join(TMP, "falsch.json")
datei(falsch, json.dumps({"bibliothek": {m: ["file://" + rad, os.path.getsize(rad), "0" * 64]}, "modelle": {}}))
r, z = rufe("einrichten", "de", umg={"ORCHARD_WECKWORT_QUELLEN": falsch}, attrappe=False)
pruefe("falsche Prüfsumme: nichts eingerichtet", r.returncode == 1 and "Prüfsumme" in z[-1].get("fehler", "") and not os.path.exists(DATEN + "/lib/libvosk.so"), r.stdout)
r, z = rufe("einrichten", "de", umg={"ORCHARD_WECKWORT_QUELLEN": q}, attrappe=False)
pruefe("einrichten klappt", r.returncode == 0 and z[-1] == {"fertig": True}, r.stdout + r.stderr)
pruefe("Fortschritt gemeldet", any(o.get("schritt") == "laden" for o in z) and any(o.get("schritt") == "pruefen" for o in z), z)
pruefe("Bibliothek liegt bereit", lies(DATEN + "/lib/libvosk.so").startswith("\x7fELF"))
pruefe("nichts außerhalb ausgepackt", not os.path.exists(os.path.join(DATEN, "..", "boese.txt")) and not os.path.exists(os.path.join(HEIM, ".local/share/orchard/boese.txt")))
pruefe("Weckwort-Teil ohne Gr.fst", os.path.isdir(DATEN + "/vosk-model-small-de-0.15-wach") and not os.path.exists(DATEN + "/vosk-model-small-de-0.15-wach/graph/Gr.fst"))
pruefe("Wortliste aus Gr.fst gelesen", "york 2\n" in lies(DATEN + "/vosk-model-small-de-0.15-wach/graph/words.txt"), lies(DATEN + "/vosk-model-small-de-0.15-wach/graph/words.txt"))
pruefe("Verweise sind relativ", not os.readlink(DATEN + "/vosk-model-small-de-0.15-wach/am").startswith("/"))
pruefe("Download nicht ins Repo", not os.path.exists(os.path.join(ROOT, "vosk-model-small-de-0.15")))
r, z = rufe("status", attrappe=False)
pruefe("status nach Einrichtung", z and z[0]["status"]["eingerichtet"] is True and z[0]["status"]["name"] == "hey_computer", r.stdout)

# ── Erkennen aus „Dateien“ (Attrappe): Weckwort als Wortfolge, Text danach ──
proben = os.path.join(TMP, "proben")
datei(proben + "/ja.txt", "hey york hart wie spät ist es\n")
datei(proben + "/nein.txt", "ich hey es york\n")
datei(proben + "/computer.txt", "hey computer\n")
einstellungen({"assistent": {"weckwortName": "hey_orchard"}})
r, z = rufe("pruefe", proben + "/ja.txt", proben + "/nein.txt", proben + "/computer.txt")
erg = {o["datei"]: o for o in z if "datei" in o}
pruefe("Weckwort erkannt, Frage danach als Text", erg.get("ja.txt", {}).get("weckwort") and erg["ja.txt"]["text"] == "wie spät ist es", r.stdout + r.stderr)
pruefe("einzelne Wörter wecken nicht", erg.get("nein.txt", {}).get("weckwort") is False, erg)
pruefe("anderes Weckwort weckt nicht", erg.get("computer.txt", {}).get("weckwort") is False, erg)
einstellungen({"assistent": {"weckwortName": "hey_computer"}})
r, z = rufe("pruefe", proben + "/computer.txt")
pruefe("Weckwort wählbar", z and z[0].get("weckwort") is True, r.stdout)
einstellungen({"assistent": {"weckwortName": "gibtsnicht"}})
r, z = rufe("pruefe", proben + "/computer.txt")
pruefe("unbekannter Name fällt auf die Vorgabe", z and z[0].get("weckwort") is True, r.stdout)

# Gelernte Aussprache zählt mit
einstellungen({"assistent": {"weckwortName": "hey_orchard"}})
datei(proben + "/eigen.txt", "ich york es wie spät\n")
datei(DATEN + "/gelernt.json", json.dumps({"de": {"hey_orchard": ["ich york"]}}))
r, z = rufe("pruefe", proben + "/eigen.txt")
pruefe("gelernte Aussprache weckt", z and z[0].get("weckwort") is True and z[0]["text"] == "es wie spät", r.stdout)
os.unlink(DATEN + "/gelernt.json")

# ── Dienst: Mikrofon-Attrappe, Weckwort öffnet den Assistenten über die Oberfläche ──
open(HEIM + "/aufrufe.log", "w").close()
einstellungen({"assistent": {"weckwort": True, "weckwortName": "hey_orchard"}})
mik = "printf 'ich und du\\nhey york hart\\n'; sleep 0.3; printf 'wie spät ist es\\n'"
r, _ = rufe("lauschen", umg={"ORCHARD_WECKWORT_MIKRO": mik, "ORCHARD_WECKWORT_EINMAL": "1"})
ohr = json.loads(lies(LAUF + "/orchard-weckwort/zuhoeren.json") or "{}")
pruefe("Dienst: Text nach dem Weckwort", ohr.get("zustand") == "fertig" and ohr.get("text") == "wie spät ist es", (ohr, r.stdout, r.stderr))
pruefe("Dienst: Zeitstempel für den Assistenten", ohr.get("zeit", 0) > 0 and "n" in ohr)
pruefe("Dienst: Assistent über die Oberfläche geöffnet", ["qs", "-c", "orchard", "ipc", "call", "assistent", "zuhoeren"] in aufrufe(), aufrufe())
pruefe("Dienst: Zustand am Ende", json.loads(lies(LAUF + "/orchard-weckwort/zustand.json") or "{}").get("lauscht") is False)

# Gesperrt: Mikrofon bleibt zu
open(HEIM + "/aufrufe.log", "w").close()
if os.path.exists(LAUF + "/orchard-weckwort/zuhoeren.json"):
    os.unlink(LAUF + "/orchard-weckwort/zuhoeren.json")
datei(HEIM + "/.local/state/orchard/gesperrt", "sitzung\n")
p = subprocess.Popen([sys.executable, W, "lauschen"], env=dict(os.environ, HOME=HEIM, XDG_RUNTIME_DIR=LAUF, PATH=BIN + ":" + os.environ["PATH"], ORCHARD_WECKWORT_ATTRAPPE="1", ORCHARD_LANG="de",
                     ORCHARD_WECKWORT_MIKRO="touch '%s/mikro-offen'; printf 'hey york hart\\n'" % TMP), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
try:
    p.wait(timeout=3)
except subprocess.TimeoutExpired:
    p.terminate()
    p.wait()
pruefe("gesperrt: Mikrofon nie geöffnet", not os.path.exists(TMP + "/mikro-offen") and not os.path.exists(LAUF + "/orchard-weckwort/zuhoeren.json"))
pruefe("gesperrt: Pause vermerkt", json.loads(lies(LAUF + "/orchard-weckwort/zustand.json") or "{}").get("lauscht") is False)
os.unlink(HEIM + "/.local/state/orchard/gesperrt")

# Ausgeschaltet: ebenso
einstellungen({"assistent": {"weckwort": False}})
p = subprocess.Popen([sys.executable, W, "lauschen"], env=dict(os.environ, HOME=HEIM, XDG_RUNTIME_DIR=LAUF, PATH=BIN + ":" + os.environ["PATH"], ORCHARD_WECKWORT_ATTRAPPE="1", ORCHARD_LANG="de",
                     ORCHARD_WECKWORT_MIKRO="touch '%s/mikro-offen'" % TMP), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
try:
    p.wait(timeout=3)
except subprocess.TimeoutExpired:
    p.terminate()
    p.wait()
pruefe("aus: Mikrofon nie geöffnet", not os.path.exists(TMP + "/mikro-offen"))

# Einmal zuhören (Mikrofon-Knopf)
einstellungen({})
r, z = rufe("hoere", umg={"ORCHARD_WECKWORT_MIKRO": "printf 'öffne die musik\\n'"})
pruefe("hoere: Zwischenstand und Ergebnis", z and z[0] == {"zustand": "hoert", "text": ""} and z[-1] == {"zustand": "fertig", "text": "öffne die musik"}, r.stdout + r.stderr)
r, z = rufe("hoere", umg={"ORCHARD_WECKWORT_MIKRO": "true"})
pruefe("hoere: Stille ist leer", z and z[-1].get("zustand") == "leer", r.stdout)

# Anlernen speichert die Aussprache
r, z = rufe("anlernen", umg={"ORCHARD_WECKWORT_MIKRO": "printf 'hey york hart\\n'; sleep 0.2; printf 'ich york\\n'; sleep 0.2; printf '\\n'"})
gelernt = json.loads(lies(DATEN + "/gelernt.json") or "{}")
pruefe("anlernen merkt sich die Aussprache", "ich york" in gelernt.get("de", {}).get("hey_computer", []) and z[-1].get("fertig"), (gelernt, r.stdout, r.stderr))
pruefe("anlernen meldet Runden", sum(1 for o in z if o.get("anlernen", {}).get("zustand") == "sprich") == 3, z)

# ── Schalten und Entfernen ──
open(HEIM + "/aufrufe.log", "w").close()
r, _ = rufe("--schalte", "an", attrappe=False)
pruefe("schalte an startet den Dienst", r.returncode == 0 and ["systemctl", "--user", "enable", "--now", "orchard-weckwort.service"] in aufrufe(), aufrufe())
r, _ = rufe("--schalte", "kaputt", attrappe=False)
pruefe("schalte mit Unsinn", r.returncode == 64)
r, z = rufe("entfernen", attrappe=False)
pruefe("entfernen löscht alles", r.returncode == 0 and not os.path.exists(DATEN), r.stdout)

# Nie als root, keine fremden Namen in der Oberfläche
quelltext = lies(W)
pruefe("kein sudo im Helfer", "sudo" not in quelltext)
pruefe("feste Fassung und Prüfsummen", 'FASSUNG = "0.3.45"' in quelltext and quelltext.count('"https://') >= 4 and len([x for x in quelltext.split('"') if len(x) == 64 and all(c in "0123456789abcdef" for c in x)]) >= 4)

print("weckwort_test.py: %d bestanden, %d fehlgeschlagen" % (gut, schlecht))
sys.exit(1 if schlecht else 0)
