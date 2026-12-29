#!/usr/bin/env bash
# Prüft den Rechner: Runden der Einheiten, Tastenbild ohne feste Farben.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
R="$ROOT/orchard/apps/rechner"
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$R/Runden.js"; cat "$ROOT/tests/rechner_test.js"; } >"$TMP/t.js"
  assert_eq "Einheiten auf 4 Stellen gerundet" "gut" "$(node "$TMP/t.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
assert_eq "Tasten ohne feste Farben" "" "$(grep -nE '"#[0-9a-fA-F]{3,8}"' "$R/Taste.qml" "$R/Rechner.qml" || true)"
assert_eq "Energie und Leistung mit eigenen Symbolen" "1" "$(grep -c '"Leistung", "Power", "electric_meter"' "$R/Einheiten.qml")"
assert_eq "Einheiten nutzen knapp()" "ja" "$(grep -q 'Runden.knapp\|Rechnen.kurz' "$R/Einheiten.qml" && echo ja || echo nein)"
# Welle 6: Währungen (EZB-Kurse, einmal am Tag, zwischengespeichert), zweite Belegung, schöne Rechenzeichen
assert_eq "Währungen von frankfurter.dev" "1" "$(grep -c 'api.frankfurter.dev/v1/latest' "$R/Einheiten.qml")"
assert_eq "Kurse höchstens zweimal am Tag" "1" "$(grep -c '12 \* 3600000' "$R/Einheiten.qml")"
assert_eq "Kurse zwischengespeichert" "1" "$(grep -c 'rechner-kurse.json' "$R/Einheiten.qml")"
assert_eq "zweite Belegung" "1" "$(grep -c '\["sin⁻¹", "asin("\]' "$R/Rechner.qml")"
# Welle 10: sichere Auswertung (ohne eval), Programmierer-Modus mit 64 Bit, Formate, Fehlergründe
assert_eq "kein eval im Rechner" "" "$(grep -nE '\beval\(|new Function|Qt\.createQmlObject' "$R"/*.js "$R"/*.qml || true)"
if command -v node >/dev/null 2>&1; then
  {
    echo 'const Treffer = (function () {'
    sed '/^\.pragma/d;/^\.import/d' "$ROOT/orchard/module/suche/Treffer.js"
    echo 'return { rechne: rechne, stellen: stellen }; })();'
    sed '/^\.pragma/d' "$R/Runden.js"
    echo 'const Runden = { knapp: knapp };'
    sed '/^\.pragma/d;/^\.import/d' "$R/Rechnen.js"
    echo '(function () {'
    sed '/^\.pragma/d' "$R/Programmierer.js"
    echo 'globalThis.prechne = rechne; globalThis.ptext = text; globalThis.pkippe = kippe; })();'
    cat "$ROOT/tests/rechner_rechnen_test.js"
  } >"$TMP/r.js"
  assert_eq "Rechnen, Formate und Programmierer" "gut" "$(node "$TMP/r.js" 2>&1 | tail -n 12)"
fi
finish
