#!/usr/bin/env bash
# Musik-App, Welle 10 (mu10): Jetzt hören, Sender ändern, orchard-musik befehl – und was die Oberfläche
# zusagt: Argumente (auch „quellen“), neue Einstellungen mit Vorgabe und Zeile, Typo-Skala, keine Bindungsschleifen.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
A="$ROOT/orchard/apps/musik"
PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/musik_app_test.py" 2>&1 | tail -n 3
assert_eq "musik_app_test.py" "0" "${PIPESTATUS[0]}"

grep -q 'quellen: "einrichten"' "$ROOT/orchard/musik.qml"
assert_eq "Argument quellen öffnet die Seite Quellen" "0" "$?"
grep -q 'klein === "zufall"' "$ROOT/orchard/musik.qml" && grep -q 'klein.startsWith("suche:")' "$ROOT/orchard/musik.qml"
assert_eq "Argumente zufall und suche:" "0" "$?"
for w in startKopf zuletztGehoert; do
  python3 -c 'import json,sys; sys.exit(0 if json.load(open(sys.argv[1]))["musik"][sys.argv[2]] is True else 1)' "$ROOT/orchard/standard.json" "$w"
  assert_eq "Vorgabe musik.$w" "0" "$?"
  grep -q "w: \"musik.$w\"" "$ROOT/orchard/module/einstellungen/Seiten.qml"
  assert_eq "Einstellung musik.$w hat eine Zeile" "0" "$?"
  grep -q "musik.$w" "$A/Start.qml"
  assert_eq "Start.qml liest musik.$w" "0" "$?"
done
# „serverForm: serverForm“ zeigt auf sich selbst – die Bindungsschleife aus dem Log darf nicht zurückkommen.
assert_eq "keine Selbstbindung von Formularen" "0" "$(grep -cE '(serverForm|radioForm): (serverForm|radioForm)$' "$A/Musik.qml")"
assert_eq "Typo-Skala: keine festen Überschriften mehr" "0" "$(cat "$A"/*.qml | grep -cE 'groesse: Optik\.gross \+ [5-7]$')"
grep -q 'stufe: "grosstitel"' "$A/Start.qml" && grep -q 'stufe: wurzel.schmal ? "titel" : "grosstitel"' "$A/Detail.qml"
assert_eq "Begrüßung und Albumtitel in Stufen" "0" "$?"
grep -q 'Sprache.t("1 Album", "1 album")' "$A/AlbumKachel.qml"
assert_eq "„1 Album“ statt „1 Alben“" "0" "$?"
grep -q 'wurzel.nichts' "$A/Laeuft.qml"
assert_eq "Läuft gerade hat einen Leerzustand" "0" "$?"
grep -q 'radioForm.bearbeite(d)' "$A/Radio.qml"
assert_eq "Sender lassen sich ändern" "0" "$?"
finish
