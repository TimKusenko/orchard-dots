"""Prüft bin/orchard-agent und seine Anbindung in bin/orchard-ki mit einem Attrappen-Motor. Aufruf über agent_test.sh.

Kein Netz, kein echter Agent, keine echten Schlüssel: Das Paket kommt aus einer Datei, der Motor ist eine Attrappe.
"""
import hashlib
import importlib.machinery
import importlib.util
import io
import json
import os
import queue
import shutil
import subprocess
import sys
import tarfile
import tempfile
import threading
import time

ROOT, TMP = sys.argv[1], os.path.realpath(sys.argv[2])
AGENT = os.path.join(ROOT, "bin/orchard-agent")
KI = os.path.join(ROOT, "bin/orchard-ki")
HEIM = os.path.join(TMP, "heim")
BIN = os.path.join(TMP, "bin")
LAUF = tempfile.mkdtemp(prefix="oa", dir="/tmp")  # kurzer Pfad: Unix-Sockel haben eine Längengrenze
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


UMGEBUNG = {"HOME": HEIM, "PATH": BIN + ":" + os.path.join(ROOT, "bin") + ":" + os.environ["PATH"], "LANG": "de_DE.UTF-8", "ORCHARD_LANG": "de",
            "PYTHONDONTWRITEBYTECODE": "1", "XDG_RUNTIME_DIR": LAUF, "ORCHARD_AGENT_LEERLAUF_S": "8",
            "http_proxy": "http://127.0.0.1:9", "HTTP_PROXY": "http://127.0.0.1:9", "https_proxy": "http://127.0.0.1:9", "all_proxy": "http://127.0.0.1:9"}
SOCKEL = os.path.join(LAUF, "orchard", "agent.sock")
MOTOR_LOG = os.path.join(HEIM, "motor.log")


def ruf_agent(*arg, **umg):
    e = subprocess.run([AGENT] + list(arg), capture_output=True, text=True, timeout=30, env=dict(UMGEBUNG, **umg))
    return e.returncode, [json.loads(z) for z in e.stdout.splitlines() if z.strip()], e.stderr


def motor_log():
    try:
        with open(MOTOR_LOG) as f:
            return [json.loads(z) for z in f]
    except OSError:
        return []


# ── reine Teile ──────────────────────────────────────────────────────────────
lader = importlib.machinery.SourceFileLoader("orchard_agent", AGENT)
spec = importlib.util.spec_from_loader("orchard_agent", lader)
oa = importlib.util.module_from_spec(spec)
lader.exec_module(oa)

pruefe("feste Fassung für beide Prozessoren", set(oa.PAKETE) == {"x86_64", "aarch64"} and all(len(p[2]) == 64 for p in oa.PAKETE.values()))
pruefe("Quelle ist https mit fester Fassung", oa.QUELLE.startswith("https://") and oa.FASSUNG in oa.QUELLE)
pruefe("Adresse zerlegt", oa.zerlege_adresse("http://127.0.0.1:8080/v1") == ("http://127.0.0.1:8080", "v1/chat/completions"))
pruefe("Adresse ohne Pfad", oa.zerlege_adresse("https://api.example.org") == ("https://api.example.org", "chat/completions"))
try:
    oa.zerlege_adresse("ftp://x")
    pruefe("falsche Adresse abgelehnt", False)
except oa.Fehler:
    pruefe("falsche Adresse abgelehnt", True)
u = oa.motor_umgebung({"adresse": "http://127.0.0.1:1/v1", "modell": "m"})
pruefe("Motor fragt vor jedem Werkzeug", u["GOOSE_MODE"] == "approve")
pruefe("Motor ohne Telemetrie und Schlüsselbund", u["GOOSE_TELEMETRY_ENABLED"] == "false" and u["OTEL_SDK_DISABLED"] == "true" and u["GOOSE_DISABLE_KEYRING"] == "1")
pruefe("Motor bekommt keine fremden Variablen", "SSH_AUTH_SOCK" not in u and "DBUS_SESSION_BUS_ADDRESS" not in u and u["GOOSE_PATH_ROOT"].endswith("/orchard/agent/daten"))

os.environ.pop("ORCHARD_AGENT_LEERLAUF_S", None)
oa.KONFIG = os.path.join(TMP, "konfig-probe")
pruefe("Leerlauf: Vorgabe 2 Minuten", oa.leerlauf_s() == 120)
datei(oa.KONFIG + "/einstellungen.json", json.dumps({"assistent": {"agentLeerlauf": 5}}))
pruefe("Leerlauf: aus den Einstellungen", oa.leerlauf_s() == 300)
datei(oa.KONFIG + "/einstellungen.json", json.dumps({"assistent": {"agentLeerlauf": True}}))
pruefe("Leerlauf: Unsinn → Vorgabe", oa.leerlauf_s() == 120)

