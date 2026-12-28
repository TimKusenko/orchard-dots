#!/usr/bin/env bash
# Prüft bin/orchard-laden in Temp-Ordnern (Attrappen statt echter Paketverwaltung, kein Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-laden ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-laden" ] && echo ja)"
aus="$(python3 "$ROOT/tests/laden_test.py" 2>&1)"
code=$?
assert_eq "laden_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
# Rechnen über den Katalog (Suche, Sortierung, Filter) mit node
if command -v node >/dev/null 2>&1; then
  T="$(mktemp -d)"
  { sed '/^\.pragma/d' "$ROOT/orchard/apps/laden/katalog.js"; cat "$ROOT/tests/laden_katalog_test.js"; } >"$T/t.js"
  assert_eq "Katalog rechnet richtig" "gut" "$(node "$T/t.js" 2>&1)"
  rm -rf "$T"
else
  echo "Hinweis: node fehlt – Katalog-Rechnungen übersprungen"
fi
# Oberfläche: Raster virtualisiert, jede neue Einstellung mit Vorgabe und Zeile, Texte zweisprachig
L="$ROOT/orchard/apps/laden"
assert_eq "Kategorien als GridView mit wiederverwendeten Karten" "ja" "$(grep -q '^GridView {' "$L/KatalogSeite.qml" && grep -q 'reuseItems: true' "$L/KatalogSeite.qml" && echo ja)"
assert_eq "Katalog im Hintergrund, Datei direkt gelesen" "ja ja" "$(grep -q '"orchard-laden", "index", "-"' "$L/Laden.qml" && echo ja) $(grep -q 'path: wurzel.katalogDatei' "$L/Laden.qml" && echo ja)"
for k in laden.flathub laden.netz laden.ampel; do
  assert_eq "Zeile für $k" "ja" "$(grep -q "w: \"$k\"" "$ROOT/orchard/module/einstellungen/Seiten.qml" && echo ja)"
  assert_eq "Vorgabe für $k" "ja" "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); a,b=sys.argv[2].split("."); print("ja" if b in d.get(a,{}) else "nein")' "$ROOT/orchard/standard.json" "$k")"
done
assert_eq "Root nur über pkexec pacman -S --needed" "" "$(grep -n 'sudo yay\|sudo paru\|-Rs.*--noconfirm\|--noconfirm.*-R' "$ROOT/bin/orchard-laden" || true)"
finish
