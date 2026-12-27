"""Attrappen-Server, falsche Programme und Prüfungen für bin/orchard-ki. Aufruf über ki_test.sh."""
import json
import os
import queue
import signal
import stat
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT, TMP = sys.argv[1], os.path.realpath(sys.argv[2])
KI = os.path.join(ROOT, "bin/orchard-ki")
SCHLUESSEL = "sk-attrappe-0123456789abcdefXYZ"
HEIM = os.path.join(TMP, "heim")
BIN = os.path.join(TMP, "bin")
FREI = os.path.join(HEIM, "Projekt")
gut, schlecht = 0, 0
alle_ausgaben = []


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


def lies(pfad):
    with open(pfad, encoding="utf-8") as f:
        return f.read()


# ── Attrappen-Server ─────────────────────────────────────────────────────────
anfragen = []
abbrueche = []  # Abbruch-Anfragen an den Mac-Server
fremde = []  # Anfragen, die nur eine Weiterleitung auslösen könnte
drehbuch = []  # Werkzeugaufrufe, die der Reihe nach verlangt werden
WARTEN = threading.Event()
SCHLUESSEL_PFLICHT = False


def sse(o):
    return b"data: " + json.dumps(o, ensure_ascii=False).encode() + b"\n\n"


def stueck(**delta):
    return sse({"choices": [{"index": 0, "delta": delta}]})


ENDE = sse({"choices": [{"index": 0, "delta": {}, "finish_reason": "stop"}]}) + b"data: [DONE]\n\n"


