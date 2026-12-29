#!/usr/bin/env bash
# Prüft bin/orchard-fotos in Temp-Ordnern (Attrappen statt echter Paketverwaltung, kein Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-fotos ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-fotos" ] && echo ja)"
aus="$(python3 "$ROOT/tests/fotos_test.py" 2>&1)"
code=$?
assert_eq "fotos_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
# fo10: neue Einstellungen mit Vorgabe und Zeile in den Einstellungen, Bausteine der App vorhanden
for w in sortierung ordnerLeiste zeitleiste filmstreifen; do
  assert_eq "Vorgabe fotos.$w" "ja" "$(python3 -c "import json,sys;print('ja' if '$w' in json.load(open('$ROOT/orchard/standard.json'))['fotos'] else 'nein')")"
  assert_eq "Einstellungszeile fotos.$w" "1" "$(grep -c "w: \"fotos.$w\"" "$ROOT/orchard/module/einstellungen/Seiten.qml")"
done
F="$ROOT/orchard/apps/fotos"
assert_eq "Raster: Tastatur und Zeitleiste" "2" "$(grep -cE 'function (bewege|springe)\(' "$F/Raster.qml")"
assert_eq "Betrachter: Filmstreifen und Stile" "2" "$(grep -cE 'id: film_$|readonly property var stile' "$F/Ansicht.qml")"
assert_eq "Fotos: Suche, Ordner, Umbenennen" "3" "$(grep -cE 'function (treffer|umbenennen)\(|readonly property var ordnerListe' "$F/Fotos.qml")"
assert_eq "Typo-Skala statt fester Titelgrößen" "0" "$(grep -cE 'groesse: Optik\.gross \+' "$F"/*.qml "$ROOT/orchard/fotos.qml" | awk -F: '{s+=$2} END{print s}')"
finish
