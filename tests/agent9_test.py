"""Echter Agent (Welle 9): Absicht verstehen, nachfragen, neue Werkzeuge, Hintergrund, Motoren, Stimme.

Nur Attrappen auf 127.0.0.1, kein Netz, keine echten Programme. Aufruf über agent9_test.sh:
python3 tests/agent9_test.py <repo> <tmp>
"""
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT, TMP = sys.argv[1], os.path.realpath(sys.argv[2])
KI = os.path.join(ROOT, "bin/orchard-ki")
HEIM = os.path.join(TMP, "heim9")
BIN = os.path.join(TMP, "bin9")
KONFIG = HEIM + "/.config/orchard"
gut, schlecht = 0, 0


def pruefe(name, bedingung, zeig=""):
    global gut, schlecht
    if bedingung:
        gut += 1
    else:
        schlecht += 1
        print("FEHLER: %s %s" % (name, str(zeig)[:900]))


def datei(pfad, text, rechte=0o600):
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(pfad, "w", encoding="utf-8") as f:
        f.write(text)
    os.chmod(pfad, rechte)


os.makedirs(HEIM, exist_ok=True)
os.environ.update({"ORCHARD_LANG": "de", "HOME": HEIM, "XDG_DATA_HOME": HEIM + "/.local/share", "XDG_DATA_DIRS": TMP + "/leer9",
                   "XDG_CONFIG_HOME": HEIM + "/.config", "XDG_STATE_HOME": HEIM + "/.local/state"})
lader = importlib.machinery.SourceFileLoader("orchard_ki9", KI)
spec = importlib.util.spec_from_loader("orchard_ki9", lader)
ki = importlib.util.module_from_spec(spec)
lader.exec_module(ki)

# ── Stufe 1: Absicht ─────────────────────────────────────────────────────────
for frage, soll in (("Life App", "alltag"), ("öffne mal die life app", "alltag"), ("business", "geschaeft"), ("Notion", "notizen"),
                    ("spotify", "musik"), ("app store", "laden"), ("notizn", "notizen"), ("trainingsplan", "alltag"), ("mein postfach", "mail")):
    f = ki.deute(frage)
    pruefe("Deutung: %s → %s" % (frage, soll), f and f[0]["kennung"] == soll and ki.eindeutig(f), f[:3])
pruefe("Deutung: Unsinn findet nichts", ki.deute("xqzv") == [])

e = {"programm": "Life-App"}
anz = ki.v_programm(e)
pruefe("Programm: Life-App öffnet Alltag", e.get("_orchard") == "alltag" and "Alltag" in anz["name"], (e, anz))
try:
    ki.v_programm({"programm": "zzzqqq"})
    pruefe("Programm: Unbekanntes wird gesperrt", False)
except ki.Gesperrt as x:
    pruefe("Programm: Unbekanntes schlägt Laden vor", "Laden" in str(x), str(x))
try:
    ki.v_programm({"programm": "termine sport"})
    pruefe("Programm: Mehrdeutiges fragt nach", False)
except ki.Gesperrt as x:
    pruefe("Programm: Mehrdeutiges nennt Kandidaten und nachfragen", "nachfragen" in str(x) and "Kalender" in str(x) and "Alltag" in str(x), str(x))