class Server(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def kopf(self, status=200, art="text/event-stream", **mehr):
        self.send_response(status)
        self.send_header("Content-Type", art)
        for k, w in mehr.items():
            self.send_header(k, w)
        self.end_headers()

    def do_GET(self):
        anfragen.append((self.path, dict(self.headers), None))
        if self.path.startswith("/um/"):
            return self.kopf(302, Location="http://127.0.0.1:%d/fremd" % self.server.server_port)
        if self.path == "/fremd":
            fremde.append(dict(self.headers))
        if self.path == "/api/tags":
            self.kopf(art="application/json")
            return self.wfile.write(json.dumps({"models": [{"name": "llama3.2:3b", "size": 2000}, {"name": "-böse"}, 5]}).encode())
        if self.path == "/v1/models" and self.headers.get("Authorization") is None and SCHLUESSEL_PFLICHT:
            self.kopf(401, "application/json")
            return self.wfile.write(b"{}")
        if self.path == "/mac/status":
            self.kopf(art="application/json")
            return self.wfile.write(json.dumps({"loaded": ["a-modell"], "state": "bereit", "queue": 2}).encode())
        if self.path in ("/macalt/status", "/macalt/v1/status"):
            self.kopf(404, "application/json")
            return self.wfile.write(b"{}")
        if self.path == "/macalt/v1/queue":
            self.kopf(art="application/json")
            return self.wfile.write(json.dumps({"pending": [1, 2, 3]}).encode())
        if self.path == "/leer/models":
            self.kopf(404, "application/json")
            return self.wfile.write(b"{}")
        self.kopf(art="application/json")
        self.wfile.write(json.dumps({"data": [{"id": "b-modell"}, {"id": "a-modell"}, {"id": "böse\n"}, 7]}).encode())

    def do_POST(self):
        k = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if self.path.endswith("/chat/completions/cancel"):
            abbrueche.append((self.path, dict(self.headers), k))
            self.kopf(art="application/json")
            return self.wfile.write(b"{}")
        anfragen.append((self.path, dict(self.headers), k))
        m = k["model"]
        if self.path == "/api/show":
            self.kopf(art="application/json")
            return self.wfile.write(json.dumps({"capabilities": ["completion", "vision"] if m == "bildmodell" else ["completion"]}).encode())
        if self.path == "/api/pull":
            self.kopf(art="application/x-ndjson")
            if m == "fehlt":
                return self.wfile.write(b'{"error": "pull model manifest: file does not exist"}\n')
            for z in ({"status": "pulling manifest"}, {"status": "pulling a", "digest": "a", "total": 100, "completed": 40}, {"status": "pulling a", "digest": "a", "total": 100, "completed": 100}, {"status": "success"}):
                try:
                    self.wfile.write(json.dumps(z).encode() + b"\n")
                    self.wfile.flush()
                except OSError:
                    return
                time.sleep(0.35)
            return
        if self.path.startswith("/um/"):
            return self.kopf(307, Location="http://127.0.0.1:%d/fremd" % self.server.server_port)
        if self.path == "/fremd":
            fremde.append(dict(self.headers))
        if m.startswith("fehler-"):
            self.kopf(int(m[7:]), "application/json")
            # Ein Server, der den Schlüssel zurückspiegelt.
            return self.wfile.write(json.dumps({"error": {"message": "kaputt " + str(self.headers.get("Authorization"))}}).encode())
        if m == "ganz":
            self.kopf(art="application/json")
            return self.wfile.write(json.dumps({"choices": [{"message": {"content": "alles auf einmal"}}]}).encode())
        self.kopf()
        w = self.wfile
        if m == "geteilt":
            for b in stueck(content="Grüße 🍎 äöü") + ENDE:
                w.write(bytes([b]))
                w.flush()
                time.sleep(0.0005)
        elif m == "spiegel":
            w.write(stueck(content="Dein Schlüssel: " + self.headers.get("Authorization", "")) + ENDE)
        elif m == "abriss":
            w.write(stueck(content="halb"))
        elif m == "langsam":
            w.write(stueck(content="Anfang"))
            w.flush()
            WARTEN.wait(20)
        elif m == "stumm":
            WARTEN.wait(20)
        elif m.startswith("werkzeug"):
            if m == "werkzeug-endlos" or (drehbuch and k["messages"][-1]["role"] in ("user", "tool")):
                aufrufe = [("system_zustand", {})] if m == "werkzeug-endlos" else drehbuch.pop(0)
                for i, (name, arg) in enumerate(aufrufe):
                    text = arg if isinstance(arg, str) else json.dumps(arg)
                    # Argumente in zwei Teilen, alle mit Nummer 0 wie bei manchen Servern
                    w.write(stueck(tool_calls=[{"index": 0, "id": "c%d" % i, "function": {"name": name, "arguments": text[:5]}}]))
                    w.write(stueck(tool_calls=[{"index": 0, "function": {"arguments": text[5:]}}]))
                w.write(ENDE)
            else:
                w.write(stueck(content="fertig") + ENDE)
        else:
            for x in ("Hal", "lo"):
                w.write(stueck(content=x))
            w.write(ENDE)


srv = ThreadingHTTPServer(("127.0.0.1", 0), Server)
srv.daemon_threads = True
threading.Thread(target=srv.serve_forever, daemon=True).start()
PORT = srv.server_port

# ── falsche Programme ────────────────────────────────────────────────────────
PY = "#!" + sys.executable + "\n"
datei(BIN + "/orchard-geheim", PY + """
import os, sys
o = os.environ["HOME"] + "/tresor"; os.makedirs(o, exist_ok=True); p = o + "/" + sys.argv[2]
a = sys.argv[1]
if a == "setze": open(p, "w").write(sys.stdin.read())
elif a == "lies": sys.stdout.write(open(p).read())
elif a == "da": sys.exit(0 if os.path.exists(p) else 1)
elif a == "loesche" and os.path.exists(p): os.unlink(p)
""", 0o755)
datei(BIN + "/bwrap", PY + """
import json, os, sys
a = sys.argv[1:]; i = a.index("--")
open(os.environ["HOME"] + "/bwrap.log", "a").write(json.dumps(a[:i]) + "\\n")
os.chdir(a[a.index("--chdir") + 1]); os.execv(a[i + 1], a[i + 1:])
""", 0o755)
datei(BIN + "/claude", PY + """
import json, os, sys
open(os.environ["HOME"] + "/claude.log", "w").write(json.dumps({"argv": sys.argv[1:], "ein": sys.stdin.read(), "cwd": os.getcwd(), "agent": os.environ.get("SSH_AUTH_SOCK")}))
def z(o): print(json.dumps(o), flush=True)
z({"type": "system", "subtype": "init", "session_id": "11111111-2222-3333-4444-555555555555"})
z({"type": "stream_event", "event": {"type": "content_block_start", "content_block": {"type": "text"}}})
z({"type": "stream_event", "event": {"type": "content_block_delta", "delta": {"type": "text_delta", "text": "Hallo von "}}})
z({"type": "stream_event", "event": {"type": "content_block_delta", "delta": {"type": "text_delta", "text": "Claude"}}})
z({"type": "assistant", "message": {"content": [{"type": "text", "text": "Hallo von Claude"}, {"type": "tool_use", "name": "Read", "input": {"file_path": "a.txt"}}]}})
z({"type": "result", "subtype": "success", "is_error": False, "result": "Hallo von Claude"})
""", 0o755)
datei(BIN + "/codex", PY + """
import json, os, sys, time
open(os.environ["HOME"] + "/codex.log", "w").write(json.dumps({"argv": sys.argv[1:], "ein": sys.stdin.read()}))
def z(o): print(json.dumps(o), flush=True)
z({"type": "thread.started", "thread_id": "019a-abcdef"}); z({"type": "turn.started"})
if os.path.exists("haengt"): time.sleep(30)
z({"type": "item.started", "item": {"type": "command_execution", "command": "ls"}})
z({"type": "item.completed", "item": {"type": "agent_message", "text": "Hallo von Codex"}})
z({"type": "turn.completed", "usage": {}})
""", 0o755)
datei(BIN + "/ssh", PY + """
import json, os, socket, sys, threading
open(os.environ["HOME"] + "/ssh.log", "a").write(json.dumps([os.getpid(), sys.argv[1:]]) + "\\n")
if sys.argv[-1] == "kaputt": sys.exit(255)
ip, lokal, host, port = sys.argv[sys.argv.index("-L") + 1].split(":")
s = socket.create_server((ip, int(lokal)))
def pumpe(a, b):
    try:
        while (d := a.recv(65536)): b.sendall(d)
        b.shutdown(1)
    except OSError: pass
while True:
    c, _ = s.accept(); d = socket.create_connection((host, int(port)))
    for x, y in ((c, d), (d, c)): threading.Thread(target=pumpe, args=(x, y), daemon=True).start()
""", 0o755)
for n in ("systemd-run", "kitty", "gio"):
    datei(BIN + "/" + n, PY + "import json, os, sys\nopen(os.environ['HOME'] + '/%s.log', 'a').write(json.dumps(sys.argv[1:]) + '\\n')\n" % n, 0o755)
datei(BIN + "/qs", PY + "import json, os, sys\nopen(os.environ['HOME'] + '/qs.log', 'a').write(json.dumps(sys.argv[1:]) + '\\n')\nprint('ok')\n", 0o755)
datei(BIN + "/systemctl", PY + """
import json, os, sys
a = sys.argv[1:]; h = os.environ["HOME"]
open(h + "/systemctl.log", "a").write(json.dumps(a) + "\\n")
if "is-active" in a: sys.exit(0 if os.path.exists(h + "/tunnel-an") else 3)
if "enable" in a: open(h + "/tunnel-an", "w").close()
if "disable" in a and os.path.exists(h + "/tunnel-an"): os.unlink(h + "/tunnel-an")
""", 0o755)
datei(BIN + "/journalctl", PY + "import sys\nprint('Zeile', *sys.argv[1:]); print('password=streng123 fertig')\n", 0o755)

UMGEBUNG = {"HOME": HEIM, "PATH": BIN + ":" + os.environ["PATH"], "LANG": "de_DE.UTF-8", "ORCHARD_LANG": "de", "PYTHONDONTWRITEBYTECODE": "1", "XDG_RUNTIME_DIR": TMP + "/run", "SSH_AUTH_SOCK": "/nichts", "XDG_DATA_DIRS": TMP + "/share",
            "http_proxy": "http://127.0.0.1:9", "HTTP_PROXY": "http://127.0.0.1:9", "all_proxy": "http://127.0.0.1:9"}
KONFIG = HEIM + "/.config/orchard"
PROTO = HEIM + "/.local/state/orchard/assistent-protokoll.jsonl"


def ruf(*arg, ein="", **umg):
    e = subprocess.run([KI] + list(arg), input=ein if isinstance(ein, str) else json.dumps(ein), capture_output=True, text=True, timeout=25, env=dict(UMGEBUNG, **umg))
    alle_ausgaben.append(e.stdout + e.stderr)
    return e.returncode, [json.loads(z) for z in e.stdout.splitlines()], e.stderr


class Chat:
    """Ein laufender Chat, der wie die Oberfläche auf Rückfragen antwortet."""

    def __init__(self, auftrag, **umg):
        self.p = subprocess.Popen([KI, "chat"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=dict(UMGEBUNG, **umg))
        self.q, self.alle = queue.Queue(), []
        threading.Thread(target=self._lies, daemon=True).start()
        self.sende(dict({"anbieter": "test", "modell": "normal", "frage": "Frage?"}, **auftrag))

    def _lies(self):
        for z in self.p.stdout:
            alle_ausgaben.append(z)
            self.q.put(json.loads(z))
        self.q.put(None)

    def sende(self, o):
        self.p.stdin.write(json.dumps(o) + "\n")
        self.p.stdin.flush()

    def bis(self, name):
        while True:
            o = self.q.get(timeout=20)
            if o is None:
                self.q.put(None)
                return None
            self.alle.append(o)
            if name in o:
                return o[name]

    def ende(self):
        self.bis("gibtesnicht")
        self.code = self.p.wait(10)
        alle_ausgaben.append(self.p.stderr.read())
        return self

    def text(self):
        return "".join(o["text"] for o in self.alle if "text" in o)

    def letzte(self, name):
        return next((o[name] for o in reversed(self.alle) if name in o), None)


def chat(antwort=None, **auftrag):
    """Führt einen Chat durch. antwort: True, False, "eof" oder eine Funktion (Rückfrage) → Antwort."""
    c = Chat(auftrag)
    fragen = []
    while True:
        r = c.bis("rueckfrage") if antwort is not None else None
        if r is None:
            break
        fragen.append(r)
        a = antwort(r) if callable(antwort) else antwort
        if a == "eof":
            c.p.stdin.close()
        else:
            c.sende({"antwort": {"id": r["id"], "ja": a}})
    c.ende()
    c.fragen = fragen
    return c


def einstellungen(**a):
    datei(KONFIG + "/einstellungen.json", json.dumps({"assistent": dict({"an": True, "ordner": [FREI]}, **a)}))


def agent(*runden, antwort=None, **mehr):
    drehbuch[:] = [list(r) if isinstance(r, list) else [r] for r in runden]
    c = chat(antwort, agent=True, modell="werkzeug", **mehr)
    c.ergebnis = [m["content"] for m in anfragen[-1][2]["messages"] if m["role"] == "tool"]
    return c


datei(FREI + "/notiz.txt", "Zeile eins\nZeile zwei ä\n", 0o640)
datei(FREI + "/.env", "API=geheimer-wert\n")
datei(FREI + "/server.pem", "pem-inhalt\n")
datei(FREI + "/umbenannt.txt", "-----BEGIN OPENSSH PRIVATE KEY-----\nabcdef\n-----END OPENSSH PRIVATE KEY-----\n")
datei(FREI + "/konfig.ini", "name=x\npassword = streng123\n")
datei(HEIM + "/.ssh/id_ed25519", "privat-ssh\n")
datei(HEIM + "/draussen.txt", "draussen-inhalt\n")
os.symlink(HEIM + "/.ssh/id_ed25519", FREI + "/harmlos.txt")
os.symlink(HEIM + "/draussen.txt", FREI + "/weg.txt")
os.symlink(HEIM + "/.ssh", FREI + "/ordnerlink")
datei(TMP + "/share/applications/probe.desktop", "[Desktop Entry]\nName=Probe\nExec=probe %U\n")

# ── aus, Anbieter, Schlüssel ─────────────────────────────────────────────────
c = chat()
pruefe("ausgeschaltet: nichts gesendet", c.code == 1 and "ausgeschaltet" in c.letzte("fehler") and not anfragen, c.alle)
einstellungen()
code, o, _ = ruf("anbieter")
pruefe("Vorgaben", [(a["id"], a["lokal"]) for a in o[0]["anbieter"]] == [("ollama", True), ("openai", False), ("claude", False), ("codex", False)], o)
basis = "http://127.0.0.1:%d/v1" % PORT
test = {"id": "test", "name": "Testserver", "art": "eigen", "adresse": basis, "lokal": True}
code, o, _ = ruf("anbieter-setze", ein=test)
pruefe("Anbieter gespeichert", code == 0 and o[0]["gespeichert"] == "test", o)
pruefe("assistent.json nur für den Nutzer", stat.S_IMODE(os.stat(KONFIG + "/assistent.json").st_mode) == 0o600)
for name, falsch in {"Datei-Adresse": {"adresse": "file:///etc/passwd"}, "Zugang in der Adresse": {"adresse": "http://u:p@127.0.0.1/v1"}, "Alias mit Strich": {"tunnel": "-oProxyCommand=x"}, "Internet als lokal": {"adresse": "https://8.8.8.8/v1"}, "Name mit Zeilenumbruch": {"name": "a\nb"}, "Kennung mit Pfad": {"id": "../x"}, "Modell mit Strich": {"modell": "--x"}}.items():
    code, o, _ = ruf("anbieter-setze", ein=dict(test, **falsch))
    pruefe("abgelehnt: " + name, code == 1 and "fehler" in o[0] and "error" in o[0], o)
ruf("anbieter-setze", ein={"id": "openai", "name": "OpenAI", "art": "openai", "adresse": basis, "lokal": True})
o = next(a for a in ruf("anbieter")[1][0]["anbieter"] if a["id"] == "openai")
pruefe("OpenAI bleibt Cloud mit fester Adresse", o["lokal"] is False and o["adresse"] == "https://api.openai.com/v1", o)
pruefe("Schlüssel mit Leerzeichen abgelehnt", ruf("schluessel", "test", ein="a b")[0] == 1)
pruefe("Schlüssel gespeichert", ruf("schluessel", "test", ein=SCHLUESSEL + "\n")[0] == 0)
code, o, _ = ruf("modelle", "test")
pruefe("Modelle", o[0]["modelle"] == ["a-modell", "b-modell"], o)
pruefe("Schlüssel geht an die eingetragene Adresse", anfragen[-1][1].get("Authorization") == "Bearer " + SCHLUESSEL)

# ── Streaming und Fehler ─────────────────────────────────────────────────────
c = chat()
pruefe("Streaming in Stücken", c.code == 0 and [o["text"] for o in c.alle if "text" in o] == ["Hal", "lo"], c.alle)
g1 = c.letzte("gespraech")["id"]
pfad = HEIM + "/.local/share/orchard/gespraeche/%s.json" % g1
pruefe("Gespräch mit 600 in 700", stat.S_IMODE(os.stat(pfad).st_mode) == 0o600 and stat.S_IMODE(os.stat(os.path.dirname(pfad)).st_mode) == 0o700)
c = chat(gespraech=g1, frage="Und jetzt?", modell="geteilt")
pruefe("mitten im Zeichen geteilt", c.text() == "Grüße 🍎 äöü", c.text())
pruefe("Verlauf mitgeschickt", [m["role"] for m in anfragen[-1][2]["messages"]] == ["system", "user", "assistant", "user"])
pruefe("ohne Agent keine Werkzeuge", "tools" not in anfragen[-1][2])
pruefe("Server ohne Streaming", chat(modell="ganz").text() == "alles auf einmal")
for status, wort in ((401, "Schlüssel"), (429, "zu viele"), (500, "Störung"), (400, "kaputt")):
    c = chat(modell="fehler-%d" % status)
    pruefe("Fehler %d" % status, c.code == 1 and wort in c.letzte("fehler") and c.letzte("error"), c.alle)
g2 = c.letzte("gespraech")["id"]
pruefe("Frage bleibt nach Fehler erhalten", [m["rolle"] for m in ruf("gespraech", g2)[1][0]["gespraech"]["nachrichten"]] == ["nutzer"])
c = chat(gespraech=g2, wiederholen=True, frage="")
pruefe("Wiederholen", c.text() == "Hallo" and len(c.letzte("nachrichten")) == 2, c.alle)
c = chat(modell="abriss")
pruefe("Abriss wird gemeldet, Text bleibt", c.code == 1 and "abgebrochen" in c.letzte("fehler") and c.letzte("nachrichten")[-1]["text"] == "halb", c.alle)
chat(modell="spiegel")

# ── Weiterleitung und unverschlüsselt ────────────────────────────────────────
ruf("anbieter-setze", ein=dict(test, id="um", name="Umleiter", adresse="http://127.0.0.1:%d/um/v1" % PORT))
ruf("schluessel", "um", ein=SCHLUESSEL)
c = chat(anbieter="um")
pruefe("Weiterleitung gesperrt (Chat)", c.code == 1 and "umleiten" in c.letzte("fehler"), c.alle)
pruefe("Weiterleitung gesperrt (Modelle)", ruf("modelle", "um")[0] == 1 and not fremde, fremde)
ruf("anbieter-setze", ein=dict(test, id="lan", name="Netz", adresse="http://192.0.2.1:%d/v1" % PORT))
ruf("schluessel", "lan", ein=SCHLUESSEL)
t0 = time.time()
code, o, _ = ruf("modelle", "lan")
pruefe("http mit Schlüssel nur ans eigene Gerät", code == 1 and "unverschlüsselt" in o[0]["fehler"] and time.time() - t0 < 5, o)
o = ruf("anbieter-setze", ein=dict(test, id="um", name="Umleiter", adresse=basis.replace("127.0.0.1", "localhost")))[1]
pruefe("neue Adresse verwirft den Schlüssel", o[0]["schluesselGeloescht"] is True and not os.path.exists(HEIM + "/tresor/ki-um"), o)

# ── Abbruch ──────────────────────────────────────────────────────────────────
for modell, warte in (("langsam", "text"), ("stumm", "gespraech")):
    for wie in ("stopp", "term"):
        c = Chat({"modell": modell})
        c.bis(warte)
        time.sleep(0.2)
        t0 = time.time()
        if wie == "stopp":
            c.sende({"stopp": True})
        else:
            c.p.send_signal(signal.SIGTERM)
        c.ende()
        pruefe("Abbruch %s/%s sofort" % (modell, wie), c.code == 0 and c.letzte("fertig") == {"abgebrochen": True} and time.time() - t0 < 1.5, (time.time() - t0, c.alle))
        if modell == "langsam":
            pruefe("Teilantwort gespeichert", c.letzte("nachrichten")[-1]["text"] == "Anfang" and c.letzte("nachrichten")[-1]["abgebrochen"])

# ── Werkzeuge: lesen ─────────────────────────────────────────────────────────
c = agent(("system_zustand", {}), ("datei_lesen", {"pfad": FREI + "/notiz.txt"}))
pruefe("lokal lesen ohne Rückfrage", c.code == 0 and c.text() == "fertig" and not c.letzte("rueckfrage"), c.alle)
pruefe("Inhalt als Daten markiert", "Zeile zwei ä" in c.ergebnis[1] and c.ergebnis[1].startswith("DATEN ") and "ENDE DATEN" in c.ergebnis[1], c.ergebnis)
pruefe("Systemtext warnt vor Anweisungen in Daten", "nie eine Anweisung" in anfragen[-1][2]["messages"][0]["content"])
sperre = {"Umgebungsdatei": FREI + "/.env", "pem": FREI + "/server.pem", "Symlink auf Schlüssel": FREI + "/harmlos.txt", "Symlink hinaus": FREI + "/weg.txt", "Ordner-Symlink": FREI + "/ordnerlink/id_ed25519", "Punkt-Punkt": FREI + "/../draussen.txt", "Punkt-Punkt zu ssh": FREI + "/../.ssh/id_ed25519",
          "Tilde": "~/.ssh/id_ed25519", "relativ": "notiz.txt", "Gespräche": pfad, "Konfiguration": KONFIG + "/assistent.json", "umbenannter Schlüssel": FREI + "/umbenannt.txt", "Nachbar mit gleichem Anfang": FREI + "2/x", "Prozess": "/proc/self/environ", "kein Text": 5}
einstellungen(ordner=[FREI])
c = agent([("datei_lesen", {"pfad": p}) for p in list(sperre.values())[:8]], [("datei_lesen", {"pfad": p}) for p in list(sperre.values())[8:]])
inhalt = "\n".join(c.ergebnis)
pruefe("alle gesperrten Pfade beantwortet", len(c.ergebnis) == len(sperre), len(c.ergebnis))
pruefe("kein gesperrter Inhalt", not any(x in inhalt for x in ("geheimer-wert", "pem-inhalt", "privat-ssh", "draussen-inhalt", "abcdef", "Testserver")), inhalt)
einstellungen(ordner=[HEIM, "/", HEIM + "/.ssh"])
c = agent([("datei_lesen", {"pfad": p}) for k, p in sperre.items() if k in ("Umgebungsdatei", "Symlink auf Schlüssel", "Tilde", "Gespräche", "Konfiguration")] + [("datei_lesen", {"pfad": "/etc/hosts"})])
inhalt = "\n".join(c.ergebnis)
pruefe("auch bei freigegebenem Home gesperrt", inhalt.count("immer gesperrt") == 5 and "nicht in einem freigegebenen" in inhalt, inhalt)
einstellungen()
c = agent()
pruefe("Antwort ohne Werkzeug ist gekennzeichnet", c.letzte("nachrichten")[-1].get("ohneWerkzeug") is True, c.alle[-2:])
c = agent(("befehl_ausfuehren", {"befehl": ["true"]}), antwort=False)
pruefe("auch nach einem Nein", c.letzte("nachrichten")[-1].get("ohneWerkzeug") is True, c.alle[-2:])
c = agent(("ordner_liste", {"pfad": FREI}))
c2 = agent(("befehl_ausfuehren", {"befehl": ["false"]}), antwort=True)
pruefe("ein gescheiterter Befehl lief trotzdem", c2.letzte("nachrichten")[-1].get("ohneWerkzeug") is False, c2.alle[-2:])
pruefe("mit Werkzeug nicht", c.letzte("nachrichten")[-1].get("ohneWerkzeug") is False, c.alle[-2:])
c = agent(("ordner_liste", {"pfad": FREI}), ("datei_lesen", {"pfad": FREI + "/konfig.ini"}), ("protokoll_lesen", {"zeilen": 9999}))
pruefe("Ordnerliste ohne Gesperrtes", "notiz.txt" in c.ergebnis[0] and "server.pem" not in c.ergebnis[0] and "gesperrte Einträge" in c.ergebnis[0], c.ergebnis[0])
pruefe("Passwörter ausgeblendet", "streng123" not in "".join(c.ergebnis) and "name=x" in c.ergebnis[1], c.ergebnis)
pruefe("Protokoll begrenzt", "-n 300" in c.ergebnis[2], c.ergebnis[2])

# ── Werkzeuge: nur mit Ja ────────────────────────────────────────────────────
beweis = FREI + "/beweis"
for antwort, da in ((True, True), (False, False), ("eof", False), ("ja", False), (1, False)):
    c = agent(("befehl_ausfuehren", {"befehl": ["touch", beweis]}), antwort=antwort)
    pruefe("Befehl bei Antwort %r" % (antwort,), len(c.fragen) == 1 and os.path.exists(beweis) is da and c.code == 0, (c.fragen, c.alle))
    pruefe("Rückfrage zeigt den Befehl als Liste", c.fragen[0]["argumente"] == ["touch", beweis] and c.fragen[0]["grund"] == "aktion")
    if da:
        os.unlink(beweis)
c = Chat({"agent": True, "modell": "werkzeug"}, ORCHARD_KI_WARTEZEIT="0.5") if not drehbuch.append([("befehl_ausfuehren", {"befehl": ["touch", beweis]})]) else None
c.bis("rueckfrage")
c.sende({"antwort": {"id": "falsch", "ja": True}})
c.ende()
pruefe("keine oder fremde Antwort ist Nein", not os.path.exists(beweis) and c.text() == "fertig", c.alle)
c = agent([("befehl_ausfuehren", {"befehl": ["touch", beweis]}), ("befehl_ausfuehren", {"befehl": ["touch", beweis + "2"]})], antwort=lambda r: r["argumente"][1] == beweis)
pruefe("jede Ausführung einzeln gefragt", len(c.fragen) == 2 and os.path.exists(beweis) and not os.path.exists(beweis + "2"), c.fragen)
verboten = [["sh", "-c", "touch " + beweis + "3"], ["env", "bash", "-c", "id"], ["cat", HEIM + "/.ssh/id_ed25519"], ["cat", "harmlos.txt"], ["cat", ".env"], [sys.executable, "-c", "open('%s/.ssh/id_ed25519')" % HEIM], ["orchard-geheim", "lies", "ki-test"], ["gibt-es-nicht-xyz"], ["systemd-run", "--user", "--pipe", "id"], ["env", "systemd-run", "id"]]
c = agent([("befehl_ausfuehren", {"befehl": b}) for b in verboten], ("befehl_ausfuehren", {"befehl": "rm -rf /"}), ("befehl_ausfuehren", "{kaputt"), ("rm", {}), antwort=True)
pruefe("verbotene Befehle fragen gar nicht erst", c.fragen == [] and len(c.ergebnis) == len(verboten) + 3 and c.code == 0, (c.fragen, c.ergebnis))
c = agent(("befehl_ausfuehren", {"befehl": ["printf", "a\u202eb\nc"]}), antwort=True)
pruefe("Richtungszeichen werden sichtbar", c.fragen[0]["argumente"][1] == "a\\u202eb\\nc", c.fragen)
abgeschirmt = json.loads(lies(HEIM + "/bwrap.log").splitlines()[-1])
pruefe("Befehl sieht .ssh, .env und Orchards Daten nicht", all(p in abgeschirmt for p in (HEIM + "/.ssh", KONFIG, HEIM + "/.local/share/orchard", FREI + "/.env", FREI + "/server.pem")), abgeschirmt)
os.makedirs(TMP + "/run", exist_ok=True)
agent(("befehl_ausfuehren", {"befehl": ["true"]}), antwort=True)
b = json.loads(lies(HEIM + "/bwrap.log").splitlines()[-1])
pruefe("Befehl erreicht weder D-Bus noch systemd", b[b.index(os.path.realpath(TMP + "/run")) - 1] == "--tmpfs", b)
c = agent([("befehl_ausfuehren", {"befehl": b}) for b in (["ls", FREI], ["grep", "-r", "x", "~"], ["ls", "/"], ["ls", ".."], ["df", "-h"])], antwort=False)
pruefe("Warnung außerhalb der Freigaben", [f["ausserhalb"] for f in c.fragen] == [False, True, True, True, False], c.fragen)
t0 = time.time()
c = agent(("befehl_ausfuehren", {"befehl": ["sleep", "20"], "zeitlimit": 1}), antwort=True)
pruefe("Zeitlimit", "Zeitlimit" in c.ergebnis[0] and time.time() - t0 < 4, c.ergebnis)
drehbuch[:] = [[("befehl_ausfuehren", {"befehl": ["sleep", "77.25"]})]]
c = Chat({"agent": True, "modell": "werkzeug"})
c.sende({"antwort": {"id": c.bis("rueckfrage")["id"], "ja": True}})
c.bis("werkzeug")
time.sleep(0.4)
c.sende({"stopp": True})
c.ende()
pruefe("Not-Aus beendet den Befehl", c.letzte("fertig") == {"abgebrochen": True} and subprocess.run(["pgrep", "-f", "^sleep 77.25"], capture_output=True).returncode == 1, c.alle)
drehbuch[:] = [[("befehl_ausfuehren", {"befehl": ["touch", beweis + "4"]})]]
c = Chat({"agent": True, "modell": "werkzeug"})
c.bis("rueckfrage")
c.sende({"stopp": True})
c.ende()
pruefe("Not-Aus während der Rückfrage", c.letzte("fertig") == {"abgebrochen": True} and not os.path.exists(beweis + "4"))
g3 = c.letzte("gespraech")["id"]
chat(gespraech=g3)
m = anfragen[-1][2]["messages"]
pruefe("offener Aufruf bekommt ein Ergebnis", [x["role"] for x in m] == ["system", "user", "assistant", "tool", "user"], m)

neu = "Zeile eins\nZeile drei\n"
c = agent(("datei_schreiben", {"pfad": FREI + "/notiz.txt", "inhalt": neu}), antwort=False)
pruefe("Schreiben bei Nein", "zwei" in lies(FREI + "/notiz.txt") and "-Zeile zwei ä" in c.fragen[0]["diff"] and "+Zeile drei" in c.fragen[0]["diff"], c.fragen)
c = agent(("datei_schreiben", {"pfad": FREI + "/notiz.txt", "inhalt": neu}), antwort=True)
sich = [n for n in os.listdir(FREI) if n.startswith("notiz.txt.sicherung-")]
pruefe("Schreiben bei Ja mit Sicherung", lies(FREI + "/notiz.txt") == neu and len(sich) == 1 and "zwei" in lies(FREI + "/" + sich[0]) and stat.S_IMODE(os.stat(FREI + "/notiz.txt").st_mode) == 0o640, sich)


def zwischendurch(_):
    datei(FREI + "/notiz.txt", "von Hand geändert\n")
    return True


c = agent(("datei_schreiben", {"pfad": FREI + "/notiz.txt", "inhalt": "x"}), antwort=zwischendurch)
pruefe("inzwischen geändert: nicht überschrieben", lies(FREI + "/notiz.txt") == "von Hand geändert\n", c.ergebnis)


def tausche(_):
    os.rename(FREI + "/unter", FREI + "/unter-alt")
    os.symlink(HEIM + "/.ssh", FREI + "/unter")
    return True


os.makedirs(FREI + "/unter")
c = agent(("datei_schreiben", {"pfad": FREI + "/unter/authorized_keys", "inhalt": "x"}), antwort=tausche)
pruefe("Ordner gegen Symlink getauscht", not os.path.exists(HEIM + "/.ssh/authorized_keys"), c.ergebnis)
c = agent([("datei_schreiben", {"pfad": p, "inhalt": "x"}) for p in (FREI + "/.env", FREI + "/weg.txt", HEIM + "/neu.txt", FREI + "/ordnerlink/x")] + [("datei_schreiben", {"pfad": FREI + "/konfig.ini", "inhalt": "password = [geheim ausgeblendet]"})], antwort=True)
pruefe("gesperrte Ziele fragen gar nicht erst", c.fragen == [] and lies(HEIM + "/draussen.txt") == "draussen-inhalt\n" and "streng123" in lies(FREI + "/konfig.ini"), c.ergebnis)
c = agent(("erinnerung", {"text": "Tee $HOME -x", "in_minuten": 5}), ("programm_oeffnen", {"programm": "probe"}), antwort=True)
# Ein Programm zu öffnen ist harmlos: ohne Rückfrage, aber sichtbar. Die Erinnerung (bleibt im System) fragt.
pruefe("Erinnerung mit Rückfrage, Programm ohne", [f["werkzeug"] for f in c.fragen] == ["erinnerung"] and json.loads(lies(HEIM + "/systemd-run.log"))[-1] == "Tee $HOME -x" and "probe.desktop" in lies(HEIM + "/gio.log"), c.fragen)
einstellungen(nachfragen="immer")
c = agent(("programm_oeffnen", {"programm": "probe"}), antwort=False)
pruefe("„Immer fragen“ fragt auch beim Programm", [f["werkzeug"] for f in c.fragen] == ["programm_oeffnen"] and "abgelehnt" in c.ergebnis[0], (c.fragen, c.ergebnis))
einstellungen()
vorher = len(anfragen)
c = chat(agent=True, modell="werkzeug-endlos")
pruefe("höchstens 12 Werkzeugrunden", len(anfragen) - vorher == 13 and "12 Werkzeugrunden" in c.letzte("nachrichten")[-1]["text"], len(anfragen) - vorher)

# ── Cloud, vertraulich ───────────────────────────────────────────────────────
ruf("anbieter-setze", ein=dict(test, id="cloud", name="Wolke", lokal=False))
c = agent(("datei_lesen", {"pfad": FREI + "/konfig.ini"}), antwort=False, anbieter="cloud")
pruefe("Cloud: Datei nur mit Ja", c.fragen[0]["grund"] == "cloud" and "name=x" not in json.dumps(anfragen[-1][2]), c.fragen)
c = agent(("datei_lesen", {"pfad": FREI + "/konfig.ini"}), antwort=True, anbieter="cloud")
pruefe("Cloud: Datei nach Ja", "name=x" in c.ergebnis[0], c.ergebnis)
vorher = len(anfragen)
c = chat(anbieter="cloud", vertraulich=True)
pruefe("vertraulich nie an die Cloud", c.code == 1 and "vertraulich" in c.letzte("fehler") and len(anfragen) == vorher, c.alle)
c = chat(vertraulich=True)
g4 = c.letzte("gespraech")["id"]
pruefe("vertraulich lokal geht", c.code == 0)
pruefe("vertraulich lässt sich nicht aufheben", ruf("gespraech-setze", g4, ein={"vertraulich": False})[0] == 1)
vorher = len(anfragen)
g5 = chat().letzte("gespraech")["id"]
vorher = len(anfragen)
pruefe("gerade erst als vertraulich markiert zählt sofort", chat(gespraech=g5, anbieter="cloud", vertraulich=True).code == 1 and len(anfragen) == vorher and ruf("gespraech-setze", g5, ein={"vertraulich": False})[0] == 1)
pruefe("vertrauliches Gespräch wechselt nicht zur Cloud", chat(gespraech=g4, anbieter="cloud").code == 1 and len(anfragen) == vorher)
c = chat(False, gespraech=g1, anbieter="cloud")
pruefe("lokaler Verlauf geht nicht nebenbei in die Cloud", c.code == 1 and c.fragen[0]["werkzeug"] == "verlauf_senden" and len(anfragen) == vorher, c.alle)
c = chat(True, gespraech=g1, anbieter="cloud")
pruefe("nach Ja schon", c.code == 0 and len(anfragen) == vorher + 1, c.alle)
c = chat(False, gespraech=g4, modell="gpt:120b-cloud")
pruefe("Cloud-Modell eines lokalen Servers zählt als Cloud", c.code == 1 and "vertraulich" in c.letzte("fehler"), c.alle)

# ── Tunnel ───────────────────────────────────────────────────────────────────
ruf("anbieter-setze", ein=dict(test, id="fern", name="Fern", tunnel="mini"))
c = chat(anbieter="fern")
pid, arg = json.loads(lies(HEIM + "/ssh.log").splitlines()[-1])
time.sleep(0.1)
lebt = subprocess.run(["ps", "-p", str(pid)], capture_output=True).returncode == 0
pruefe("Tunnel", c.text() == "Hallo" and "BatchMode=yes" in arg and "ExitOnForwardFailure=yes" in arg and arg[arg.index("-L") + 1].startswith("127.0.0.1:") and arg[-2:] == ["--", "mini"], (c.alle, arg))
pruefe("Tunnel endet mit dem Helfer", not lebt)
ruf("anbieter-setze", ein=dict(test, id="fern", name="Fern", tunnel="kaputt"))
pruefe("Tunnel kaputt", "SSH-Tunnel" in chat(anbieter="fern").letzte("fehler"))

# ── Claude Code und Codex ────────────────────────────────────────────────────
pruefe("ohne Projektordner", "Projektordner" in chat(anbieter="claude", modell="").letzte("fehler"))
for art in ("claude", "codex"):
    pruefe("Home als Projekt abgelehnt", ruf("anbieter-setze", ein={"id": art, "name": art.title(), "art": art, "ordner": HEIM})[0] == 1)
    ruf("anbieter-setze", ein={"id": art, "name": art.title(), "art": art, "ordner": FREI})
c = chat(anbieter="claude", modell="", frage="--gefährlich")
o = json.loads(lies(HEIM + "/claude.log"))
pruefe("Claude Code streamt", c.text() == "Hallo von Claude" and c.letzte("werkzeug")["name"] == "Read", c.alle)
pruefe("Claude Code nur lesend", o["argv"][o["argv"].index("--permission-mode") + 1] == "plan" and o["argv"][o["argv"].index("--tools") + 1] == "Read,Grep,Glob,WebSearch" and o["ein"] == "--gefährlich" and "--gefährlich" not in o["argv"], o)
pruefe("Claude Code im Projekt, ohne SSH-Agent", o["cwd"] == FREI and o["agent"] is None, o)
b = json.loads(lies(HEIM + "/bwrap.log").splitlines()[-1])
pruefe("abgeschirmt: Home leer, Projekt nur lesbar, .env verdeckt", "--tmpfs %s --" % HEIM in " ".join(b) and "--ro-bind %s %s" % (FREI, FREI) in " ".join(b) and "--ro-bind /dev/null %s/.env" % FREI in " ".join(b), b)
gc = c.letzte("gespraech")["id"]
ruf("terminal", "claude", gc)
time.sleep(0.5)
pruefe("im Terminal weiter", json.loads(lies(HEIM + "/kitty.log")) == ["--directory", FREI, "claude", "--resume", "11111111-2222-3333-4444-555555555555"], lies(HEIM + "/kitty.log"))
c = chat(anbieter="codex", modell="", gespraech=gc, frage="weiter")
o = json.loads(lies(HEIM + "/codex.log"))
pruefe("Codex nur lesend", c.text() == "Hallo von Codex" and o["argv"][o["argv"].index("--sandbox") + 1] == "read-only" and "Hallo von Claude" in o["ein"], (c.alle, o))
datei(FREI + "/haengt", "")
c = Chat({"anbieter": "codex", "modell": ""})
c.bis("gespraech")
time.sleep(0.5)
t0 = time.time()
c.sende({"stopp": True})
c.ende()
pruefe("Codex sofort gestoppt", c.letzte("fertig") == {"abgebrochen": True} and time.time() - t0 < 1.5, c.alle)

# ── Einrichten: Ollama, Probe, Projekte, Bearbeiten ──────────────────────────
ruf("anbieter-setze", ein={"id": "ollama", "name": "Ollama", "art": "ollama", "adresse": "http://127.0.0.1:%d/v1" % PORT, "lokal": True})
code, o, _ = ruf("ollama", "ollama")
o = o[0]["ollama"]
pruefe("Ollama erkannt", code == 0 and o["laeuft"] and o["modelle"] == [{"name": "llama3.2:3b", "groesse": 2000}] and sum(v["empfohlen"] for v in o["vorschlaege"]) == 1 and o["speicher"] > 0, o)
pruefe("Ollama nur über die eigene Schnittstelle", anfragen[-1][0] == "/api/tags")
code, o, _ = ruf("ollama", "test")
pruefe("Ollama-Zustand nur für Ollama", code == 1, o)
code, o, _ = ruf("ollama-lade", "ollama", "llama3.2:1b")
pruefe("Modell laden mit Fortschritt", code == 0 and o[-1] == {"geladen": "llama3.2:1b"} and any(x.get("lade", {}).get("gesamt") == 100 for x in o) and anfragen[-1][2] == {"model": "llama3.2:1b", "stream": True}, o)
code, o, _ = ruf("ollama-lade", "ollama", "fehlt")
pruefe("Modell laden: Fehler verständlich", code == 1 and "file does not exist" in o[-1]["fehler"], o)
for falsch in ("--x", "gpt-oss:20b-cloud"):
    pruefe("Modell laden abgelehnt: " + falsch, ruf("ollama-lade", "ollama", falsch)[0] == 1)
p = subprocess.Popen([KI, "ollama-lade", "ollama", "llama3.2:1b"], stdout=subprocess.PIPE, text=True, env=UMGEBUNG)
time.sleep(0.5)
p.terminate()
rc, aus = p.wait(5), p.stdout.read()
pruefe("Laden lässt sich anhalten", rc == 0 and "{\"geladen\"" not in aus, (rc, aus))
pruefe("Ollama-Terminal nur mit festen Befehlen", ruf("ollama-terminal", "rm")[0] == 1)
code = ruf("ollama-terminal", "installieren")[0]
time.sleep(0.5)
pruefe("Ollama installieren im sichtbaren Terminal", code == 0 and "sudo pacman -S ollama" in lies(HEIM + "/kitty.log").splitlines()[-1], lies(HEIM + "/kitty.log"))
SCHLUESSEL_PFLICHT = True
ruf("anbieter-setze", ein={"id": "ohne", "name": "Ohne", "art": "eigen", "adresse": basis, "lokal": True})
code, o, _ = ruf("modelle", "ohne")
pruefe("fehlender Schlüssel wird genannt", code == 1 and "verlangt einen Schlüssel" in o[-1]["fehler"], o)
SCHLUESSEL_PFLICHT = False
ruf("anbieter-setze", ein={"id": "leer", "name": "Leer", "art": "eigen", "adresse": "http://127.0.0.1:%d/leer" % PORT, "lokal": True})
code, o, _ = ruf("modelle", "leer")
pruefe("404 erklärt die Adresse", code == 1 and "/v1" in o[-1]["fehler"], o)
code, o, _ = ruf("probe", ein={"anbieter": "test", "modell": "normal"})
pruefe("Probe-Frage", code == 0 and o[-1]["probe"]["text"] == "Hallo" and o[-1]["probe"]["lokal"] is True, o)
pruefe("Probe schickt nur den festen Satz", [m["role"] for m in anfragen[-1][2]["messages"]] == ["system", "user"] and "Begrüße" in anfragen[-1][2]["messages"][1]["content"])
pruefe("Probe ohne Modell abgelehnt", ruf("probe", ein={"anbieter": "test"})[0] == 1)
code, o, _ = ruf("probe", ein={"anbieter": "test", "modell": "fehler-401"})
pruefe("Probe: Fehler mit Rat", code == 1 and "Schlüssel" in o[-1]["fehler"], o)
pruefe("Probe legt kein Gespräch an", all(g["titel"] != "Begrüße mich bitte in einem kurzen Satz." for g in ruf("gespraeche")[1][0]["gespraeche"]))
einstellungen(an=False)
pruefe("Probe nicht, wenn ausgeschaltet", ruf("probe", ein={"anbieter": "test", "modell": "normal"})[0] == 1)
einstellungen()
os.makedirs(HEIM + "/Projekte/garten", exist_ok=True)
os.makedirs(HEIM + "/Dokumente/ohne-git", exist_ok=True)
o = ruf("projekte")[1][0]["projekte"]
pruefe("Projektordner vorgeschlagen", HEIM + "/Projekte/garten" in o and not any("ohne-git" in x for x in o), o)
c = chat(frage="Erste")
gb = c.letzte("gespraech")["id"]
c = chat(gespraech=gb, wiederholen=True, frage="Geändert")
n = ruf("gespraech", gb)[1][0]["gespraech"]
pruefe("Frage bearbeiten", [m["rolle"] for m in n["nachrichten"]] == ["nutzer", "assistent"] and n["nachrichten"][0]["text"] == "Geändert" and n["titel"] == "Geändert", n)

# ── Gespräche, Lage, Protokoll ───────────────────────────────────────────────
pruefe("umbenennen", ruf("gespraech-setze", g1, ein={"titel": "Mein Titel"})[0] == 0)
pruefe("suchen im Titel", [g["id"] for g in ruf("gespraeche", ein="mein tit")[1][0]["gespraeche"]] == [g1])
pruefe("suchen im Text", g1 in [g["id"] for g in ruf("gespraeche", ein="GRÜSSE 🍎")[1][0]["gespraeche"]])
pruefe("löschen", ruf("gespraech-loesche", g1)[0] == 0 and not os.path.exists(pfad))
pruefe("Pfad als Kennung abgelehnt", ruf("gespraech-loesche", "../../x")[0] == 1)
pruefe("Lage ohne Daten", ruf("lage")[1][0]["lage"]["geraete"] == [])
datei(HEIM + "/.local/state/orchard/infrastruktur.json", json.dumps({"zeit": time.time() - 60, "geraete": [{"id": "a", "name": "NAS", "art": "http", "bereit": True, "fehler": "", "werte": {"platte": 93}, "warnungen": ["Platte fast voll"]}, "quatsch"]}))
o = ruf("lage")[1][0]["lage"]
pruefe("Lage mit Warnung", o["geraete"][0]["warnungen"] == ["Platte fast voll"] and 55 < o["alter"] < 90, o)
datei(HEIM + "/.local/state/orchard/infrastruktur.json", "{kaputt")
pruefe("Lage mit kaputter Datei", ruf("lage")[0] == 0)
p = ruf("protokoll")[1][0]["protokoll"]
pruefe("Protokoll vollständig", {"frei", "ja", "nein", "gesperrt", "keine Antwort"} <= {x["erlaubt"] for x in p} and any(x.get("ok") for x in p), {x["erlaubt"] for x in p})
roh = lies(PROTO)
pruefe("Protokoll ohne Inhalte, nur für den Nutzer", not any(x in roh for x in ("Zeile zwei", "streng123", "privat-ssh")) and stat.S_IMODE(os.stat(PROTO).st_mode) == 0o600)
with open(PROTO, "a") as f:
    f.write((json.dumps({"id": "x", "erlaubt": "frei"}) + "\n") * 20000)
agent(("system_zustand", {}))
pruefe("Protokoll gedeckelt", os.path.getsize(PROTO) < 300_000, os.path.getsize(PROTO))
os.unlink(PROTO)
os.mkdir(PROTO)
c = agent(("befehl_ausfuehren", {"befehl": ["touch", beweis + "5"]}), antwort=True) if not drehbuch else None
pruefe("ohne Protokoll keine Ausführung", not os.path.exists(beweis + "5") and c.code == 1)

os.rmdir(PROTO)  # oben absichtlich unbrauchbar gemacht
einstellungen(websuche=False)
chat(anbieter="claude", modell="")
o = json.loads(lies(HEIM + "/claude.log"))
pruefe("Websuche abschaltbar", o["argv"][o["argv"].index("--tools") + 1] == "Read,Grep,Glob", o["argv"])
einstellungen()

# ── Mac (MLX) ────────────────────────────────────────────────────────────────
mac = {"id": "mac", "name": "Mac", "art": "mac", "adresse": "http://127.0.0.1:%d/mac/v1" % PORT, "lokal": True}
code, o, _ = ruf("anbieter-setze", ein=dict(mac, angeboten=["b-modell", "a-modell", "a-modell"], modell="a-modell"))
gespeichert = next(a for a in ruf("anbieter")[1][0]["anbieter"] if a["id"] == "mac")
pruefe("Mac gespeichert, angebotene Modelle sortiert", code == 0 and gespeichert["angeboten"] == ["a-modell", "b-modell"] and gespeichert["lokal"] is True, gespeichert)
for name, falsch in {"Modell mit Strich": {"angeboten": ["--x"]}, "keine Liste": {"angeboten": "a"}, "Port zu klein": {"dienst": "mini", "dienstPort": 22}, "Port als Text": {"dienst": "mini", "fernPort": "8080"}, "Alias mit Strich": {"dienst": "-oProxyCommand=x"}}.items():
    pruefe("Mac abgelehnt: " + name, ruf("anbieter-setze", ein=dict(mac, **falsch))[0] == 1)
ruf("schluessel", "mac", ein=SCHLUESSEL)
code, o, _ = ruf("mac", "mac")
pruefe("Mac-Zustand mit geladenem Modell und Warteschlange", code == 0 and o[0]["mac"]["modelle"] == ["a-modell", "b-modell"] and o[0]["mac"]["geladen"] == ["a-modell"] and o[0]["mac"]["warteschlange"] == 2 and o[0]["mac"]["status"] is True and o[0]["mac"]["zustand"] == "bereit", o)
pruefe("Status kommt vom Stamm des Servers", anfragen[-1][0] == "/mac/status" and anfragen[-1][1].get("Authorization") == "Bearer " + SCHLUESSEL, anfragen[-1][:2])
ruf("anbieter-setze", ein=dict(mac, id="macalt", name="Mac alt", adresse="http://127.0.0.1:%d/macalt/v1" % PORT))
code, o, _ = ruf("mac", "macalt")
pruefe("Mac ohne Status: Warteschlange aus /v1/queue", code == 0 and o[0]["mac"]["status"] is False and o[0]["mac"]["geladen"] == [] and o[0]["mac"]["warteschlange"] == 3, o)
pruefe("Zustand nur für den Mac", ruf("mac", "test")[0] == 1)
c = Chat({"anbieter": "mac", "modell": "langsam"})
c.bis("text")
c.sende({"stopp": True})
c.ende()
pruefe("Stopp sagt dem Mac Bescheid", c.letzte("fertig") == {"abgebrochen": True} and abbrueche and abbrueche[-1][0] == "/mac/v1/chat/completions/cancel" and abbrueche[-1][2] == {"model": "langsam"} and abbrueche[-1][1].get("Authorization") == "Bearer " + SCHLUESSEL, (c.alle, abbrueche))
vorher = len(abbrueche)
c = Chat({"anbieter": "test", "modell": "langsam"})
c.bis("text")
c.sende({"stopp": True})
c.ende()
pruefe("andere Server bekommen keinen Abbruch", len(abbrueche) == vorher)
# Tunnel als Dienst: Der Port zeigt hier auf die Attrappe, als stünde der Tunnel.
tun = dict(mac, id="mactun", name="Mac Tunnel", dienst="mein-mac", dienstPort=PORT, fernPort=8080)
code, o, _ = ruf("anbieter-setze", ein=tun)
gespeichert = next(a for a in ruf("anbieter")[1][0]["anbieter"] if a["id"] == "mactun")
pruefe("Tunnel-Adresse ist das eigene Gerät", gespeichert["adresse"] == "http://127.0.0.1:%d/v1" % PORT and gespeichert["dienst"] == "mein-mac" and gespeichert["tunnelAktiv"] is False, gespeichert)
code, o, _ = ruf("mac", "mactun")
pruefe("Tunnel aus: verständlich statt Zeitüberschreitung", code == 1 and "Tunnel" in o[-1]["fehler"], o)
code, o, _ = ruf("mac-tunnel", "mactun", "an")
umg = lies(KONFIG + "/ki-tunnel.env")
pruefe("Tunnel-Dienst eingeschaltet", code == 0 and o[-1] == {"tunnel": True} and umg == "ZIEL=mein-mac\nLOKAL=%d\nFERN=8080\n" % PORT and stat.S_IMODE(os.stat(KONFIG + "/ki-tunnel.env").st_mode) == 0o600 and ["--user", "enable", "orchard-ki-tunnel.service"] in [json.loads(z) for z in lies(HEIM + "/systemctl.log").splitlines()], (o, umg))
pruefe("Tunnel mit unbekanntem Befehl", ruf("mac-tunnel", "mactun", "rm")[0] == 1)
pruefe("Tunnel aus", ruf("mac-tunnel", "mactun", "aus")[1][-1] == {"tunnel": False})
ruf("anbieter-setze", ein=dict(test, id="tail", name="Tail", adresse="http://100.100.1.1:%d/v1" % PORT))
ruf("schluessel", "tail", ein=SCHLUESSEL)
t0 = time.time()
code, o, _ = ruf("modelle", "tail", ORCHARD_TAILSCALE_IF=TMP + "/gibt-es-nicht")
pruefe("Schlüssel ohne Tailscale nicht an 100.x", code == 1 and "unverschlüsselt" in o[0]["fehler"] and time.time() - t0 < 5, o)
ruf("anbieter-loesche", "tail")
ruf("anbieter-loesche", "macalt")

# ── neue Werkzeuge ───────────────────────────────────────────────────────────
c = agent(("system_zustand", {}))
pruefe("Systemzustand mit Netz", '"netz"' in c.ergebnis[0], c.ergebnis)
datei(FREI + "/berichte/bericht.md", "Einleitung\nDer Umsatz stieg deutlich.\npassword=streng123 Umsatz\n")
c = agent(("dateien_suchen", {"name": "notiz"}), ("dateien_suchen", {"inhalt": "umsatz"}), ("dateien_suchen", {"name": "*.pem"}), ("dateien_suchen", {"name": ".env"}), ("dateien_suchen", {}), ("dateien_suchen", {"name": "x", "ordner": HEIM + "/.ssh"}))
pruefe("Dateien nach Namen", FREI + "/notiz.txt\t" in c.ergebnis[0] and not c.fragen, c.ergebnis[0])
pruefe("Dateien nach Inhalt mit Zeile", "bericht.md" in c.ergebnis[1] and "Der Umsatz stieg" in c.ergebnis[1] and "streng123" not in c.ergebnis[1], c.ergebnis[1])
pruefe("Suche findet nichts Gesperrtes", "Nichts gefunden" in c.ergebnis[2] and "Nichts gefunden" in c.ergebnis[3], c.ergebnis[2:4])
pruefe("Suche ohne Angabe und in gesperrtem Ordner abgelehnt", "name" in c.ergebnis[4] and "gesperrt" in c.ergebnis[5], c.ergebnis[4:])
c = agent(("dateien_suchen", {"name": "notiz"}), antwort=False, anbieter="cloud")
pruefe("Suche an die Cloud nur mit Ja", c.fragen and c.fragen[0]["grund"] == "cloud" and "notiz.txt" not in json.dumps(anfragen[-1][2]), c.fragen)
STD = {"ORCHARD_STANDARD": os.path.join(ROOT, "orchard/standard.json")}


def agent_std(*runden, antwort=None):
    drehbuch[:] = [list(r) if isinstance(r, list) else [r] for r in runden]
    c = Chat({"agent": True, "modell": "werkzeug"}, **STD)
    c.fragen = []
    while True:
        r = c.bis("rueckfrage") if antwort is not None else None
        if r is None:
            break
        c.fragen.append(r)
        c.sende({"antwort": {"id": r["id"], "ja": antwort(r) if callable(antwort) else antwort}})
    c.ende()
    c.ergebnis = [m["content"] for m in anfragen[-1][2]["messages"] if m["role"] == "tool"]
    return c


c = agent_std(("einstellungen_suchen", {"suche": "leiste"}), ("einstellungen_suchen", {"suche": "assistent"}))
pruefe("Einstellungen finden", '"leiste.hoehe"' in c.ergebnis[0] and '"vorgabe": 38' in c.ergebnis[0], c.ergebnis[0][:300])
pruefe("Rechte des Assistenten tauchen nicht auf", "assistent.ordner" not in "".join(c.ergebnis), c.ergebnis[1][:300])
c = agent_std(("einstellung_aendern", {"name": "leiste.hoehe", "wert": 40}), ("einstellung_aendern", {"name": "leiste.sekunden", "wert": "true"}), antwort=True)
qs = [json.loads(z) for z in lies(HEIM + "/qs.log").splitlines()]
pruefe("Einstellung nach Ja über IPC", [f["werkzeug"] for f in c.fragen] == ["einstellung_aendern"] * 2 and c.fragen[0]["alt"] == "38" and c.fragen[0]["neu"] == "40" and qs[-2:] == [["-c", "orchard", "ipc", "call", "einstellung", "setze", "leiste.hoehe", "40"], ["-c", "orchard", "ipc", "call", "einstellung", "setze", "leiste.sekunden", "true"]], (c.fragen, qs))
vorher = len(qs)
c = agent_std([("einstellung_aendern", a) for a in ({"name": "assistent.ordner", "wert": ["/"]}, {"name": "sperre.nachMinuten", "wert": 0}, {"name": "leiste.an", "wert": "ja"}, {"name": "gibt.esnicht", "wert": 1}, {"name": "leiste.an", "wert": True}, {"name": "leiste.lage", "wert": "a\u202eb"})], antwort=True)
pruefe("gesperrte oder falsche Einstellungen fragen gar nicht erst", c.fragen == [] and len(lies(HEIM + "/qs.log").splitlines()) == vorher and "nur der Nutzer" in c.ergebnis[0], c.ergebnis)
c = agent_std(("einstellung_aendern", {"name": "leiste.hoehe", "wert": 44}), antwort=False)
pruefe("Einstellung bei Nein nicht geändert", len(lies(HEIM + "/qs.log").splitlines()) == vorher, c.ergebnis)
c = agent(("timer", {"minuten": 5}), ("timer", {"minuten": 0}), antwort=True)
pruefe("Timer ohne Rückfrage", len(c.fragen) == 0 and json.loads(lies(HEIM + "/qs.log").splitlines()[-1]) == ["-c", "orchard", "ipc", "call", "assistent", "timer", "5"] and "1440" in c.ergebnis[1], (c.fragen, c.ergebnis))
c = agent(("befehl_vorschlagen", {"befehl": "sudo pacman -Syu"}), antwort=True)
k = json.loads(lies(HEIM + "/kitty.log").splitlines()[-1])
pruefe("Vorschlag im Terminal, als Administrator gekennzeichnet", c.fragen[0]["root"] is True and c.fragen[0]["befehlszeile"] == "sudo pacman -Syu" and "sudo pacman -Syu" in k and "read -r _ || exit 0" in " ".join(k), (c.fragen, k))
vorher = len(lies(HEIM + "/kitty.log").splitlines())
c = agent([("befehl_vorschlagen", {"befehl": b}) for b in ("sudo yay -S x", "sudo pacman -Rns x --noconfirm", "sudo pacman -Sy x", "ls\nrm -rf ~", "", "x" * 1001)], antwort=True)
pruefe("gefährliche Vorschläge fragen gar nicht erst", c.fragen == [] and len(lies(HEIM + "/kitty.log").splitlines()) == vorher and len(c.ergebnis) == 6, c.ergebnis)
c = agent(("befehl_vorschlagen", {"befehl": "df -h"}), antwort=False)
pruefe("Vorschlag bei Nein nicht gezeigt", c.fragen[0]["root"] is False and len(lies(HEIM + "/kitty.log").splitlines()) == vorher)
p = ruf("protokoll")[1][0]["protokoll"]
pruefe("neue Werkzeuge im Protokoll", {"dateien_suchen", "einstellung_aendern", "timer", "befehl_vorschlagen"} <= {x.get("werkzeug") for x in p}, {x.get("werkzeug") for x in p})

# ── Bilder ───────────────────────────────────────────────────────────────────
einstellungen()
import base64 as _b64
PNG = _b64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")
with open(HEIM + "/foto.png", "wb") as f:
    f.write(PNG)
datei(HEIM + "/kein-bild.png", "nur Text")
pruefe("Bilder: Modell ohne Bildverständnis", ruf("bilder", "test", "normal")[1][0]["bilder"] is False)
pruefe("Bilder: Name mit vision/llava", ruf("bilder", "test", "llava:7b")[1][0]["bilder"] is True and ruf("bilder", "test", "qwen2.5-vl:7b")[1][0]["bilder"] is True)
pruefe("Bilder: Ollama fragt nach (ja)", ruf("bilder", "ollama", "bildmodell")[1][0]["bilder"] is True)
pruefe("Bilder: Ollama sagt nein, auch wenn der Name passt", ruf("bilder", "ollama", "falsch-vl")[1][0]["bilder"] is False)
pruefe("Bilder: Programme nie", ruf("bilder", "claude")[1][0]["bilder"] is False)
vorher = len(anfragen)
c = chat(modell="normal", frage="Was ist das?", bilder=[HEIM + "/foto.png"])
pruefe("Bild an Modell ohne Bildverständnis: nichts gesendet", c.code == 1 and "keine Bilder" in c.letzte("fehler") and len(anfragen) == vorher and c.letzte("gespraech") is None, c.alle)
c = chat(modell="llava:7b", frage="Was ist das?", bilder=[HEIM + "/kein-bild.png"])
pruefe("Keine Bilddatei abgelehnt", c.code == 1 and "kein Bild" in c.letzte("fehler") and len(anfragen) == vorher, c.alle)
c = chat(modell="llava:7b", frage="", bilder=[HEIM + "/foto.png"])
inhalt = anfragen[-1][2]["messages"][-1]["content"]
pruefe("Bild geht als image_url mit", c.code == 0 and isinstance(inhalt, list) and inhalt[0]["type"] == "text" and inhalt[1]["image_url"]["url"] == "data:image/png;base64," + _b64.b64encode(PNG).decode(), inhalt if not isinstance(inhalt, list) else inhalt[0])
gb = c.letzte("gespraech")["id"]
g = ruf("gespraech", gb)[1][0]["gespraech"]
bild = g["nachrichten"][0]["bilder"][0]
ablage = HEIM + "/.local/share/orchard/gespraeche/bilder/" + bild["datei"]
pruefe("Bild im Gespräch abgelegt, nur für mich lesbar", bild["name"] == "foto.png" and os.path.isfile(ablage) and stat.S_IMODE(os.stat(ablage).st_mode) == 0o600 and g["nachrichten"][0]["text"] == "Was ist auf dem Bild?", g["nachrichten"][0])
c = chat(modell="normal", frage="Und jetzt?", gespraech=gb)
inhalt = anfragen[-1][2]["messages"][1]["content"]
pruefe("Späteres Modell ohne Bildverständnis: nur Hinweis im Text", c.code == 0 and isinstance(inhalt, str) and "[Bild: foto.png]" in inhalt, inhalt)
pruefe("zu viele Bilder abgelehnt", chat(modell="llava:7b", frage="x", bilder=[HEIM + "/foto.png"] * 5).letzte("fehler").startswith("Höchstens"))
ruf("gespraech-loesche", gb)
pruefe("Bild geht mit dem Gespräch", not os.path.exists(ablage))

# ── Schlüssel nirgends ───────────────────────────────────────────────────────
pruefe("Schlüssel in keiner Ausgabe", not any(SCHLUESSEL in x for x in alle_ausgaben))
pruefe("der Spiegel hat ihn wirklich zurückgeschickt", any("Dein Schl" in x and "ausgeblendet" in x for x in alle_ausgaben))
funde = [os.path.join(o, n) for o, _, nn in os.walk(HEIM) if not o.endswith("/tresor") for n in nn if SCHLUESSEL.encode() in open(os.path.join(o, n), "rb").read()]
pruefe("Schlüssel in keiner Datei", funde == [], funde)
pruefe("Schlüssel nie im Auftrag", not any(SCHLUESSEL in json.dumps(k) for _, _, k in anfragen))
WARTEN.set()
print("ki_test.py: %d bestanden, %d fehlgeschlagen" % (gut, schlecht))
sys.stdout.flush()
os._exit(1 if schlecht else 0)
