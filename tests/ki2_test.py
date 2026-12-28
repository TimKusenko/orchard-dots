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
pruefe("Adresse: nur IP und Port", g("192.0.2.5:8080", "mac") == "http://192.0.2.5:8080/v1", g("192.0.2.5:8080", "mac"))
pruefe("Adresse: nur Name bekommt Standardport", g("mein-mac", "mac") == "http://mein-mac:8080/v1", g("mein-mac", "mac"))
pruefe("Adresse: Ollama-Port", g("rechner", "ollama") == "http://rechner:11434/v1")
pruefe("Adresse: kopierter Endpunkt", g("http://h:9000/v1/chat/completions", "eigen") == "http://h:9000/v1")
pruefe("Adresse: Schrägstrich am Ende", g("http://h:9000/v1/", "eigen") == "http://h:9000/v1")
pruefe("Adresse: https ohne Port bleibt", g("https://api.beispiel.org/v1", "eigen") == "https://api.beispiel.org/v1")
pruefe("Adresse: fremder Pfad bleibt", g("https://api.beispiel.org/v1beta/openai", "eigen") == "https://api.beispiel.org/v1beta/openai")
pruefe("Adresse: Unsinn bleibt Unsinn", g("ftp://x", "mac") == "ftp://x")
pruefe("Adresse: Anführungszeichen weg", g(' "198.51.100.2:8080" ', "mac") == "http://198.51.100.2:8080/v1")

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
pruefe("Grund: Port zu am Mac → --host", "--host 0.0.0.0" in ki.warum_nicht(ConnectionRefusedError(), a, "198.51.100.9", 8080).de)
pruefe("Grund: Zeitüberschreitung", "Zeitüberschreitung" in ki.warum_nicht(socket.timeout(), a, "198.51.100.9", 8080).de)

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

# ── Werkzeuge: Aufrufe im Text, knappe Auswahl, sanft/frage, Rückgängig ──────
namen = set(ki.WERKZEUGE)
rest, r = ki.aufrufe_aus_text('Mache ich.\n<tool_call>\n{"name": "lautstaerke", "arguments": {"prozent": 30}}\n</tool_call>', namen)
pruefe("Text-Aufruf: <tool_call>", rest == "Mache ich." and [x["name"] for x in r] == ["lautstaerke"] and json.loads(r[0]["argumente"]) == {"prozent": 30}, (rest, r))
rest, r = ki.aufrufe_aus_text('```json\n{"name": "timer", "parameters": {"minuten": 5}}\n```', namen)
pruefe("Text-Aufruf: Codeblock mit parameters", rest == "" and r[0]["name"] == "timer" and json.loads(r[0]["argumente"]) == {"minuten": 5}, r)
rest, r = ki.aufrufe_aus_text('{"name": "musik", "arguments": "{\\"was\\": \\"pause\\"}"}', namen)
pruefe("Text-Aufruf: nacktes JSON, Argumente als Text", r and r[0]["name"] == "musik" and json.loads(r[0]["argumente"]) == {"was": "pause"}, r)
rest, r = ki.aufrufe_aus_text('<tool_call>{"name": "rm_rf", "arguments": {}}</tool_call>', namen)
pruefe("Text-Aufruf: unbekanntes Werkzeug bleibt Text", r == [] and "rm_rf" in rest, r)
rest, r = ki.aufrufe_aus_text('Beispiel: {"name": "x"} ist JSON.', namen)
pruefe("Text-Aufruf: normaler Text bleibt", r == [] and rest.startswith("Beispiel"), r)

lokal_a = {"name": "Mac", "art": "mac", "lokal": True}
cloud_a = {"name": "Cloud", "art": "openai", "lokal": False}
gg = {"nachrichten": [{"rolle": "nutzer", "text": "Mach die Musik etwas lauter"}]}
knapp_l = ki.werkzeug_namen(gg, lokal_a, "klein")
pruefe("Knapp: lokales Modell bekommt Passendes", {"lautstaerke", "musik"} <= set(knapp_l) and "fenster_schliessen" not in knapp_l and len(knapp_l) < len(ki.WERKZEUGE), knapp_l)
pruefe("Knapp: Cloud bekommt alle", ki.werkzeug_namen(gg, cloud_a, "x") == list(ki.WERKZEUGE))

