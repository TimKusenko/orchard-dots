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
finish
