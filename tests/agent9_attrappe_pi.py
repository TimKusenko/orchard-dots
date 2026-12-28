#!/usr/bin/env python3
"""Attrappe des Pi-Motors für agent9_test.py: spricht den RPC-Modus (JSON-Zeilen) wie der echte.

Bei jedem prompt startet sie die Brücke aus mcp.json, ruft orchard__app_finden auf und antwortet mit
der ersten Zeile des Ergebnisses. Argumente und Abläufe stehen in $HOME/../pi.log.
"""
import json
import os
import subprocess
import sys

LOG = os.path.join(os.path.dirname(os.environ.get("HOME", "/tmp")), "pi.log")


def log(o):
    with open(LOG, "a") as f:
        f.write(json.dumps(o) + "\n")


def raus(o):
    sys.stdout.write(json.dumps(o) + "\n")
    sys.stdout.flush()


argv = sys.argv[1:]
ordner = argv[argv.index("--agent-dir") + 1]
log({"argv": argv})
server = json.load(open(os.path.join(ordner, "mcp.json")))["mcpServers"]["orchard"]
modelle = json.load(open(os.path.join(ordner, "models.json")))
log({"models": modelle})


def bruecke_rufe(p, n, methode, werte):
    p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": n, "method": methode, "params": werte}) + "\n").encode())
    p.stdin.flush()
    return json.loads(p.stdout.readline())


for z in sys.stdin:
    o = json.loads(z)
    if o.get("type") != "prompt":
        raus({"type": "response", "command": o.get("type"), "success": True})
        continue
    log({"prompt": o["message"][:200]})
    raus({"type": "response", "command": "prompt", "success": True})
    b = subprocess.Popen([server["command"]] + server["args"], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    bruecke_rufe(b, 1, "initialize", {"protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "pi", "version": "1"}})
    namen = [w["name"] for w in bruecke_rufe(b, 2, "tools/list", {})["result"]["tools"]]
    erg = bruecke_rufe(b, 3, "tools/call", {"name": "orchard__app_finden", "arguments": {"begriff": "sport"}})["result"]
    b.stdin.close()
    b.wait(10)
    text = erg["content"][0]["text"] if erg.get("content") else ""
    log({"werkzeuge": len(namen), "ergebnis": text[:300]})
    raus({"type": "message_update", "assistantMessageEvent": {"type": "text_delta", "contentIndex": 0, "delta": "Pi sagt: " + text.splitlines()[0]}})
    raus({"type": "agent_end", "messages": [], "willRetry": False})
    raus({"type": "agent_settled", "aborted": False})