werk = [{"type": "function", "function": {"name": "timer", "description": "Timer", "parameters": {"type": "object", "properties": {"minuten": {"type": "integer"}}}}}]
a = oa.mcp_antwort({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18"}})
pruefe("MCP: Handschlag", a["result"]["protocolVersion"] == "2025-06-18" and "tools" in a["result"]["capabilities"])
a = oa.mcp_antwort({"jsonrpc": "2.0", "id": 2, "method": "initialize", "params": {"protocolVersion": "2099-01-01"}})
pruefe("MCP: unbekannte Fassung → bekannte", a["result"]["protocolVersion"] in oa.MCP_FASSUNGEN)
a = oa.mcp_antwort({"jsonrpc": "2.0", "id": 3, "method": "server/discover", "params": {}})
pruefe("MCP: Neues → nicht gefunden, damit der Motor auf initialize zurückfällt", a["error"]["code"] == -32601)
pruefe("MCP: Mitteilung ohne Antwort", oa.mcp_antwort({"jsonrpc": "2.0", "method": "notifications/initialized"}) is None)
a = oa.mcp_antwort({"jsonrpc": "2.0", "id": 4, "method": "tools/list"}, frage=lambda o, *_: {"werkzeuge": werk})
pruefe("MCP: Werkzeuge aus orchard-ki", a["result"]["tools"] == [{"name": "timer", "description": "Timer", "inputSchema": werk[0]["function"]["parameters"]}])
a = oa.mcp_antwort({"jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": {"name": "timer", "arguments": {"minuten": 3}}}, frage=lambda o, *_: {"text": "abgelehnt", "fehler": True} if o["name"] == "timer" and o["argumente"] == {"minuten": 3} else None)
pruefe("MCP: Aufruf geht an orchard-ki", a["result"] == {"content": [{"type": "text", "text": "abgelehnt"}], "isError": True})
a = oa.mcp_antwort({"jsonrpc": "2.0", "id": 6, "method": "tools/call", "params": {"name": "timer"}}, frage=lambda *_: None)
pruefe("MCP: ohne Dienst ein Fehler, keine Aktion", a["result"]["isError"] is True)

# ── Installieren aus einer Datei ─────────────────────────────────────────────
PAKET = os.path.join(TMP, "paket.tar.gz")
with open(os.path.join(ROOT, "tests/agent_attrappe_motor.py"), "rb") as f:
    inhalt = b"#!" + sys.executable.encode() + b"\n" + f.read()
with tarfile.open(PAKET, "w:gz") as tar:
    for name, daten in (("../boese", b"x"), ("goose-acp", inhalt)):
        ti = tarfile.TarInfo(name)
        ti.size, ti.mode = len(daten), 0o755
        tar.addfile(ti, io.BytesIO(daten))
with open(PAKET, "rb") as f:
    SHA = hashlib.sha256(f.read()).hexdigest()
GROESSE = os.path.getsize(PAKET)
os.makedirs(BIN, exist_ok=True)
datei(BIN + "/systemctl", "#!/bin/sh\necho \"$*\" >> \"$HOME/systemctl.log\"\n", 0o755)

code, aus, _ = ruf_agent("installiere", ORCHARD_AGENT_PAKET="file://%s|%d|%s" % (PAKET, GROESSE, "0" * 64))
pruefe("falsche Prüfsumme: nichts installiert", code == 1 and "Prüfsumme" in aus[-1].get("fehler", "") and not os.path.exists(HEIM + "/.local/share/orchard/agent/aktuell"), aus)
code, aus, _ = ruf_agent("installiere", ORCHARD_AGENT_PAKET="http://127.0.0.1:9/x|1|%s" % SHA)
pruefe("nur https", code == 1 and "https" in aus[-1].get("fehler", ""), aus)
code, aus, err = ruf_agent("installiere", ORCHARD_AGENT_PAKET="file://%s|%d|%s" % (PAKET, GROESSE, SHA))
motor = HEIM + "/.local/share/orchard/agent/aktuell/motor"
pruefe("installiert", code == 0 and aus[-1].get("fertig", {}).get("fassung") == oa.FASSUNG and os.access(motor, os.X_OK), (aus, err))
pruefe("Fortschritt gemeldet", any(o.get("schritt") == "pruefen" for o in aus) and any(o.get("schritt") == "laden" for o in aus))
pruefe("nichts außerhalb entpackt", not os.path.exists(HEIM + "/.local/share/orchard/boese") and not os.path.exists(HEIM + "/.local/share/orchard/agent/boese"))
pruefe("Socket-Aktivierung eingeschaltet", "enable --now orchard-agent.socket" in open(HEIM + "/systemctl.log").read())
code, aus, _ = ruf_agent("zustand")
z = aus[0]["zustand"]
pruefe("Zustand: installiert, läuft nicht", z["installiert"] == oa.FASSUNG and z["aktuell"] is True and z["laeuft"] is False, z)

# ── Gespräch über den Motor ──────────────────────────────────────────────────
KONFIG = HEIM + "/.config/orchard"
datei(BIN + "/orchard-geheim", "#!/bin/sh\nexit 1\n", 0o755)
datei(KONFIG + "/assistent.json", json.dumps({"anbieter": [{"id": "test", "name": "Testserver", "art": "eigen", "adresse": "http://127.0.0.1:9/v1", "lokal": True, "modell": "fake"}]}))
datei(KONFIG + "/einstellungen.json", json.dumps({"assistent": {"an": True, "agent": True, "ordner": []}}))


class Chat:
    def __init__(self, auftrag):
        self.p = subprocess.Popen([KI, "chat"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=UMGEBUNG)
        self.q, self.alle = queue.Queue(), []
        threading.Thread(target=self._lies, daemon=True).start()
        self.sende(dict({"anbieter": "test", "modell": "fake", "agent": True}, **auftrag))

    def _lies(self):
        for z in self.p.stdout:
            self.q.put(json.loads(z))
        self.q.put(None)

    def sende(self, o):
        self.p.stdin.write(json.dumps(o) + "\n")
        self.p.stdin.flush()

    def lauf(self, antwort=None):
        self.fragen = []
        while True:
            o = self.q.get(timeout=30)
            if o is None:
                break
            self.alle.append(o)
            if "rueckfrage" in o:
                self.fragen.append(o["rueckfrage"])
                self.sende({"antwort": {"id": o["rueckfrage"]["id"], "ja": antwort}})
        self.code = self.p.wait(10)
        self.err = self.p.stderr.read()
        return self

    def text(self):
        return "".join(o["text"] for o in self.alle if "text" in o)


c = Chat({"frage": "rufe system_zustand"}).lauf()
pruefe("Chat über den Motor fertig", c.code == 0 and c.alle[-1] == {"fertig": {"abgebrochen": False}}, (c.alle[-3:], c.err))
pruefe("Werkzeug lief in orchard-ki", any(o.get("werkzeug", {}).get("name") == "system_zustand" for o in c.alle), c.alle)
pruefe("Ergebnis kam zum Motor zurück", c.text().startswith("Ergebnis: ") and len(c.text()) > 12, c.text())
log = motor_log()
pruefe("Motor sieht nur die Werkzeuge von orchard-ki", any(e.get("werkzeuge") and "system_zustand" in e["werkzeuge"] and "befehl_ausfuehren" in e["werkzeuge"] for e in log), log)
pruefe("genau eine Erweiterung, keine fremden Server", any(e.get("mcpServers") == [] and len(e.get("erweiterungen", [])) == 1 and e["erweiterungen"][0]["server"]["args"][-1] == "bruecke" for e in log), log)
pruefe("fremdes Werkzeug abgelehnt", [e["fremd"]["optionId"] for e in log if "fremd" in e] == ["reject_once"], log)
pruefe("eigenes Werkzeug zugelassen", [e["eigen"]["optionId"] for e in log if "eigen" in e] == ["allow_once"], log)
pruefe("Motor: Adresse, Modus, kein echter Schlüssel", any(e.get("host") == "http://127.0.0.1:9" and e.get("pfad") == "v1/chat/completions" and e.get("modus") == "approve" and e.get("env_key") == "keiner" for e in log), log)
g = json.load(open(HEIM + "/.local/share/orchard/gespraeche/" + next(o["gespraech"]["id"] for o in c.alle if "gespraech" in o) + ".json"))
rollen = [m["rolle"] for m in g["nachrichten"]]
pruefe("Gespräch gespeichert mit Werkzeug", rollen == ["nutzer", "assistent", "werkzeug", "assistent"] and g["nachrichten"][1]["aufrufe"][0]["name"] == "system_zustand", rollen)
pruefe("Dienst läuft zwischen zwei Fragen weiter", os.path.exists(SOCKEL))

# Eine Aktion, die bleibt, braucht das Ja des Nutzers – hier ein Nein. (Timer sind harmlos und fragen nicht mehr.)
c = Chat({"frage": "Stell bitte eine Erinnerung, rufe erinnerung"}).lauf(antwort=False)
pruefe("Rückfrage vor der Aktion", len(c.fragen) == 1 and c.fragen[0]["werkzeug"] == "erinnerung" and c.fragen[0]["grund"] == "aktion", c.fragen)
pruefe("Nein kommt beim Motor als Ablehnung an", "abgelehnt" in c.text(), c.text())
prompts = [e["prompt"] for e in motor_log() if "prompt" in e]
pruefe("neue Sitzung bekommt den Verlauf nicht doppelt", prompts[-1].startswith("Stell bitte") or prompts[-1].startswith("Bisheriges"), prompts)

# Die Regeln von orchard-ki gelten auch für den Agenten: gesperrt, ohne überhaupt zu fragen.
c = Chat({"frage": "rufe befehl_ausfuehren"}).lauf(antwort=True)
pruefe("sudo yay gesperrt, ohne Rückfrage", c.fragen == [] and "nie mit sudo" in c.text(), (c.fragen, c.text()))
pruefe("alte Sitzungen geschlossen, ihre Brücke beendet", [e["geschlossen"] for e in motor_log() if "geschlossen" in e] == ["s1", "s2"], [e for e in motor_log() if "geschlossen" in e])
pruefe("derselbe Motor für alle Fragen", len([e for e in motor_log() if "start" in e]) == 1, [e for e in motor_log() if "start" in e])

code, aus, _ = ruf_agent("zustand")
pruefe("Zustand: läuft mit Motor", aus[0]["zustand"]["laeuft"] is True and aus[0]["zustand"]["motor"] is True, aus)

# ── Leerlauf: Dienst und Motor enden von selbst ──────────────────────────────
def motor_pids():
    e = subprocess.run(["pgrep", "-f", HEIM + "/.local/share/orchard/agent/"], capture_output=True, text=True)
    return [z for z in e.stdout.split() if z.strip()]


def dienst_pids():
    e = subprocess.run(["pgrep", "-f", AGENT + " dienst"], capture_output=True, text=True)
    return [z for z in e.stdout.split() if z.strip()]


pruefe("vorher: Motor und Dienst laufen", motor_pids() and dienst_pids(), (motor_pids(), dienst_pids()))
# Leerlauf 8 s: lang genug, dass der Dienst zwischen zwei Fragen auch auf einer belasteten Maschine
# nicht endet (sonst startet der Motor neu); hier wird nur gewartet, bis er von selbst geht.
ende = time.time() + 40
while time.time() < ende and (os.path.exists(SOCKEL) or motor_pids() or dienst_pids()):
    ruf_agent("zustand")  # ein Blick auf den Zustand verlängert die Ruhezeit nicht
    time.sleep(0.3)
pruefe("nach der Leerlaufzeit: Sockel weg, Motor und Dienst beendet", not os.path.exists(SOCKEL) and not motor_pids() and not dienst_pids(), (motor_pids(), dienst_pids()))

# Nach dem Ende startet die nächste Frage alles wieder.
c = Chat({"frage": "Hallo"}).lauf()
pruefe("startet bei der nächsten Frage neu", c.code == 0 and c.text() == "Hallo aus dem Motor.", (c.text(), c.err))
prompts = [e["prompt"] for e in motor_log() if "prompt" in e]
code, aus, _ = ruf_agent("stopp")
ende = time.time() + 15  # unter Last darf das Aufräumen etwas dauern
while time.time() < ende and (os.path.exists(SOCKEL) or motor_pids()):
    time.sleep(0.2)
pruefe("stopp beendet sofort", not os.path.exists(SOCKEL) and not motor_pids(), motor_pids())

# Ausgeschaltet oder nicht installiert: die eingebaute Schleife antwortet (hier ohne Server → Fehler, aber kein Motor).
datei(KONFIG + "/einstellungen.json", json.dumps({"assistent": {"an": True, "agent": False, "ordner": []}}))
vorher = len(motor_log())
c = Chat({"frage": "Hallo"}).lauf()
pruefe("ausgeschaltet: Motor bleibt aus", len(motor_log()) == vorher and not os.path.exists(SOCKEL), c.alle[-2:])

code, aus, _ = ruf_agent("entferne")
pruefe("entfernt", code == 0 and not os.path.exists(HEIM + "/.local/share/orchard/agent") and "disable --now orchard-agent.socket" in open(HEIM + "/systemctl.log").read())

for p in motor_pids() + dienst_pids():
    subprocess.run(["kill", p])
shutil.rmtree(LAUF, ignore_errors=True)
print("agent_test.py: %d bestanden, %d fehlgeschlagen" % (gut, schlecht))
sys.exit(1 if schlecht else 0)