PY_LOG = "import json, os, sys\nopen(os.environ['HOME'] + '/%s.log', 'a').write(json.dumps(sys.argv[1:]) + '\\n')\n"
datei(BIN + "/wpctl", PY + PY_LOG % "wpctl" + """
z = os.environ["HOME"] + "/laut"
if sys.argv[1] == "get-volume":
    print("Volume: " + (open(z).read() if os.path.exists(z) else "0.50"))
elif sys.argv[1] == "set-volume":
    open(z, "w").write(sys.argv[3])
""", 0o755)
datei(BIN + "/nmcli", PY + PY_LOG % "nmcli" + "print('enabled')\n", 0o755)
datei(BIN + "/orchard-kalender", PY + PY_LOG % "kalender" + """
a = json.loads(sys.stdin.read() or "{}") if len(sys.argv) > 2 else {}
open(os.environ["HOME"] + "/kalender-ein.log", "a").write(json.dumps([sys.argv[1], a]) + "\\n")
if sys.argv[1] == "kalender": print(json.dumps({"kalender": [{"id": "abo", "termine": True, "nurLesen": True}, {"id": "privat", "termine": True}]}))
elif sys.argv[1] == "speichere": print(json.dumps({"ok": True, "uid": "UID-1", "kalender": a.get("kalender")}))
else: print(json.dumps({"ok": True}))
""", 0o755)
einstellungen(ordner=[HEIM], gedaechtnis=False)  # Vorgabe ist seit Welle 9 an
anbieter({"id": "mac", "name": "Mac", "art": "mac", "adresse": "127.0.0.1:%d" % PORT, "lokal": True})

drehbuch[:] = [[stueck(content='<tool_call>{"name": "lautstaerke", "arguments": {"prozent": 30}}</tool_call>')], [stueck(content="Leiser.")]]
alle = chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Mach leiser", "agent": True})
nachr = next((o["nachrichten"] for o in reversed(alle) if "nachrichten" in o), [])
w = next((m for m in nachr if m.get("rolle") == "werkzeug"), {})
pruefe("Agent: Aufruf aus dem Text ausgeführt, ohne Rückfrage", w.get("name") == "lautstaerke" and w.get("stand") == "ok" and not any("rueckfrage" in o for o in alle), alle[-6:])
pruefe("Agent: Lautstärke gesetzt", open(HEIM + "/laut").read() == "0.30")
pruefe("Agent: Rückgängig-Daten gespeichert", w.get("rueck") == {"prozent": 50, "stumm": False}, w)
pruefe("Agent: Text ohne den Aufruf", not any("tool_call" in (m.get("text") or "") for m in nachr), nachr)
gid = next(o["gespraech"]["id"] for o in alle if "gespraech" in o)
code, z, _ = ruf("rueckgaengig", gid, w.get("id", "x"))
pruefe("Rückgängig: alte Lautstärke zurück", code == 0 and open(HEIM + "/laut").read() == "0.50", z)
code, z, _ = ruf("rueckgaengig", gid, w.get("id", "x"))
pruefe("Rückgängig: nur einmal", code == 1 and "Schon" in z[0].get("fehler", ""), z)
post = [x for x in anfragen if x[0] == "POST"][-2]
angeboten = [x["function"]["name"] for x in post[3].get("tools", [])]
pruefe("Agent: lokales Modell bekam eine knappe Auswahl", "lautstaerke" in angeboten and len(angeboten) < len(ki.WERKZEUGE), angeboten)

