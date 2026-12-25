#!/usr/bin/env bash
# Prüft Schriftwahl, Einstellungssuche und Animationsstil (Einstellungen → Schrift, Bewegung).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
E="$ROOT/orchard/module/einstellungen"
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$E/finden.js"; cat "$ROOT/tests/optik_test.js"; } >"$TMP/t.js"
  assert_eq "Schriften und Suche rechnen richtig" "gut" "$(node "$TMP/t.js" 2>&1)"
  { sed '/^\.pragma/d' "$ROOT/orchard/dienste/tageszeit.js"; cat <<'JS'; } >"$TMP/z.js"
const um = (h, m) => new Date(2026, 11, 24, h, m);
const jetzt = um(12, 0).getTime();
const frisch = { zeit: jetzt - 3600000, auf: "08:01", unter: "16:20" };
const f = [
  [dunkel(um(6, 59), null), true], [dunkel(um(7, 0), null), false], [dunkel(um(18, 59), null), false], [dunkel(um(19, 0), null), true],
  [JSON.stringify(sonne(frisch, jetzt)), "[481,980]"],
  [dunkel(um(7, 30), sonne(frisch, jetzt)), true], [dunkel(um(8, 1), sonne(frisch, jetzt)), false], [dunkel(um(16, 20), sonne(frisch, jetzt)), true],
  [sonne({ zeit: jetzt - 8 * 86400000, auf: "08:01", unter: "16:20" }, jetzt), null],
  [sonne({ zeit: jetzt, auf: "kaputt", unter: "16:20" }, jetzt), null], [sonne({ zeit: jetzt, auf: "17:00", unter: "16:20" }, jetzt), null],
  [sonne(null, jetzt), null], [minuten("25:00"), -1]];
const i = f.findIndex(([ist, soll]) => ist !== soll);
console.log(i < 0 ? "gut" : "Fall " + i + ": " + f[i][0]);
JS
  assert_eq "Modus automatisch rechnet richtig" "gut" "$(node "$TMP/z.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
# Jede neue Art hat ihre Datei, jede Bau-Datei gibt es.
for d in Schriftwahl Schieber Segment BewegungsProbe; do
  assert_file "$E/$d.qml"
done
while IFS= read -r d; do
  assert_file "$E/$d.qml"
done < <(grep -oE 'datei: "[A-Za-z]+"' "$E/Seiten.qml" | cut -d'"' -f2 | sort -u)
# Animationsstil: alle vier Werte in Einstellungen und Bewegung, Vorgabe normal.
for s in aus dezent normal verspielt; do
  assert_eq "Stil $s in Bewegung.qml" "ja" "$(grep -q "\"$s\"" "$ROOT/orchard/dienste/Bewegung.qml" && echo ja || echo nein)"
  assert_eq "Stil $s in Seiten.qml" "ja" "$(grep -q "\[\"$s\", " "$E/Seiten.qml" && echo ja || echo nein)"
done
assert_eq "Vorgabe Animation" "normal" "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["optik"]["animation"])' "$ROOT/orchard/standard.json")"
# Seitenfarben nur über SeitenSymbol (folgt einstellungen.symbolStil farbig/einfarbig), nie fest im Fenster.
assert_eq "keine festen Farben im Fenster" "" "$(grep -nE '"#[0-9a-fA-F]{6}"' "$E/SeitenReiter.qml" "$E/Einstellungsfenster.qml" || true)"
assert_eq "Symbolstil schaltet einfarbig" "1" "$(grep -c 'einstellungen.symbolStil' "$E/SeitenSymbol.qml")"
# Schriften nur über Optik, nicht fest eingetragen.
assert_eq "keine feste Schrift in den Einstellungen" "" "$(grep -n 'font.family: "' "$E"/*.qml || true)"
# Festbreit-Schrift in Programmen kommt aus Optik.schriftFest (Einstellung terminal.schrift).
assert_eq "keine feste Festbreit-Schrift in Programmen" "" "$(grep -rn 'JetBrainsMono' "$ROOT/orchard/apps" || true)"
assert_eq "Modus automatisch in den Einstellungen" "ja" "$(grep -q '\["automatisch", "Automatisch", "Automatic"\]' "$E/Seiten.qml" && echo ja || echo nein)"
finish
