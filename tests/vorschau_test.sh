#!/usr/bin/env bash
# Prüft bin/orchard-vorschau (Python-Tests in Temp-Ordnern, Attrappen statt echter Aufnahme/Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-vorschau ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-vorschau" ] && echo ja)"
aus="$(python3 "$ROOT/tests/vorschau_test.py" 2>&1)"
code=$?
assert_eq "vorschau_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep -E '^(Ran |OK)'; else printf '%s\n' "$aus" | tail -60; fi
# Einbau: App, Starter, Symbol, Standard für PDF, Einstellungen
O="$ROOT/orchard"
for a in vorschau aufnahme; do
  assert_file "$O/$a.qml"
  assert_eq "$a nutzt AppFenster" "ja" "$(grep -q 'AppFenster {' "$O/$a.qml" && echo ja || echo nein)"
  assert_eq "orchard-app kennt $a" "1" "$(grep -c "| $a" "$ROOT/bin/orchard-app" | sed 's/^[1-9][0-9]*$/1/')"
  assert_file "$ROOT/menue/orchard-$a.desktop"
  assert_file "$ROOT/menue/symbole/orchard-$a.svg"
  assert_eq "Menüleiste kennt $a" "1" "$(grep -c "\"$a\"" "$O/module/leiste/teile/TeilAppmenue.qml" | sed 's/^[1-9][0-9]*$/1/')"
  assert_eq "Einstellungsseite $a" "1" "$(grep -c "{ id: \"$a\", symbol:" "$O/module/einstellungen/Seiten.qml")"
done
assert_eq "Vorschau öffnet PDFs" "1" "$(grep -c '^MimeType=application/pdf;' "$ROOT/menue/orchard-vorschau.desktop")"
assert_eq "Installation macht Vorschau zum PDF-Standard" "1" "$(grep -c 'orchard-vorschau.desktop application/pdf' "$ROOT/install.sh")"
for p in poppler python-pypdf; do assert_eq "Paket $p" "1" "$(grep -cE "^$p( |$)" "$ROOT/packages/pacman.txt")"; done
assert_eq "Tasten nutzen orchard-aufnahme" "0" "$(grep -c '"orchard-foto ' "$O/tasten.json")"
assert_eq "kein Aufruf von orchard-foto mehr in der Oberfläche" "" "$(grep -rln '"orchard-foto"' "$O" || true)"
# Schließen mit ungesicherten Änderungen: gemeinsamer Weg in AppFenster, Vorschau nutzt ihn.
AF="$O/bausteine/AppFenster.qml"
assert_file "$O/apps/gemeinsam/Schliessfrage.qml"
assert_eq "AppFenster fängt den Schließwunsch des Fenstermanagers ab" "ja" "$(grep -q 'onClosed: if (ungesichert)' "$AF" && grep -q 'fenster.visible = true' "$AF" && echo ja)"
assert_eq "Roter Knopf fragt über AppFenster" "ja" "$(grep -q 'onSchliessen: fenster.schliessen()' "$AF" && grep -q 'eigenesSchliessen: true' "$AF" && echo ja)"
assert_eq "Beenden im Menü fragt" "ja" "$(grep -A2 'id === "app.beenden"' "$AF" | grep -q 'fenster.schliessen()' && echo ja)"
assert_eq "Nach dem Sichern zu, nach Abbruch offen" "ja" "$(grep -q 'if (!ungesichert && _nachSichern)' "$AF" && grep -q '_nachSichern = false' "$AF" && echo ja)"
assert_eq "Vorschau meldet ungesicherte Änderungen" "ja" "$(grep -q 'ungesichert: vorschau.geaendert' "$O/vorschau.qml" && grep -q 'onSichernGewuenscht: vorschau.sichern' "$O/vorschau.qml" && echo ja)"
assert_eq "Sichern-Abbruch wird gemeldet (PDF, Bild)" "ja" "$(grep -q 'wurzel.sichernAbgebrochen()' "$O/apps/vorschau/Vorschau.qml" && grep -q 'wurzel.vorschau.sichernAbgebrochen()' "$O/apps/vorschau/BildTeil.qml" && echo ja)"
assert_eq "Schließfrage zweisprachig mit drei Wegen" "3" "$(grep -cE 'Sprache.t\("(Nicht sichern|Abbrechen|Sichern)"' "$O/apps/gemeinsam/Schliessfrage.qml")"
# Welle 10: Seitenleiste mit Reitern, Seitenfeld, Leseposition, Export, Informationen
V="$O/apps/vorschau"
assert_file "$V/Seitenleiste.qml"
assert_file "$V/Seitenfeld.qml"
assert_eq "Seitenleiste baut nur den gezeigten Reiter" "ja" "$(grep -q 'sourceComponent: wurzel.aktiv === "inhalt"' "$V/Seitenleiste.qml" && echo ja)"
for r in seiten inhalt treffer notizen; do
  assert_eq "Reiter $r" "1" "$(grep -c "\[\"$r\", " "$V/Seitenleiste.qml" | sed 's/^[1-9][0-9]*$/1/')"
done
assert_eq "Miniaturen: Mehrfachauswahl und Treffermarken" "ja" "$(grep -q 'waehleSeite(zeile.index, m.modifiers)' "$V/Miniaturen.qml" && grep -q 'trefferJeSeite' "$V/Miniaturen.qml" && echo ja)"
assert_eq "Sammelaktionen wirken auf die Auswahl" "ja" "$(grep -q 'function seitenFuer' "$V/Vorschau.qml" && grep -q 'wurzel.dreheSeiten(l, 90)' "$V/Vorschau.qml" && grep -q 'wurzel.loescheSeiten(l)' "$V/Vorschau.qml" && echo ja)"
assert_eq "Export und Informationen erst bei Bedarf gebaut" "2" "$(grep -cE 'id: (export|info)Lader' "$V/Vorschau.qml")"
assert_eq "Leseposition nur über eine Pause gesichert (kein Dauer-Takt)" "0" "$(cat "$V/Vorschau.qml" "$V/Seitenleiste.qml" "$V/Seitenfeld.qml" "$V/Miniaturen.qml" | grep -c 'repeat: true')"
assert_eq "Helfer kennt inhalt und export" "ja" "$(grep -q '"inhalt": inhalt, "export": export' "$ROOT/bin/orchard-vorschau" && echo ja)"
assert_eq "Menü: Gehe zu Seite, Informationen, Export für PDF" "ja" "$(grep -q 'id: "gehe"' "$O/vorschau.qml" && grep -q 'id: "info"' "$O/vorschau.qml" && grep -q 'aus: vorschau.art === ""' "$O/vorschau.qml" && echo ja)"
for k in leisteBreite position seitenfeld trefferLeiste exportDpi; do
  assert_eq "Vorgabe vorschau.$k" "ja" "$(python3 -c "import json,sys; sys.exit(0 if '$k' in json.load(open('$O/standard.json'))['vorschau'] else 1)" && echo ja)"
  assert_eq "Einstellungszeile vorschau.$k" "1" "$(grep -c "w: \"vorschau.$k\"" "$O/module/einstellungen/Seiten.qml")"
done
assert_eq "Vorschau nutzt die Typo-Skala statt fester Größen" "0" "$(grep -c 'groesse: Optik\.' "$V"/*.qml "$O/vorschau.qml" | awk -F: '{s+=$2} END{print s}')"
finish