h = ki.absicht_hinweis("Mach mal die Life App auf")
pruefe("Hinweis: Life-App → Alltag im Systemtext", "Alltag" in h, h)
pruefe("Hinweis: normale Frage ohne Hinweis", ki.absicht_hinweis("Wie spät ist es?") == "" and ki.absicht_hinweis("Was steht heute an?") == "")
st = ki.systemtext({"agent": True, "nachrichten": [{"rolle": "nutzer", "text": "öffne die business app"}]})
pruefe("Systemtext: Regeln für den Agenten", "nachfragen" in st and "Plan" in st and "Vorschlag" in st, st)
pruefe("Systemtext: Absicht erkannt", "Geschäft" in st, st)
pruefe("Werkzeuge: app_finden und nachfragen da", {"app_finden", "nachfragen"} <= set(ki.WERKZEUGE))
knapp_l = ki.werkzeug_namen({"nachrichten": [{"rolle": "nutzer", "text": "Mach die Life App auf"}]}, {"name": "Mac", "art": "mac", "lokal": True}, "klein")
pruefe("Knapp: kleine Modelle bekommen nachfragen und App-Werkzeuge", {"nachfragen", "programm_oeffnen", "app_finden"} <= set(knapp_l), knapp_l)
pruefe("app_finden: Liste mit Zweck", "Alltag" in ki.w_app_finden({"begriff": "sport"}) and "Training" in ki.w_app_finden({"begriff": "sport"}))
try:
    ki.v_nachfragen({"frage": "", "optionen": []})
    pruefe("nachfragen: leere Frage gesperrt", False)
except ki.Gesperrt:
    pruefe("nachfragen: leere Frage gesperrt", True)

# ── Attrappen-Server ─────────────────────────────────────────────────────────
anfragen, drehbuch = [], []


def sse(o):
    return b"data: " + json.dumps(o, ensure_ascii=False).encode() + b"\n\n"


def stueck(**delta):
    return sse({"choices": [{"index": 0, "delta": delta}]})


def aufruf(name, argumente):
    return stueck(tool_calls=[{"index": 0, "id": "r" + name, "type": "function", "function": {"name": name, "arguments": json.dumps(argumente)}}])


ENDE = sse({"choices": [{"index": 0, "delta": {}, "finish_reason": "stop"}]}) + b"data: [DONE]\n\n"


class Server(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps({"data": [{"id": "klein"}]}).encode())

    def do_POST(self):
        koerper = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        anfragen.append((self.path, dict(self.headers), koerper))
        if self.path.endswith("/audio/speech"):
            self.send_response(200)
            self.send_header("Content-Type", "audio/wav")
            self.end_headers()
            self.wfile.write(b"RIFF\x24\x00\x00\x00WAVEfmt ")
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()
        for s in (drehbuch.pop(0) if drehbuch else [stueck(content="Gut.")]):
            self.wfile.write(s)
        self.wfile.write(ENDE)


srv = ThreadingHTTPServer(("127.0.0.1", 0), Server)
srv.daemon_threads = True
threading.Thread(target=srv.serve_forever, daemon=True).start()
PORT = srv.server_port

PY = "#!" + sys.executable + "\n"
LOG = "import json, os, sys\nopen(os.environ['HOME'] + '/aufrufe.log', 'a').write(json.dumps(sys.argv[1:]) + '\\n')\n"
datei(BIN + "/orchard-app", PY + LOG, 0o755)
datei(BIN + "/orchard-geheim", PY + """
import os, sys
o = os.environ["HOME"] + "/tresor"; os.makedirs(o, exist_ok=True); p = o + "/" + sys.argv[2]
a = sys.argv[1]
if a == "setze": open(p, "w").write(sys.stdin.read())
elif a == "lies": sys.stdout.write(open(p).read())
elif a == "da": sys.exit(0 if os.path.exists(p) else 1)
elif a == "loesche" and os.path.exists(p): os.unlink(p)
""", 0o755)
UMGEBUNG = {"HOME": HEIM, "PATH": BIN + ":" + os.environ["PATH"], "LANG": "de_DE.UTF-8", "ORCHARD_LANG": "de", "PYTHONDONTWRITEBYTECODE": "1",
            "XDG_RUNTIME_DIR": TMP + "/run9", "XDG_DATA_DIRS": TMP + "/leer9", "http_proxy": "http://127.0.0.1:9", "HTTP_PROXY": "http://127.0.0.1:9"}
