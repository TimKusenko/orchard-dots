"""Neuer Assistent: Verbindung prüfen, Denken ausblenden, Werkzeuge, Kern. Nur Attrappen auf 127.0.0.1.

Aufruf über ki_test.sh: python3 tests/ki2_test.py <repo> <tmp>
"""
import importlib.machinery
import importlib.util
import json
import os
import socket
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT, TMP = sys.argv[1], os.path.realpath(sys.argv[2])
KI = os.path.join(ROOT, "bin/orchard-ki")
HEIM = os.path.join(TMP, "heim2")
BIN = os.path.join(TMP, "bin2")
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


# ── Helfer als Modul, für reine Funktionen ───────────────────────────────────
os.environ["ORCHARD_LANG"] = "de"
lader = importlib.machinery.SourceFileLoader("orchard_ki", KI)
spec = importlib.util.spec_from_loader("orchard_ki", lader)
ki = importlib.util.module_from_spec(spec)
lader.exec_module(ki)

g = ki.glaette_adresse
pruefe("Adresse: nur IP und Port", g("192.168.1.5:8080", "mac") == "http://192.168.1.5:8080/v1", g("192.168.1.5:8080", "mac"))
pruefe("Adresse: nur Name bekommt Standardport", g("mein-mac", "mac") == "http://mein-mac:8080/v1", g("mein-mac", "mac"))
pruefe("Adresse: Ollama-Port", g("rechner", "ollama") == "http://rechner:11434/v1")
pruefe("Adresse: kopierter Endpunkt", g("http://h:9000/v1/chat/completions", "eigen") == "http://h:9000/v1")
pruefe("Adresse: Schrägstrich am Ende", g("http://h:9000/v1/", "eigen") == "http://h:9000/v1")
pruefe("Adresse: https ohne Port bleibt", g("https://api.beispiel.org/v1", "eigen") == "https://api.beispiel.org/v1")
pruefe("Adresse: fremder Pfad bleibt", g("https://api.beispiel.org/v1beta/openai", "eigen") == "https://api.beispiel.org/v1beta/openai")
pruefe("Adresse: Unsinn bleibt Unsinn", g("ftp://x", "mac") == "ftp://x")
pruefe("Adresse: Anführungszeichen weg", g(' "10.0.0.2:8080" ', "mac") == "http://10.0.0.2:8080/v1")

f = ki.Denkfilter()
teile = ["<thi", "nk>Ich überle", "ge …</th", "ink>\n\nHal", "lo <b", "> Welt"]
aus, dachte = "", False
for t in teile:
    x, d = f(t)
    aus += x
    dachte = dachte or d
aus += f.schluss()
pruefe("Denkfilter: Überlegung weg, Antwort ganz", aus == "Hallo <b> Welt", repr(aus))
pruefe("Denkfilter: merkt das Denken", dachte)
f = ki.Denkfilter()
pruefe("Denkfilter: ohne Marken unverändert", f("Einfach so")[0] + f.schluss() == "Einfach so")

a = {"name": "Mac", "art": "mac"}
pruefe("Grund: Name unbekannt", "kennt dieses Netz nicht" in ki.warum_nicht(socket.gaierror(-2, "x"), a, "mein-mac", 8080).de)
pruefe("Grund: Port zu am Mac → --host", "--host 0.0.0.0" in ki.warum_nicht(ConnectionRefusedError(), a, "10.0.0.9", 8080).de)
pruefe("Grund: Zeitüberschreitung", "Zeitüberschreitung" in ki.warum_nicht(socket.timeout(), a, "10.0.0.9", 8080).de)

# ── Attrappen-Server ─────────────────────────────────────────────────────────
anfragen = []
MODELLE = {"liste": ["mlx-community/Klein-4bit", "mlx-community/Gross-8bit"]}


def sse(o):
    return b"data: " + json.dumps(o, ensure_ascii=False).encode() + b"\n\n"


