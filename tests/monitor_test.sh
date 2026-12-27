#!/usr/bin/env bash
# Prüft den Monitor: Fühler/Akku-Rechnung (node), Einbindung in Messung und Leistung, nur lesen aus /sys.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
M="$ROOT/orchard/apps/monitor"
if command -v node >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  { sed '/^\.pragma/d' "$M/Fuehler.js"; cat "$ROOT/tests/monitor_test.js"; } >"$TMP/t.js"
  assert_eq "Fuehler.js: Fühler, Reihenfolge, Akku, Restzeit" "gut" "$(node "$TMP/t.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – Fuehler.js übersprungen"
fi
assert_eq "Fühler nur auf der Seite Leistung" "ja" "$(grep -q 'leistungZeigen: wurzel.seite === "leistung"' "$M/Monitor.qml" && grep -q 'if (wurzel.leistungZeigen && wurzel._schlag++ % 2 === 0)' "$M/Messung.qml" && echo ja)"
assert_eq "Ein grep statt vieler cat" "1" "$(grep -c "grep -sH ''" "$M/Messung.qml")"
assert_eq "Nichts wird nach /sys geschrieben" "" "$(grep -nE '>[[:space:]]*\$S|tee ' "$M/Messung.qml" || true)"
for k in Temperatur Auslagerung Akku; do
  assert_eq "Karte $k" "1" "$(grep -c "titel: Sprache.t(\"$k\"" "$M/Leistung.qml")"
done
assert_eq "Akku-Karte nur mit Akku" "ja" "$(grep -q 'visible: wurzel.akku !== null' "$M/Leistung.qml" && echo ja)"
assert_eq "keine fremden Markennamen" "" "$(grep -rniE 'apple|macos|\bios\b' "$M" || true)"
finish
