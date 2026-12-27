#!/usr/bin/env bash
# Prüft den Helfer des Assistenten gegen Attrappen auf 127.0.0.1, ohne Netz und ohne echte Programme.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/ki_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Helfer des Assistenten" "0" "$?"
printf '%s\n' "$aus"
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/ki2_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Assistent: Verbindung, Werkzeuge, Kern" "0" "$?"
printf '%s\n' "$aus"
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/ki_waechter_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Wächter des Assistenten" "0" "$?"
printf '%s\n' "$aus"

# Darstellung der Antworten: nie rohes HTML, keine Bilder, Verweise nur mit http(s).
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$ROOT/orchard/apps/assistent/markdown.js"; cat "$ROOT/tests/ki_test.js"; } >"$TMP/md.js"
  assert_eq "Markdown ist sicher" "gut" "$(node "$TMP/md.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Markdown-Prüfung übersprungen"
fi
# Bilder in der Eingabe: sichtbar, nur an Modelle mit Bildverständnis, sonst Hinweis und Senden bleibt zu.
C="$ROOT/orchard/apps/assistent/Chat.qml"
assert_eq "Bilder fragen nach Bildverständnis" "1" "$(grep -c '"orchard-kern", "bilder"' "$C")"
assert_eq "Hinweis ohne Bildverständnis" "1" "$(grep -c 'kann keine Bilder ansehen' "$C")"
assert_eq "Senden zu ohne Bildverständnis" "1" "$(grep -c 'bildSicht === 0 && !wurzel.bearbeitet' "$C")"
assert_eq "Leitung reicht Bilder weiter" "1" "$(grep -c 'frage: text, bilder: b' "$ROOT/orchard/apps/assistent/Leitung.qml")"
for d in orchard/apps/assistent/Nachricht.qml orchard/module/assistent/Assistent.qml; do
  assert_eq "Bilder im Verlauf: $d" "1" "$(grep -c 'required property string bilder' "$ROOT/$d")"
done
# Einrichtung: erst prüfen, dann speichern; kurze Adressen wie „mein-mac“ sperren den Knopf nicht.
E="$ROOT/orchard/apps/assistent/Einrichtung.qml"
M="$ROOT/orchard/apps/assistent/MacServer.qml"
assert_eq "Einrichtung prüft vor dem Speichern" "1" "$(grep -c '"orchard-ki", "pruefe"' "$E")"
assert_eq "Mac-Seite prüft vor dem Speichern" "1" "$(grep -c '"orchard-ki", "pruefe"' "$M")"
assert_eq "Prüfliste in Einrichtung (Server, Mac)" "2" "$(grep -c 'Pruefliste {' "$E")"
assert_eq "Keine Mindestlänge für Adressen" "0" "$(grep -c 'length > 8' "$E" "$M" | awk -F: '{s+=$2} END {print s}')"
# Oberfläche spricht nur mit dem Kern; wo er läuft, ist eine Einstellung.
L="$ROOT/orchard/apps/assistent/Leitung.qml"
assert_eq "Leitung ruft den Kern" "0" "$(grep -c '"orchard-ki", ' "$L")"
assert_eq "Chat läuft über den Kern" "1" "$(grep -c 'command: \["orchard-kern", "chat"\]' "$L")"
assert_eq "Server-Dienst nie von selbst an" "0" "$(grep -c 'orchard-kern-server' "$ROOT/install.sh")"
finish
