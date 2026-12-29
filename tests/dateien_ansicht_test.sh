#!/usr/bin/env bash
# Leichter Test der Dateien-App (da10), läuft auch auf dem Mac: Zeitangaben und Gruppen (Datum.js mit node),
# Einstellungen vorhanden, Typo-Skala, Infobereich und seltene Blätter nur bei Bedarf geladen, nichts Teures je Zeile.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
D="$ROOT/orchard/apps/dateien"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ja() { "$@" && echo ja || echo nein; }

if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$D/Datum.js"; cat "$ROOT/tests/dateien_ansicht_test.js"; } >"$TMP/d.js"
  assert_eq "Datum.js: Zeitangaben und Gruppen" "gut" "$(node "$TMP/d.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Datum.js nicht geprüft"
fi

# Jede neue Einstellung hat eine Vorgabe und eine Zeile in den Einstellungen.
for w in infobereich zoomRegler datumRelativ streifen gruppieren; do
  assert_eq "Vorgabe dateien.$w" "ja" "$(ja python3 -c "import json,sys; sys.exit(0 if '$w' in json.load(open('$ROOT/orchard/standard.json'))['dateien'] else 1)")"
  assert_eq "Einstellungszeile dateien.$w" "1" "$(grep -c "w: \"dateien.$w\"" "$ROOT/orchard/module/einstellungen/Seiten.qml")"
done

# Typo-Skala statt fester Schriftgrößen.
assert_eq "keine feste Schriftgröße mehr" "" "$(grep -nE 'groesse: Optik\.(gross|klein)' "$D"/*.qml || true)"
assert_eq "Schrift-Stufen werden genutzt" "ja" "$(ja test "$(grep -c 'stufe: "' "$D"/*.qml | awk -F: '{s+=$2} END {print s}')" -ge 30)"

# Infobereich: nur geladen, wenn er offen ist; Steckbrief erst nach kurzem Warten, einmalig (kein Dauer-Timer).
assert_eq "Infobereich im Loader" "ja" "$(ja grep -q 'active: wurzel.infoAn' "$D/Dateien.qml")"
assert_eq "Infobereich ohne Selbstbezug" "ja" "$(ja grep -q 'ordner: wurzel.offenerOrdner' "$D/Dateien.qml")"
assert_eq "Infobereich ohne wiederholenden Timer" "" "$(grep -nE 'repeat: true|loops: Animation.Infinite' "$D/Info.qml" || true)"
for b in anpassenL eigenschaftenL oeffnenMitL konfliktL wolkeL verbindenL; do
  assert_eq "Blatt $b erst bei Bedarf" "1" "$(grep -c "id: $b\$" "$D/Dateien.qml")"
done
assert_eq "keine direkten Aufrufe der verzögerten Blätter" "" "$(grep -nE '\b(wolke|verbinden|konflikt|oeffnenMit|anpassen|eigenschaften)\.(oeffne|versuche|frage|zeige)\(' "$D/Dateien.qml" || true)"

# Leistung: keine Schatten-/Unschärfe-Effekte und keine Ebenen je Kachel oder Zeile.
assert_eq "Ansicht ohne teure Effekte" "" "$(grep -nE 'MultiEffect|DropShadow|FastBlur|layer.enabled: true' "$D/Ansicht.qml" "$D/Info.qml" "$D/Orte.qml" || true)"
assert_eq "Vorschaubilder ohne Zwischenspeicher" "0" "$(grep -c 'cache: true' "$D/Ansicht.qml" "$D/Info.qml" | awk -F: '{s+=$2} END {print s}')"

# Zweisprachig: neue Oberflächentexte über Sprache.t.
assert_eq "Infobereich zweisprachig" "ja" "$(ja grep -q 'Sprache.t("Informationen", "Information")' "$D/Info.qml")"
assert_eq "Gruppenköpfe zweisprachig" "ja" "$(ja grep -q 'Sprache.t("Letzte 7 Tage", "Previous 7 days")' "$D/Ordner.qml")"

# QML-Syntax (falls qmllint da ist): keine doppelten ids, keine Syntaxfehler.
if command -v qmllint >/dev/null 2>&1; then
  for f in "$D"/*.qml; do
    assert_eq "qmllint $(basename "$f")" "" "$(qmllint "$f" 2>&1 | grep -E '^Error' || true)"
  done
fi
finish
