#!/usr/bin/env bash
# Prüft die Rechnungen hinter Kontrollzentrum und Bildschirmrändern (Raster, Fühlerdicke, Nachsicht).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$ROOT/orchard/module/schnellzugriff/raster.js" "$ROOT/orchard/module/raender/rand.js"; cat "$ROOT/tests/schnellzugriff_test.js"; } >"$TMP/t.js"
  assert_eq "Raster und Ränder rechnen richtig" "gut" "$(node "$TMP/t.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
# Mitteilungen gehören nicht mehr ins Kontrollzentrum.
assert_eq "keine Mitteilungsliste im Schnellzugriff" "" "$(grep -rln 'Mitteilungen.verlauf' "$ROOT/orchard/module/schnellzugriff" || true)"
# Jede Unterseite, die eine Kachel nennt, gibt es.
while IFS= read -r s; do
  assert_eq "Unterseite $s" "ja" "$(grep -q "$s: \"" "$ROOT/orchard/module/schnellzugriff/Schnellzugriff.qml" && echo ja || echo nein)"
done < <(grep -oE 'seite: "[a-z]+"' "$ROOT/orchard/module/schnellzugriff/Katalog.qml" | cut -d'"' -f2 | sort -u)
finish
