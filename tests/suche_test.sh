#!/usr/bin/env bash
# Suche (Welle 9): zuerst nur eine schlanke Leiste, Vorschläge beim Tippen (Apps zuerst), Knopf „Alle Apps“ rechts.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$REPO/tests/lib.sh"
S="$REPO/orchard/module/suche/Suche.qml"
Q="$REPO/orchard/module/suche/Quellen.qml"
J="$REPO/orchard/standard.json"

assert_eq "Vorgabe: schlank" "schlank" "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["suche"]["leer"])' "$J")"
assert_eq "Vorgabe: Apps zuerst" "programme" "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["suche"]["gruppen"][0])' "$J")"
assert_eq "Ersatz-Reihenfolge in Quellen: Apps zuerst" "1" "$(grep -c 'ordnung: \["programme", ' "$Q")"
assert_eq "leer nur die Leiste (Höhe = Feld)" "1" "$(grep -c 'hoehe: nurLeiste ? feldHoehe :' "$S")"
assert_eq "darunter nichts, solange leer" "3" "$(grep -c 'visible: !fenster.nurLeiste' "$S")"
assert_eq "Knopf „Alle Apps“ öffnet das große Raster" "ja ja" \
  "$(grep -q 'Flaechen.oeffne("programme");' "$S" && echo ja) $(grep -q 'onGedrueckt: fenster.alleApps()' "$S" && echo ja)"
assert_eq "Knopf zweisprachig beschriftet" "1" "$(grep -c 'text: feld.text === "" ? Sprache.t("Alle Apps", "All apps") : ""' "$S")"
assert_eq "⇥/↓ aus der leeren Leiste führen zu allen Apps" "1" "$(grep -c 'if ((ab || tab) && alleAppsDa)' "$S")"
assert_eq "Einstellung sichtbar (Seiten.qml, zweisprachig mit Hilfe)" "1" "$(grep -c 'w: "suche.leer", art: "wahl".*hde: .*hen: ' "$REPO/orchard/module/einstellungen/Seiten.qml")"
finish
