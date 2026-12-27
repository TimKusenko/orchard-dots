#!/usr/bin/env python3
"""Attrappe des Agenten für agent_test.py: spricht ACP über stdin/stdout wie der echte Motor.

Bei jeder Frage fragt er erst nach einem fremden Werkzeug (muss abgelehnt werden), dann nach
dem Werkzeug, das in der Frage steht („rufe <name>“), ruft es über die Brücke auf und
antwortet mit dem Ergebnis. Was passiert, steht in $HOME/motor.log.
"""
import json
import os
import subprocess
import sys
import threading

LOG = os.path.join(os.environ.get("HOME", "/tmp"), "motor.log")
schloss = threading.Lock()
warte = {}
nr = [100]


def log(o):
    with open(LOG, "a") as f:
        f.write(json.dumps(o) + "\n")


def raus(o):
    with schloss:
        sys.stdout.write(json.dumps(o) + "\n")
        sys.stdout.flush()


def frage_client(methode, werte):
    nr[0] += 1
    e = threading.Event()
    warte[nr[0]] = [e, None]
    raus({"jsonrpc": "2.0", "id": nr[0], "method": methode, "params": werte})
    e.wait(600)
    return warte.pop(nr[0])[1]


class Bruecke:
    def __init__(self, server):
        self.p = subprocess.Popen([server["command"]] + server["args"], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.n = 0

    def rufe(self, methode, werte):
        self.n += 1
        self.p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": self.n, "method": methode, "params": werte}) + "\n").encode())
        self.p.stdin.flush()
        return json.loads(self.p.stdout.readline())


sitzungen = {}
zaehler = []
log({"start": os.getpid()})


def melde(sid, u):
    raus({"jsonrpc": "2.0", "method": "session/update", "params": {"sessionId": sid, "update": u}})


def frage(o):
    sid = o["params"]["sessionId"]
    text = o["params"]["prompt"][0]["text"]
    log({"prompt": text, "env_key": os.environ.get("OPENAI_API_KEY"), "host": os.environ.get("OPENAI_HOST"), "pfad": os.environ.get("OPENAI_BASE_PATH"), "modus": os.environ.get("GOOSE_MODE")})
    b = sitzungen[sid]
    namen = [w["name"] for w in b.rufe("tools/list", {})["result"]["tools"]]
    log({"werkzeuge": namen})
    # Ein fremdes Werkzeug: der Client muss ablehnen.
    melde(sid, {"sessionUpdate": "tool_call", "toolCallId": "f1", "title": "shell", "_meta": {"goose": {"toolCall": {"toolName": "developer__shell"}}}})
    r = frage_client("session/request_permission", {"sessionId": sid, "toolCall": {"toolCallId": "f1"}, "options": []})
    log({"fremd": r["result"]["outcome"]})
    wunsch = text.split("rufe ")[-1].split()[0] if "rufe " in text else ""
    if wunsch:
        args = {"timer": {"minuten": 5}, "erinnerung": {"text": "Tee", "in_minuten": 5}, "befehl_ausfuehren": {"befehl": ["sudo", "yay", "-S", "x"]}}.get(wunsch, {})
        melde(sid, {"sessionUpdate": "tool_call", "toolCallId": "e1", "title": wunsch, "_meta": {"goose": {"toolCall": {"toolName": "orchard__" + wunsch}}}})
        r = frage_client("session/request_permission", {"sessionId": sid, "toolCall": {"toolCallId": "e1"}, "options": []})
        log({"eigen": r["result"]["outcome"]})
        if r["result"]["outcome"].get("optionId") == "allow_once":
            erg = b.rufe("tools/call", {"name": wunsch, "arguments": args})["result"]
            log({"ergebnis": erg})
            melde(sid, {"sessionUpdate": "agent_message_chunk", "content": {"type": "text", "text": "Ergebnis: " + erg["content"][0]["text"][:60]}})
    else:
        for w in ("Hallo ", "aus ", "dem ", "Motor."):
            melde(sid, {"sessionUpdate": "agent_message_chunk", "content": {"type": "text", "text": w}})
    raus({"jsonrpc": "2.0", "id": o["id"], "result": {"stopReason": "end_turn"}})


for z in sys.stdin:
    o = json.loads(z)
    if "id" in o and "method" not in o:
        if o["id"] in warte:
            warte[o["id"]][1] = o
            warte[o["id"]][0].set()
        continue
    m = o.get("method")
    if m == "initialize":
        raus({"jsonrpc": "2.0", "id": o["id"], "result": {"protocolVersion": 1}})
    elif m == "session/new":
        ext = o["params"]["_meta"]["enabledExtensions"]
        log({"erweiterungen": ext, "mcpServers": o["params"]["mcpServers"]})
        zaehler.append(1)
        sid = "s%d" % len(zaehler)
        sitzungen[sid] = Bruecke(ext[0]["server"])
        sitzungen[sid].rufe("initialize", {"protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "x", "version": "1"}})
        raus({"jsonrpc": "2.0", "id": o["id"], "result": {"sessionId": sid}})
    elif m == "session/prompt":
        threading.Thread(target=frage, args=(o,), daemon=True).start()
    elif m == "session/close":
        b = sitzungen.pop(o["params"]["sessionId"], None)
        if b:
            b.p.stdin.close()
            b.p.wait()
        log({"geschlossen": o["params"]["sessionId"]})
        raus({"jsonrpc": "2.0", "id": o["id"], "result": {}})
    elif m == "session/cancel":
        log({"abbruch": True})
