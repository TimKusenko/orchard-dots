#!/usr/bin/env bash
# Prüft bin/orchard-aufnahme (Python-Tests in Temp-Ordnern, Attrappen statt echter Aufnahme/Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-aufnahme ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-aufnahme" ] && echo ja)"
aus="$(python3 "$ROOT/tests/aufnahme_test.py" 2>&1)"
code=$?
assert_eq "aufnahme_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep -E '^(Ran |OK)'; else printf '%s\n' "$aus" | tail -60; fi
# Oberfläche (statisch): Typo-Skala, Werkzeuge, Sicherungsfrage, Countdown, Leiste, Einstellungen
A="$ROOT/orchard/apps/aufnahme/Aufnahme.qml"
F="$ROOT/orchard/aufnahme.qml"
S="$ROOT/orchard/module/einstellungen/Seiten.qml"
ja() { "$@" >/dev/null 2>&1 && echo ja || echo nein; }
assert_eq "App nutzt die Typo-Skala" "ja" "$(ja grep -q 'stufe: "ueberschrift"' "$A")"
assert_eq "keine festen groesse: Optik.gross mehr in der App" "0" "$(grep -c 'groesse: Optik.gross' "$A")"
for w in pfeil linie rechteck text markieren stift unkenntlich zuschneiden; do
  assert_eq "Werkzeug $w" "ja" "$(ja grep -q "werkzeuge: \[.*\"$w\"" "$A")"
done
assert_eq "Vier Orte inkl. Wie zuletzt" "ja" "$(ja grep -q '\["letzter", "history"' "$A")"
assert_eq "Verlauf nach Tagen" "ja" "$(ja grep -q 'function baueZeilen' "$A")"
assert_eq "Filter Alle/Fotos/Videos" "ja" "$(ja grep -q 'aufnahme.filter' "$A")"
assert_eq "Schnellknöpfe nur unter der Maus" "ja" "$(ja grep -q 'active: schwebe.hovered' "$A")"
assert_eq "GIF aus dem Video" "ja" "$(ja grep -q '"orchard-aufnahme", "gif", "-"' "$A")"
assert_eq "Mikrofon-Wahl über geraete" "ja" "$(ja grep -q '"orchard-aufnahme", "geraete"' "$A")"
assert_eq "Ungesicherte Markierungen fragen beim Schließen" "ja" "$(ja grep -q 'ungesichert: inhalt.bearbeitet' "$F")"
assert_eq "Countdown-Fenster" "ja" "$(ja grep -q 'wurzel.modus === "zaehler"' "$F")"
assert_eq "Countdown-Abbruch legt die Marke an" "ja" "$(ja grep -q 'orchard-aufnahme-abbruch' "$F")"
assert_eq "Leiste kann verwerfen" "ja" "$(ja grep -q '"orchard-aufnahme", "verwerfen"' "$F")"
assert_eq "Vorschaubild kann behalten" "ja" "$(ja grep -q '"orchard-aufnahme", "behalten"' "$F")"
assert_eq "Vorschaubild-Dauer aus der Einstellung" "ja" "$(ja grep -q 'ORCHARD_VORSCHAU_DAUER' "$F")"
# Dauer-Timer nur in den kurzlebigen Fenstern (Leiste, Countdown)
assert_eq "kein Dauer-Timer in der App" "0" "$(grep -c 'running: true' "$A")"
for k in ziel nachher vorschauDauer mikro; do
  assert_eq "Vorgabe aufnahme.$k" "ja" "$(python3 -c "import json,sys; sys.exit(0 if '$k' in json.load(open('$ROOT/orchard/standard.json'))['aufnahme'] else 1)" && echo ja || echo nein)"
  assert_eq "Zeile aufnahme.$k" "1" "$(grep -c "w: \"aufnahme.$k\"" "$S")"
done
finish
