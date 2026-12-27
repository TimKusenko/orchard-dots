#!/usr/bin/env bash
# Prüft die Dateien auf dem Schreibtisch (orchard/module/hintergrund/Schreibtisch.qml): Einstellungen, Laden nur bei Bedarf,
# keine Programme, kein eigener Dauerprozess, Ordner über orchard-ordner.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
S="$ROOT/orchard/module/hintergrund/Schreibtisch.qml"
H="$ROOT/orchard/module/hintergrund/Hintergrund.qml"
E="$ROOT/orchard/module/einstellungen/Seiten.qml"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT

assert_file "$S"
wert() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1]))["schreibtisch"]; print(json.dumps(d[sys.argv[2]]))' "$ROOT/orchard/standard.json" "$1"; }
assert_eq "Vorgabe schreibtisch.symbole" "true" "$(wert symbole)"
assert_eq "Vorgabe schreibtisch.groesse" '"mittel"' "$(wert groesse)"
assert_eq "Vorgabe schreibtisch.orte" "{}" "$(wert orte)"
for k in schreibtisch.symbole schreibtisch.groesse; do
  assert_eq "Einstellung $k zweisprachig in Seiten.qml" "1" "$(grep -c "w: \"$k\".*de: .*en: " "$E")"
done
# Lädt nur, wenn eingeschaltet, und nur auf dem ersten Bildschirm.
assert_eq "Loader hängt am Schalter" "1" "$(grep -c 'active: Einstellungen.wert("schreibtisch.symbole", true) && fenster.screen === Quickshell.screens\[0\]' "$H")"
assert_eq "Menü/Eingabe im eigenen Fenster nur bei Bedarf" "1" "$(grep -c 'active: wurzel.ueberOffen' "$S")"
assert_eq "Hintergrund nimmt keine Tasten" "0" "$(grep -c 'keyboardFocus' "$H")"
# Keine Programme, kein Dauerprozess, keine schnellen Dauer-Timer.
assert_eq "Startereinträge bleiben weg" "1" "$(grep -c '\\.desktop\$/i.test' "$S")"
assert_eq "Ordner wird ohne Prozess beobachtet" "1" "$(grep -c 'FolderListModel {' "$S")"
assert_eq "kein orchard-dateien beobachte" "0" "$(grep -c '"beobachte"' "$S")"
# Einziger wiederholender Timer: kurzes Warten auf die Fenstergröße beim Öffnen eines Menüs (höchstens 1 s).
assert_eq "kein Dauer-Timer" "1" "$(grep -c 'repeat: true' "$S")"
assert_eq "Warten ist begrenzt" "1" "$(grep -c '++versuche > 60' "$S")"
assert_eq "Ordnername aus orchard-ordner" "1" "$(grep -c '"orchard-ordner", "DESKTOP"' "$S")"
# Aufträge an orchard-dateien nur mit JSON über stdin.
assert_eq "orchard-dateien nur mit -" "" "$(grep -o '"orchard-dateien", "[a-z-]*", "[^"]*"' "$S" | grep -v '"-"$' || true)"
# Rechtsklickmenü: Neuer Ordner, Einfügen, Aufräumen.
for t in "Neuer Ordner …" "Einfügen" "Aufräumen" "In den Papierkorb" "Umbenennen …"; do
  assert_eq "Menüpunkt $t" "1" "$(grep -c "Sprache.t(\"$t\"" "$S")"
done
# orchard-ordner legt den Schreibtisch an (deutscher Name ohne user-dirs).
mkdir -p "$TMP/heim"
p="$(env -u XDG_CONFIG_HOME HOME="$TMP/heim" ORCHARD_LANG=de python3 "$ROOT/bin/orchard-ordner" DESKTOP --anlegen)"
assert_eq "Schreibtisch-Ordner" "$TMP/heim/Schreibtisch" "$p"
assert_eq "Schreibtisch angelegt" "ja" "$([ -d "$TMP/heim/Schreibtisch" ] && echo ja || echo nein)"
finish
