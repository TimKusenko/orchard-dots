#!/usr/bin/env bash
# Prüft bin/orchard-passwoerter mit Test-Tresor, Testpasswort und Attrappen (keine echte Zwischenablage).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-passwoerter ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-passwoerter" ] && echo ja)"
aus="$(python3 "$ROOT/tests/passwoerter_test.py" 2>&1)"
code=$?
assert_eq "passwoerter_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep -E '^(Ran |OK)'; else printf '%s\n' "$aus" | tail -60; fi
# Geheimes nie als Argument oder in Ausgaben fürs Log: die App schickt alles über stdin an den Dienst.
assert_eq "App schreibt keine Geheimnisse ins Log" "" \
  "$(grep -rnE 'console\.(log|warn|info|debug)\(.*(passwort|geheim|eingabe)' "$ROOT/orchard/apps/passwoerter" "$ROOT/orchard/passwoerter.qml" 2>/dev/null)"
assert_eq "Passwortfelder verdeckt" "ja" \
  "$(grep -q 'TextInput.Password' "$ROOT/orchard/apps/passwoerter/Passwortfeld.qml" && echo ja)"
assert_eq "Kein Passwort als Prozess-Argument" "" \
  "$(grep -nE 'command: *\[.*(passwort|geheim)' "$ROOT"/orchard/apps/passwoerter/*.qml)"
# Eingebunden wie die anderen Programme
O="$ROOT/orchard"
assert_eq "orchard-app kennt passwoerter" "ja" "$(grep -q '| passwoerter[ )|]' "$ROOT/bin/orchard-app" && echo ja)"
assert_eq "Menüleiste kennt passwoerter" "ja" "$(grep -q '"passwoerter"[],]' "$O/module/leiste/teile/TeilAppmenue.qml" && echo ja)"
assert_file "$ROOT/menue/orchard-passwoerter.desktop"
assert_file "$ROOT/menue/symbole/orchard-passwoerter.svg"
assert_eq "Tastenkürzel Ausfüllen" "ja" "$(grep -q '"ziel": "orchard-app passwoerter ausfuellen"' "$O/tasten.json" && echo ja)"
assert_eq "Pakete eingetragen" "2" "$(grep -cE '^(python-pykeepass|wtype) ' "$ROOT/packages/pacman.txt")"
for w in tresor schluessel sperreMinuten mitBildschirm ablageSekunden ausfuellenEnter altMonate sortierung; do
  assert_eq "Einstellung passwoerter.$w in Seiten.qml" "1" "$(grep -c "w: \"passwoerter.$w\"" "$O/module/einstellungen/Seiten.qml")"
  assert_eq "Vorgabe passwoerter.$w" "ja" "$(python3 -c 'import json,sys; print("ja" if sys.argv[2] in json.load(open(sys.argv[1]))["passwoerter"] else "nein")' "$O/standard.json" "$w")"
done
# Welle 10: Großanzeige vergisst das Passwort, Takte laufen nur bei Bedarf, Typo-Skala statt fester Größen
A="$ROOT/orchard/apps/passwoerter"
assert_eq "Großanzeige leert beim Schließen" "ja" "$(grep -A2 'function zu()' "$A/Grossanzeige.qml" | grep -q 'klartext = ""' && echo ja)"
assert_eq "Großanzeige schließt beim Sperren" "ja" "$(grep -q 'function onOffenChanged' "$A/Grossanzeige.qml" && echo ja)"
assert_eq "Ablage-Takt nur während des Countdowns" "ja" "$(grep -q 'running: wurzel.ablageRest > 0' "$A/Tresor.qml" && echo ja)"
assert_eq "Code-Takt nur auf der Code-Seite" "ja" "$(grep -q 'running: wurzel.codesLive' "$A/Passwoerter.qml" && echo ja)"
assert_eq "Keine festen Größen Optik.gross + n" "" "$(grep -n 'groesse: Optik.gross + [0-9]' "$A"/*.qml | grep -v 'Ausfuellen.qml')"
assert_eq "Sicherheitskopf in der Liste" "ja" "$(grep -q 'sourceComponent: Pruefung' "$A/Passwoerter.qml" && echo ja)"
assert_eq "Helfer gibt keinen Passwort-Hash heraus" "" "$(grep -nE '\"(hash|sha)' "$ROOT/bin/orchard-passwoerter")"
finish