def stueck(**delta):
    return sse({"choices": [{"index": 0, "delta": delta}]})


ENDE = sse({"choices": [{"index": 0, "delta": {}, "finish_reason": "stop"}]}) + b"data: [DONE]\n\n"
drehbuch = []  # Antworten für /chat/completions: Listen von Bytes


class Server(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def kopf(self, status=200, art="text/event-stream"):
        self.send_response(status)
        self.send_header("Content-Type", art)
        self.end_headers()

    def do_GET(self):
        anfragen.append(("GET", self.path, dict(self.headers), None))
        if self.path == "/v1/models":
            if self.headers.get("Authorization") == "Bearer falsch-0123456789":
                return self.kopf(401, "application/json") or self.wfile.write(b'{"error": "nein"}')
            self.kopf(200, "application/json")
            self.wfile.write(json.dumps({"data": [{"id": m} for m in MODELLE["liste"]]}).encode())
        elif self.path == "/leer/v1/models":
            self.kopf(404, "text/html")
            self.wfile.write(b"<html>nichts</html>")
        else:
            self.kopf(404, "application/json")
            self.wfile.write(b"{}")

    def do_POST(self):
        laenge = int(self.headers.get("Content-Length") or 0)
        koerper = json.loads(self.rfile.read(laenge) or b"{}")
        anfragen.append(("POST", self.path, dict(self.headers), koerper))
        if koerper.get("model") == "streng" and "chat_template_kwargs" in koerper:
            self.kopf(400, "application/json")
            self.wfile.write(b'{"error": {"message": "unknown field chat_template_kwargs"}}')
            return
        self.kopf()
        stuecke = drehbuch.pop(0) if drehbuch else [stueck(content="Hallo")]
        for s in stuecke:
            self.wfile.write(s)
        self.wfile.write(ENDE)


srv = ThreadingHTTPServer(("127.0.0.1", 0), Server)
srv.daemon_threads = True
threading.Thread(target=srv.serve_forever, daemon=True).start()
PORT = srv.server_port
with socket.socket() as s:  # ein sicher geschlossener Port
    s.bind(("127.0.0.1", 0))
    ZU = s.getsockname()[1]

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
UMGEBUNG = {"HOME": HEIM, "PATH": BIN + ":" + os.environ["PATH"], "LANG": "de_DE.UTF-8", "ORCHARD_LANG": "de", "PYTHONDONTWRITEBYTECODE": "1",
            "XDG_RUNTIME_DIR": TMP + "/run2", "http_proxy": "http://127.0.0.1:9", "HTTP_PROXY": "http://127.0.0.1:9"}
KONFIG = HEIM + "/.config/orchard"


def ruf(*arg, ein="", **umg):
    e = subprocess.run([KI] + list(arg), input=ein if isinstance(ein, str) else json.dumps(ein), capture_output=True, text=True, timeout=40, env=dict(UMGEBUNG, **umg))
    return e.returncode, [json.loads(z) for z in e.stdout.splitlines() if z.strip()], e.stderr


def einstellungen(**a):
    datei(KONFIG + "/einstellungen.json", json.dumps({"assistent": dict({"an": True}, **a)}))


def anbieter(*liste):
    datei(KONFIG + "/assistent.json", json.dumps({"anbieter": list(liste)}))


einstellungen()

# ── pruefe: Schritt für Schritt, vor dem Speichern ───────────────────────────
code, z, _ = ruf("pruefe", ein={"art": "mac", "adresse": "127.0.0.1:%d" % PORT})
p = z[-1].get("pruefung", {}) if z else {}
pruefe("Prüfen: klappt mit kurzer Adresse", code == 0 and p.get("ok") is True, z)
pruefe("Prüfen: zeigt geglättete Adresse", p.get("adresse") == "http://127.0.0.1:%d/v1" % PORT, p)
pruefe("Prüfen: Modelle gefunden", p.get("modelle") == sorted(MODELLE["liste"], key=str.lower), p)
pruefe("Prüfen: Schritte einzeln gemeldet", [s["schritt"]["id"] for s in z if "schritt" in s] == ["adresse", "erreichbar", "schnittstelle", "modelle"], z)
pruefe("Prüfen: speichert nichts", not os.path.exists(KONFIG + "/assistent.json"))
pruefe("Prüfen: keine Frage gesendet", not any(x[0] == "POST" for x in anfragen))

code, z, _ = ruf("pruefe", ein={"art": "mac", "adresse": "127.0.0.1:%d" % ZU})
p = z[-1].get("pruefung", {}) if z else {}
pruefe("Prüfen: Port zu → Schritt erreichbar scheitert", p.get("ok") is False and p["schritte"][-1]["id"] == "erreichbar", z)
pruefe("Prüfen: Port zu → verständlicher Text", "antwortet nichts" in p["schritte"][-1]["text"], p)

code, z, _ = ruf("pruefe", ein={"art": "mac", "adresse": "127.0.0.1:%d" % PORT, "schluessel": "falsch-0123456789"})
p = z[-1].get("pruefung", {}) if z else {}
pruefe("Prüfen: falscher Schlüssel → Schritt Schlüssel", p.get("ok") is False and p["schritte"][-1]["id"] == "schluessel" and "lehnt den Schlüssel ab" in p["schritte"][-1]["text"], z)

code, z, _ = ruf("pruefe", ein={"art": "eigen", "adresse": "http://127.0.0.1:%d/leer/v1" % PORT, "lokal": True})
p = z[-1].get("pruefung", {}) if z else {}
pruefe("Prüfen: falscher Pfad → keine KI-Schnittstelle", p.get("ok") is False and p["schritte"][-1]["id"] == "schnittstelle", z)

MODELLE["liste"] = []
code, z, _ = ruf("pruefe", ein={"art": "mac", "adresse": "127.0.0.1:%d" % PORT})
p = z[-1].get("pruefung", {}) if z else {}
pruefe("Prüfen: kein Modell → Rat mit mlx_lm.server", p.get("ok") is False and "mlx_lm.server" in p["schritte"][-1]["text"], z)
MODELLE["liste"] = ["mlx-community/Klein-4bit"]

code, z, _ = ruf("pruefe", ein={"art": "mac", "adresse": "ftp://x"})
p = z[-1].get("pruefung", {}) if z else {}
pruefe("Prüfen: ungültige Adresse", p.get("ok") is False and p["schritte"][0]["id"] == "adresse", z)

# ── Chat mit dem Mac: Denken aus, Überlegungen ausgeblendet ──────────────────
anbieter({"id": "mac", "name": "Mac", "art": "mac", "adresse": "127.0.0.1:%d" % PORT, "lokal": True})
code, z, _ = ruf("anbieter")
pruefe("Anbieter: kurze Adresse gespeichert und geglättet", code == 0 and z[0]["anbieter"][0]["adresse"] == "http://127.0.0.1:%d/v1" % PORT, z)


def chat(auftrag, antworten=None):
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


drehbuch[:] = [[stueck(content="<think>"), stueck(content="lange Überlegung"), stueck(content="</think>\n\n"), stueck(content="Guten Tag!")]]
alle = chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Hallo?"})
text = "".join(o["text"] for o in alle if "text" in o)
pruefe("Chat: Überlegung nicht im Text", text == "Guten Tag!", alle)
pruefe("Chat: Denken wird angezeigt", any(o.get("denkt") for o in alle))
post = [x for x in anfragen if x[0] == "POST"][-1]
pruefe("Chat: Mac wird gebeten, nicht zu denken", post[3].get("chat_template_kwargs") == {"enable_thinking": False}, post[3])

einstellungen(denken=True)
chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Hallo?"})
post = [x for x in anfragen if x[0] == "POST"][-1]
pruefe("Chat: Denken erlaubt → keine Bitte", "chat_template_kwargs" not in post[3])
einstellungen()

vorher = len([x for x in anfragen if x[0] == "POST"])
alle = chat({"anbieter": "mac", "modell": "streng", "frage": "Hallo?"})
posts = [x for x in anfragen if x[0] == "POST"][vorher:]
pruefe("Chat: Server ohne chat_template_kwargs → zweiter Versuch ohne", len(posts) == 2 and "chat_template_kwargs" not in posts[1][3] and any("fertig" in o for o in alle), [p[3].keys() for p in posts])

# ── Kern: dieselben Antworten über jeden Weg ─────────────────────────────────
KERN = os.path.join(ROOT, "bin/orchard-kern")
KUMG = dict(UMGEBUNG, ORCHARD_KERN_LEERLAUF="3")


def kern(*arg, ein="", **umg):
    e = subprocess.run([KERN] + list(arg), input=ein, capture_output=True, text=True, timeout=40, env=dict(KUMG, **umg))
    return e.returncode, [json.loads(z) for z in e.stdout.splitlines() if z.strip()], e.stderr


def kern_einstellung(**k):
    datei(KONFIG + "/einstellungen.json", json.dumps({"assistent": dict({"an": True}, **k)}))


_, direkt, _ = ruf("anbieter")
code, z, _ = kern("anbieter")
pruefe("Kern hier: gleiche Antwort wie orchard-ki", code == 0 and z == direkt, z)
code, z, _ = kern("anbieter-setze", ein="{}")
pruefe("Kern: Anbieter einrichten nicht über den Kern", code == 1 and "nimmt der Kern nicht an" in z[0].get("fehler", ""), z)
code, z, _ = kern("gespraech", "../../etc/passwd")
pruefe("Kern: Pfade als Angabe abgelehnt", code == 1 and "Ungültige Angabe" in z[0].get("fehler", ""), z)

kern_einstellung(kernOrt="dienst")
code, z, _ = kern("anbieter")
pruefe("Kern Dienst: startet bei Bedarf, gleiche Antwort", code == 0 and z == direkt, z)
pruefe("Kern Dienst: Socket nur für den Nutzer", oct(os.stat(TMP + "/run2/orchard/kern.sock").st_mode & 0o777) == "0o600")
drehbuch[:] = [[stueck(content="Über "), stueck(content="den Kern")]]
e = subprocess.run([KERN, "chat"], input=json.dumps({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Hallo?"}) + "\n", capture_output=True, text=True, timeout=40, env=KUMG)
zeilen = [json.loads(x) for x in e.stdout.splitlines() if x.strip()]
pruefe("Kern Dienst: Chat mit Strom durchgereicht", e.returncode == 0 and "".join(o.get("text", "") for o in zeilen) == "Über den Kern" and any("fertig" in o for o in zeilen), e.stdout[-500:])
pruefe("Kern Dienst: Endmarke nicht in der Ausgabe", "kernEnde" not in e.stdout)

# Server: Token, nur 127.0.0.1 ohne TLS
code, _, fehlt = kern("dienst", "--tcp", "127.0.0.1:0")
pruefe("Server: ohne Token kein Start", code == 1, fehlt)
e = subprocess.run([KERN, "token"], capture_output=True, text=True, timeout=20, env=KUMG)
token = e.stdout.strip()
pruefe("Server: Token erzeugt, Datei privat", len(token) >= 32 and oct(os.stat(KONFIG + "/kern-token").st_mode & 0o777) == "0o600")
code, z, _ = kern("dienst", "--tcp", "0.0.0.0:0")
pruefe("Server: nach außen ohne TLS abgelehnt", code == 1 and "nur mit TLS" in z[0].get("fehler", ""), z)


def server_starten(*mehr):
    p = subprocess.Popen([KERN, "dienst", "--tcp", "127.0.0.1:0", "--leerlauf", "0"] + list(mehr), stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=KUMG)
    zeile = p.stdout.readline()
    try:
        return p, int(json.loads(zeile)["lauscht"].rsplit(":", 1)[1])
    except (ValueError, KeyError):
        p.kill()
        return p, 0


p, port = server_starten()
subprocess.run([BIN + "/orchard-geheim", "setze", "kern-token"], input=token, text=True, env=KUMG)
kern_einstellung(kernOrt="server", kernAdresse="tcp://127.0.0.1:%d" % port)
code, z, _ = kern("anbieter")
pruefe("Server: mit Token gleiche Antwort", code == 0 and z == direkt, z)
subprocess.run([BIN + "/orchard-geheim", "setze", "kern-token"], input="x" * 40, text=True, env=KUMG)
code, z, _ = kern("anbieter")
pruefe("Server: falscher Token abgelehnt", code == 1 and "Zugang abgelehnt" in z[0].get("fehler", ""), z)
p.kill()
p.wait()
kern_einstellung(kernOrt="server", kernAdresse="tcp://10.0.0.1:7341")
code, z, _ = kern("anbieter")
pruefe("Client: unverschlüsselt nur zum eigenen Gerät", code == 1 and "SSH-Tunnel" in z[0].get("fehler", ""), z)

# TLS mit eigenem Zertifikat
import shutil  # noqa: E402
if shutil.which("openssl"):
    zert, schl = TMP + "/kern.pem", TMP + "/kern.key"
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", schl, "-out", zert, "-days", "2", "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost"], capture_output=True, timeout=60)
    p, port = server_starten("--zertifikat", zert, "--schluessel", schl)
    subprocess.run([BIN + "/orchard-geheim", "setze", "kern-token"], input=token, text=True, env=KUMG)
    kern_einstellung(kernOrt="server", kernAdresse="https://localhost:%d" % port, kernZertifikat=zert)
    code, z, _ = kern("anbieter")
    pruefe("TLS: mit festgelegtem Zertifikat gleiche Antwort", code == 0 and z == direkt, z)
    kern_einstellung(kernOrt="server", kernAdresse="https://localhost:%d" % port)
    code, z, _ = kern("anbieter")
    pruefe("TLS: fremdes Zertifikat abgelehnt", code == 1 and "nicht vertrauenswürdig" in z[0].get("fehler", ""), z)
    p.kill()
    p.wait()
else:
    print("Hinweis: openssl fehlt – TLS-Prüfung übersprungen")

# SSH: die Gegenseite bekommt nur geprüfte, einzeln gequotete Wörter
datei(BIN + "/ssh", PY + """
import json, os, subprocess, sys
open(os.environ["HOME"] + "/ssh.log", "a").write(json.dumps(sys.argv[1:]) + "\\n")
sys.exit(subprocess.call(["sh", "-c", sys.argv[-1]], env=dict(os.environ, PATH=os.environ["KERN_BIN"] + ":" + os.environ["PATH"])))
""", 0o755)
kern_einstellung(kernOrt="ssh", kernSsh="server-zuhause")
code, z, _ = kern("anbieter", KERN_BIN=os.path.join(ROOT, "bin"))
log = open(HEIM + "/ssh.log").read().splitlines()
pruefe("SSH: gleiche Antwort von der Gegenseite", code == 0 and z == direkt, z)
pruefe("SSH: ruft dort orchard-kern hier auf", json.loads(log[-1])[-1] == "orchard-kern hier anbieter" and "BatchMode=yes" in log[-1], log)
kern_einstellung(kernOrt="ssh", kernSsh="-oProxyCommand=boese")
code, z, _ = kern("anbieter", KERN_BIN=os.path.join(ROOT, "bin"))
pruefe("SSH: Optionen als Name abgelehnt", code == 1 and len(open(HEIM + "/ssh.log").read().splitlines()) == len(log), z)
einstellungen()

print("ki2_test.py: %d bestanden, %d fehlgeschlagen" % (gut, schlecht))
sys.exit(1 if schlecht else 0)
