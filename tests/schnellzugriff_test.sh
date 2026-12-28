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
# Ohne Kästen (Welle 9): alle Kacheln stehen auf KachelGrund, keine eigene Karte mehr; Hintergrund einstellbar.
S="$ROOT/orchard/module/schnellzugriff"
assert_eq "Kacheln ohne eigene Karte" "" "$(grep -ln '^ *Karte {' "$S"/Kachel[A-Z]*.qml | grep -v KachelGrund || true)"
for k in KachelKnopf KachelRegler KachelAkku KachelMusik; do
  assert_eq "$k nutzt KachelGrund" "1" "$(grep -c 'KachelGrund {' "$S/$k.qml")"
done
assert_eq "Grund ohne Kasten durchsichtig, Fokusring bleibt" "ja ja" "$(grep -q '"transparent"' "$S/KachelGrund.qml" && echo ja) $(grep -q 'border.width: fokus ? 2' "$S/KachelGrund.qml" && echo ja)"
std() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1]))["schnellzugriff"]; print(d[sys.argv[2]])' "$ROOT/orchard/standard.json" "$1"; }
assert_eq "Vorgabe: keine Kästen, wenig Hintergrund" "False 25" "$(std kaesten) $(std deckkraft)"
for w in schnellzugriff.kaesten schnellzugriff.deckkraft; do
  assert_eq "Einstellung $w in Seiten.qml" "1" "$(grep -c "w: \"$w\"" "$ROOT/orchard/module/einstellungen/Seiten.qml")"
done
assert_eq "Kontrollzentrum gibt die Deckkraft an die Fläche" "ja ja" "$(grep -q 'deckung: Math.max(0, Math.min(100, Number(Einstellungen.wert("schnellzugriff.deckkraft"' "$S/Schnellzugriff.qml" && echo ja) $(grep -q 'festeDeckung: fenster.deckung >= 0' "$ROOT/orchard/bausteine/Klappe.qml" && echo ja)"
finish
