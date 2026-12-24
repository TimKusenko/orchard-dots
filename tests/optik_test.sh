#!/usr/bin/env bash
# Prüft Schriftwahl, Einstellungssuche und Animationsstil (Einstellungen → Schrift, Bewegung).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
E="$ROOT/orchard/module/einstellungen"
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$E/finden.js"; cat "$ROOT/tests/optik_test.js"; } >"$TMP/t.js"
  assert_eq "Schriften und Suche rechnen richtig" "gut" "$(node "$TMP/t.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
# Jede neue Art hat ihre Datei, jede Bau-Datei gibt es.
for d in Schriftwahl Schieber Segment BewegungsProbe; do
  assert_file "$E/$d.qml"
done
while IFS= read -r d; do
  assert_file "$E/$d.qml"
done < <(grep -oE 'datei: "[A-Za-z]+"' "$E/Seiten.qml" | cut -d'"' -f2 | sort -u)
# Animationsstil: alle vier Werte in Einstellungen und Bewegung, Vorgabe normal.
for s in aus dezent normal verspielt; do
  assert_eq "Stil $s in Bewegung.qml" "ja" "$(grep -q "\"$s\"" "$ROOT/orchard/dienste/Bewegung.qml" && echo ja || echo nein)"
  assert_eq "Stil $s in Seiten.qml" "ja" "$(grep -q "\[\"$s\", " "$E/Seiten.qml" && echo ja || echo nein)"
done
assert_eq "Vorgabe Animation" "normal" "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["optik"]["animation"])' "$ROOT/orchard/standard.json")"
# Die Seitenleiste der Einstellungen ist ruhig: keine farbigen Kästchen, keine festen Farben.
assert_eq "keine Seitenfarben im Fenster" "" "$(grep -nE '\.farbe\b|"#[0-9a-fA-F]{6}"' "$E/SeitenReiter.qml" "$E/Einstellungsfenster.qml" || true)"
# Schriften nur über Optik, nicht fest eingetragen.
assert_eq "keine feste Schrift in den Einstellungen" "" "$(grep -n 'font.family: "' "$E"/*.qml || true)"
# Festbreit-Schrift in Programmen kommt aus Optik.schriftFest (Einstellung terminal.schrift).
assert_eq "keine feste Festbreit-Schrift in Programmen" "" "$(grep -rn 'JetBrainsMono' "$ROOT/orchard/apps" || true)"
finish
