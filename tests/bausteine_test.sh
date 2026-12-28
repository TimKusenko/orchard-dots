#!/usr/bin/env bash
# Prüft die gemeinsamen Bausteine aller Programme (design10): deckender Inhalt, Seitenleiste folgt der Seite,
# Fokusring, Typo-Skala, Leerzustand – und dass dabei nichts dauerhaft läuft (keine Timer, keine teuren Effekte).
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$REPO/tests/lib.sh"
B="$REPO/orchard/bausteine"
G="$REPO/orchard/apps/gemeinsam"
ja() { "$@" && echo ja || echo nein; }

assert_eq "Inhalt im AppFenster voll deckend" "ja" "$(ja grep -q '        color: Rahmen.inhalt$' "$B/AppFenster.qml")"
assert_eq "kein durchscheinender Inhalt mehr" "" "$(grep -n 'Qt.alpha(Rahmen.inhalt' "$B/AppFenster.qml" || true)"
assert_eq "Seitenleiste scrollt zur gewählten Seite" "ja" "$(ja grep -q 'seitenListe.positionViewAtIndex(i, ListView.Contain)' "$B/AppFenster.qml")"
assert_eq "auch bei neuer Höhe und Anzahl" "2" "$(grep -cE 'on(Count|Height)Changed: fenster._zeigeSeite\(\)' "$B/AppFenster.qml")"
assert_eq "Pfeiltasten wechseln die Seite" "2" "$(grep -c 'fenster._nachbar(' "$B/AppFenster.qml")"
assert_eq "Seitenwechsel abschaltbar" "ja" "$(ja grep -q 'Bewegung.flaechen && !leisteAus' "$B/AppFenster.qml")"
for d in Knopf Schalter Regler Reiter LeistenZeile; do
  assert_eq "$d hat den Fokusring" "1" "$(grep -c 'Fokusring {' "$B/$d.qml")"
  assert_eq "$d ohne dicke Fokuskante" "" "$(grep -n 'border.width: .*activeFocus ? 2' "$B/$d.qml" || true)"
done
assert_eq "Segmente hat den Fokusring" "1" "$(grep -c 'Fokusring {' "$G/Segmente.qml")"
assert_eq "Schrift kennt die Typo-Skala" "ja" "$(ja grep -q 'stufe === "ueberschrift" ? Optik.gross + 4' "$B/Schrift.qml")"
assert_eq "Schrift ohne Objekt je Text" "" "$(grep -n '({' "$B/Schrift.qml" || true)"
assert_eq "Leerzustand nutzt die Skala" "ja" "$(ja grep -q 'stufe: "ueberschrift"' "$G/Leer.qml")"
# Leistung: keine Dauer-Timer, keine Schatten-/Unschärfe-Effekte in Bausteinen, die je Zeile vorkommen.
for d in "$B/Fokusring.qml" "$B/LeistenZeile.qml" "$B/Knopf.qml" "$B/Schalter.qml" "$B/Suchfeld.qml" "$B/Schrift.qml" "$G/Leer.qml"; do
  assert_eq "$(basename "$d") ohne Timer und Effekte" "" "$(grep -nE 'Timer \{|MultiEffect|DropShadow|FastBlur|layer.enabled: true|loops: Animation.Infinite' "$d" || true)"
done
finish