datei(KONFIG + "/einstellungen.json", json.dumps({"assistent": {"an": True, "agent": False}}))
datei(KONFIG + "/assistent.json", json.dumps({"anbieter": [{"id": "mac", "name": "Mac", "art": "mac", "adresse": "127.0.0.1:%d" % PORT, "lokal": True}]}))


def chat(auftrag, antworten=True):
    p = subprocess.Popen([KI, "chat"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=UMGEBUNG)
    p.stdin.write(json.dumps(auftrag) + "\n")
    p.stdin.flush()
    alle = []
    for zeile in p.stdout:
        o = json.loads(zeile)
        alle.append(o)
        if "rueckfrage" in o:
            ja = antworten(o["rueckfrage"]) if callable(antworten) else bool(antworten)
            p.stdin.write(json.dumps({"antwort": {"id": o["rueckfrage"]["id"], "ja": ja}}) + "\n")
            p.stdin.flush()
        if "fertig" in o or "fehler" in o:
            break
    p.stdin.close()
    p.wait(20)
    return alle


def letzte(alle):
    return next((o["nachrichten"] for o in reversed(alle) if "nachrichten" in o), [])


# Rückfrage mit Knöpfen: die Runde endet, das Modell wird nicht noch einmal gefragt.
drehbuch[:] = [[aufruf("nachfragen", {"frage": "Welche App meinst du?", "optionen": ["Alltag", "Geschäft", "Alltag"]})], [stueck(content="darf nicht kommen")]]
vorher = len(anfragen)
alle = chat({"anbieter": "mac", "modell": "klein", "agent": True, "frage": "Mach die App auf"})
n = letzte(alle)
pruefe("nachfragen: letzte Nachricht trägt Knöpfe", n and n[-1].get("optionen") == ["Alltag", "Geschäft"] and n[-1]["text"] == "Welche App meinst du?", n[-2:])
pruefe("nachfragen: nur eine Anfrage ans Modell", len(anfragen) - vorher == 1, len(anfragen) - vorher)
pruefe("nachfragen: ohne Ja-Frage", not any("rueckfrage" in o for o in alle), alle)
drehbuch[:] = []

# Life-App wird ohne Rückfrage geöffnet (sanft), als Alltag.
drehbuch[:] = [[aufruf("programm_oeffnen", {"programm": "life app"})], [stueck(content="Alltag ist offen.")]]
alle = chat({"anbieter": "mac", "modell": "klein", "agent": True, "frage": "öffne die life app"}, antworten=False)
log = open(HEIM + "/aufrufe.log").read() if os.path.exists(HEIM + "/aufrufe.log") else ""
pruefe("Life-App: orchard-app alltag gestartet", '["alltag"]' in log, (log, alle[-3:]))
koerper = json.loads(anfragen[-2][2])
pruefe("Life-App: Absicht-Hinweis ging ans Modell", "Alltag" in koerper["messages"][0]["content"], koerper["messages"][0]["content"][-400:])
drehbuch[:] = []

# ── Wissen: Gedächtnis, Rückblick, Lagebild ─────────────────────────────────
pruefe("Gedächtnis: Vorgabe an", ki.gedaechtnis_an())
neu = ki.lerne_aus("Ich heiße Tim und ich mag Jazz am Abend.")
pruefe("Lernen: Name und Vorliebe erkannt", [x["art"] for x in neu] == ["fakt", "vorliebe"] and "Tim" in neu[0]["text"], neu)
for geheim in ("Merk dir, mein Passwort ist sonne123", "merk dir den Code 482913", "Merk dir meinen API-Key sk-abcdefghijklmnopqrstuvwx"):
    pruefe("Lernen: Geheimnis nie gemerkt (%s)" % geheim[:20], ki.lerne_aus(geheim) == [], ki.lies_gedaechtnis())
try:
    ki.v_merken_neu({"text": "Die PIN ist 1234"})
    pruefe("merken: Geheimnis gesperrt", False)
except ki.Gesperrt:
    pruefe("merken: Geheimnis gesperrt", True)
code = subprocess.run([KI, "gedaechtnis"], capture_output=True, text=True, timeout=20, env=UMGEBUNG)
g9 = json.loads(code.stdout.splitlines()[-1])["gedaechtnis"]
pruefe("Gedächtnis überlebt Neustart (neuer Prozess liest es)", any("Tim" in x["text"] for x in g9) and all("sonne" not in x["text"] for x in g9), g9)
pruefe("Gedächtnis: Datei nur für den Nutzer", oct(os.stat(ki.GEDAECHTNIS).st_mode & 0o777) == "0o600", oct(os.stat(ki.GEDAECHTNIS).st_mode))
e9 = subprocess.run([KI, "gedaechtnis-setze", g9[0]["id"]], input="Mein Passwort ist xy", capture_output=True, text=True, timeout=20, env=UMGEBUNG)
pruefe("Gemerktes ändern: Geheimnis abgelehnt", "Geheimnisse" in e9.stdout + e9.stderr, e9.stdout + e9.stderr)

# Neues Gespräch: kennt Gedächtnis, Rückblick und Lagebild – fängt nicht bei null an.
datei(BIN + "/orchard-kalender", PY + """
import json, sys
b = sys.argv[1]
if b == "termine": print(json.dumps({"termine": [{"beginn": "2026-12-28T10:00", "titel": "Zahnarzt"}]}))
elif b == "aufgaben": print(json.dumps({"aufgaben": [{"titel": "Steuer machen", "faellig": "2026-12-30"}]}))
else: print(json.dumps({}))
""", 0o755)
datei(KONFIG + "/einstellungen.json", json.dumps({"assistent": {"an": True, "agent": False, "kontextZeichen": 4000}}))
lb = TMP + "/run9/orchard/lagebild.json"
if os.path.exists(lb):
    os.unlink(lb)
alle = chat({"anbieter": "mac", "modell": "klein", "agent": True, "frage": "Was steht heute an?"})
system = json.loads(anfragen[-1][2])["messages"][0]["content"]
pruefe("Neues Gespräch: Gedächtnis im Systemtext", "Tim" in system, system[-1500:])
pruefe("Neues Gespräch: Rückblick auf frühere Gespräche", "life app" in system.casefold(), system[-1500:])
pruefe("Neues Gespräch: Lagebild mit Terminen und Aufgaben", "Zahnarzt" in system and "Steuer machen" in system, system[-1500:])
gid = next(o["gespraech"]["id"] for o in alle if "gespraech" in o)
for i in range(6):
    chat({"anbieter": "mac", "modell": "klein", "agent": True, "gespraech": gid, "frage": ("Frage %d " % i) + "x" * 1500})
msgs = json.loads(anfragen[-1][2])["messages"]
pruefe("Langes Gespräch: Älteres zusammengefasst statt vergessen", "Früher in diesem Gespräch" in msgs[1]["content"] and "Was steht heute an?" in msgs[1]["content"], msgs[1]["content"][:300])
pruefe("Langes Gespräch: passt in den kleinen Kontext", sum(len(json.dumps(m)) for m in msgs[1:]) < 12000, sum(len(json.dumps(m)) for m in msgs[1:]))
pruefe("Orchard-Wissen: Apps aus der Tabelle", "Alltag" in ki.w_orchard_wissen({"thema": "apps"}))
datei(HEIM + "/.config/quickshell/orchard/tasten.json", json.dumps([{"id": "suche", "taste": "SUPER + Space", "de": "Suche öffnen", "en": "Open search"}]))
pruefe("Orchard-Wissen: Tastenkürzel aus tasten.json", "SUPER + Space: Suche öffnen" in ki.w_orchard_wissen({"thema": "tasten"}))

print("agent9: %d gut, %d schlecht" % (gut, schlecht))
sys.exit(1 if schlecht else 0)
