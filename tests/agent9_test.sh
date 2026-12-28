#!/usr/bin/env bash
# Echter Agent (Welle 9): Absicht, Rückfragen, neue Werkzeuge, Hintergrund-Aufgaben, Motoren, Stimme – nur Attrappen.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/agent9_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Agent Welle 9" "0" "$?"
printf '%s\n' "$aus"
# Rückfrage-Knöpfe in allen drei Ansichten des Gesprächs.
A="$ROOT/orchard/apps/assistent"
assert_eq "Nachricht kennt Antwort-Knöpfe" "1" "$(grep -c 'required property string optionen' "$A/Nachricht.qml")"
assert_eq "Leitung reicht Knöpfe weiter" "2" "$(grep -c 'optionen:' "$A/Leitung.qml")"
for d in "$A/Chat.qml" "$ROOT/orchard/module/eingabe/Eingabe.qml" "$ROOT/orchard/module/assistent/Assistent.qml"; do
  assert_eq "Knopf sendet Antwort: ${d##*/}" "1" "$(grep -c 'onWaehle:' "$d")"
done
finish
