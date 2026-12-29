#!/usr/bin/env bash
# Prüft den Monitor: Fühler/Akku- und Speicher-Rechnung (node), Einbindung in Messung und Seiten, nur lesen aus /sys und /proc,
# sparsames Messen (nur sichtbar, Speicher nur auf seiner Seite), Einstellungen.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
M="$ROOT/orchard/apps/monitor"
if command -v node >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  { sed '/^\.pragma/d' "$M/Fuehler.js"; cat "$ROOT/tests/monitor_test.js"; } >"$TMP/t.js"
  assert_eq "Fuehler.js: Fühler, Reihenfolge, Akku, Restzeit" "gut" "$(node "$TMP/t.js" 2>&1)"
  { sed '/^\.pragma/d' "$M/Speicher.js"; cat "$ROOT/tests/monitor_speicher_test.js"; } >"$TMP/s.js"
  assert_eq "Speicher.js: Orchard, andere, System, Ziele, Vorschläge" "gut" "$(node "$TMP/s.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – Fuehler.js und Speicher.js übersprungen"
fi
assert_eq "Fühler nur auf der Seite Leistung" "ja" "$(grep -q 'leistungZeigen: wurzel.seite === "leistung"' "$M/Monitor.qml" && grep -q 'if (wurzel.leistungZeigen && wurzel._schlag++ % 2 === 0)' "$M/Messung.qml" && echo ja)"
assert_eq "Ein grep statt vieler cat" "1" "$(grep -c "grep -sH ''" "$M/Messung.qml")"
assert_eq "Nichts wird nach /sys geschrieben" "" "$(grep -nE '>[[:space:]]*\$S|tee ' "$M/Messung.qml" || true)"
for k in Temperatur Auslagerung Akku; do
  assert_eq "Karte $k" "1" "$(grep -c "titel: Sprache.t(\"$k\"" "$M/Leistung.qml")"
done
assert_eq "Akku-Karte nur mit Akku" "ja" "$(grep -q 'visible: wurzel.akku !== null' "$M/Leistung.qml" && echo ja)"
# Speicher-Seite: eingebunden, misst nur, solange sie offen ist, schreibt nichts
assert_eq "Seite Speicher in der Seitenleiste" "1" "$(grep -c '{ id: "speicher", symbol: "memory"' "$ROOT/orchard/monitor.qml")"
assert_eq "Seite Speicher im Monitor" "ja" "$(grep -q 'SpeicherSeite {' "$M/Monitor.qml" && grep -q 'wurzel.seite === "speicher" ? speicher' "$M/Monitor.qml" && echo ja)"
assert_eq "Speicher nur auf seiner Seite gemessen" "ja" "$(grep -q 'messung.speicherZeigen = true' "$M/SpeicherSeite.qml" && grep -q 'messung.speicherZeigen = false' "$M/SpeicherSeite.qml" && grep -q 'if (wurzel.speicherZeigen && wurzel._speicherSchlag++ % 3 === 0)' "$M/Messung.qml" && echo ja)"
assert_eq "PSS nur gelesen" "1" "$(grep -c "grep -s '^Pss:' /proc/\[0-9\]\*/smaps_rollup" "$M/Messung.qml")"
assert_eq "Systemmessung nur bei sichtbarem Fenster" "ja" "$(grep -q 'System.gebraucht += sichtbar ? 1 : -1' "$M/Messung.qml" && ! grep -q 'System.gebraucht++' "$M/Messung.qml" && echo ja)"
assert_eq "Keine Dauer-Timer außer Platten (30 s, nur sichtbar)" "1" "$(grep -c 'Timer {' "$M"/*.qml | awk -F: '{ n += $2 } END { print n }')"
assert_eq "Messtakt aus den Einstellungen" "1" "$(grep -c 'Einstellungen.wert("monitor.takt"' "$M/Messung.qml")"
for w in takt zielSystem zielLeerlauf; do
  assert_eq "Einstellung monitor.$w beschrieben" "1" "$(grep -c "w: \"monitor.$w\"" "$ROOT/orchard/module/einstellungen/Seiten.qml")"
  assert_eq "Vorgabe monitor.$w" "ja" "$(python3 -c "import json,sys; sys.exit(0 if '$w' in json.load(open('$ROOT/orchard/standard.json'))['monitor'] else 1)" && echo ja)"
done
assert_eq "Monitor-Einstellungen stehen in der Seite System (nicht als eigene Seite)" "ja" "$(grep -E 'w: "monitor.zielLeerlauf"' "$ROOT/orchard/module/einstellungen/Seiten.qml" | grep -q '}] },$' && echo ja)"
assert_eq "Ziele aus den Einstellungen" "2" "$(grep -cE 'Einstellungen.wert\("monitor.ziel(System|Leerlauf)"' "$M/SpeicherSeite.qml")"
assert_eq "Orchard-Fenster schließen über ihre eigene Rückfrage" "1" "$(grep -c '"ipc", "call", "fenster", "menue", "app.beenden"' "$M/Messung.qml")"
assert_eq "Oberfläche lässt sich in Programme nicht beenden" "ja" "$(grep -q 'x.eigen = !x.schale' "$M/Messung.qml" && echo ja)"
# Typo-Skala statt fester Größen für Überschriften
assert_eq "keine festen Überschriftgrößen" "" "$(grep -nE 'groesse: (30|Optik\.gross \+ [0-9])' "$M"/*.qml || true)"
assert_eq "Leerzustände über den gemeinsamen Baustein" "4" "$(grep -l 'sourceComponent: G.Leer {' "$M"/*.qml | wc -l | tr -d ' ')"
assert_eq "keine fremden Markennamen" "" "$(grep -rniE 'apple|macos|\bios\b' "$M" || true)"
finish