drehbuch[:] = [[stueck(tool_calls=[{"index": 0, "id": "a1", "function": {"name": "termin_anlegen", "arguments": json.dumps({"titel": "Zahnarzt", "beginn": "2027-01-04T09:30", "ort": "Praxis"})}}])], [stueck(content="Eingetragen.")]]
fragen = []
alle = chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Trag Montag Zahnarzt ein", "agent": True}, lambda f: fragen.append(f) or True)
nachr = next((o["nachrichten"] for o in reversed(alle) if "nachrichten" in o), [])
w = next((m for m in nachr if m.get("rolle") == "werkzeug"), {})
ein = [json.loads(z) for z in open(HEIM + "/kalender-ein.log").read().splitlines()]
pruefe("Termin: fragt vorher, zeigt Wann und Ort", len(fragen) == 1 and fragen[0]["werkzeug"] == "termin_anlegen" and fragen[0]["wann"] == "2027-01-04 09:30" and fragen[0]["ort"] == "Praxis", fragen)
pruefe("Termin: in den ersten beschreibbaren Kalender", ["speichere", {"titel": "Zahnarzt", "beginn": "2027-01-04T09:30", "ganztag": False, "ort": "Praxis", "kalender": "privat"}] in ein, ein)
gid = next(o["gespraech"]["id"] for o in alle if "gespraech" in o)
code, z, _ = ruf("rueckgaengig", gid, w.get("id", "x"))
ein = [json.loads(z) for z in open(HEIM + "/kalender-ein.log").read().splitlines()]
pruefe("Termin: Rückgängig löscht genau diesen", code == 0 and ein[-1] == ["loesche", {"kalender": "privat", "uid": "UID-1"}], ein[-1:])

drehbuch[:] = [[stueck(tool_calls=[{"index": 0, "id": "a2", "function": {"name": "wlan", "arguments": '{"an": false}'}}])], [stueck(content="Gut.")]]
fragen = []
chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "WLAN aus", "agent": True}, lambda f: fragen.append(f) or False)
nm = open(HEIM + "/nmcli.log").read() if os.path.exists(HEIM + "/nmcli.log") else ""
pruefe("WLAN: fragt immer, Nein schaltet nichts", len(fragen) == 1 and fragen[0]["werkzeug"] == "wlan" and '"off"' not in nm and fragen[0].get("hinweis"), (fragen, nm))

drehbuch[:] = [[stueck(tool_calls=[{"index": 0, "id": "a3", "function": {"name": "merken", "arguments": '{"text": "Mag Jazz"}'}}])], [stueck(content="Ok.")]]
alle = chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Merk dir, dass ich Jazz mag", "agent": True})
nachr = next((o["nachrichten"] for o in reversed(alle) if "nachrichten" in o), [])
pruefe("Gedächtnis aus: nichts gemerkt", any(m.get("stand") == "gesperrt" for m in nachr) and not os.path.exists(HEIM + "/.local/share/orchard/assistent-gedaechtnis.json"), nachr)
einstellungen(ordner=[HEIM], gedaechtnis=True, profil="Ich heiße Testi.")
drehbuch[:] = [[stueck(tool_calls=[{"index": 0, "id": "a4", "function": {"name": "merken", "arguments": '{"text": "Mag Jazz"}'}}])], [stueck(content="Ok.")]]
chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Merk dir, dass ich Jazz mag", "agent": True})
code, z, _ = ruf("gedaechtnis")
pruefe("Gedächtnis an: gemerkt", code == 0 and [x["text"] for x in z[0]["gedaechtnis"]] == ["Mag Jazz"], z)
chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Was mag ich?"})
system = [x for x in anfragen if x[0] == "POST"][-1][3]["messages"][0]["content"]
pruefe("Gedächtnis und Profil stehen im Systemtext", "Mag Jazz" in system and "Testi" in system, system[-300:])
pruefe("Uhrzeit am Ende des Systemtexts (gleicher Anfang für den Zwischenspeicher)", system.rstrip().endswith(" Uhr.") and system.index("Testi") < system.index("Jetzt ist"), system[-120:])
drehbuch[:] = [[stueck(tool_calls=[{"index": 0, "id": "a5", "function": {"name": "merken", "arguments": '{"text": "Passwort: hunter2 password=hunter2"}'}}])], [stueck(content="Ok.")]]
chat({"anbieter": "mac", "modell": "mlx-community/Klein-4bit", "frage": "Merk dir mein Passwort", "agent": True})
code, z, _ = ruf("gedaechtnis")
pruefe("Gedächtnis: Geheimnisse nie", len(z[0]["gedaechtnis"]) == 1, z)
code, z, _ = ruf("gedaechtnis", "leeren")
pruefe("Gedächtnis: leeren", code == 0 and z[0]["gedaechtnis"] == [], z)
einstellungen()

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
kern_einstellung(kernOrt="server", kernAdresse="tcp://198.51.100.1:7341")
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
