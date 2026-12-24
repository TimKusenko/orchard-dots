#!/usr/bin/env bash
# Prüft Übersicht, Wetter, Widgets und die Sparsamkeit dort (Welle 2, dash).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
O="$ROOT/orchard"
U="$O/module/uebersicht"
K="$O/module/karten"
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$K/wetterart.js"; sed '/^\.pragma/d' "$O/module/widgets/einrasten.js"; cat "$ROOT/tests/dash_test.js"; } >"$TMP/t.js"
  assert_eq "Wetterarten und Einrasten rechnen richtig" "gut" "$(node "$TMP/t.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
# Widgets ab Werk: Uhr, Wetter, Kalender, Musik, System – jede Karte gibt es.
assert_eq "Standard-Widgets" "kalender musik system uhr wetter" "$(python3 -c 'import json,sys;print(" ".join(sorted(w["id"] for w in json.load(open(sys.argv[1]))["widgets"]["liste"])))' "$O/standard.json")"
for w in uhr wetter kalender musik system; do
  assert_eq "Karte $w im Katalog" "ja" "$(grep -q "id: \"$w\"" "$K/Karten.qml" && echo ja || echo nein)"
done
assert_eq "Einrasten in den Einstellungen" "ja" "$(grep -q '"widgets.einrasten"' "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
# Größe je Widget: klein/mittel/groß, Verschieben behält sie, Wahl in Einstellungen und per Rechtsklick.
W="$O/module/widgets/Widgets.qml"
assert_eq "Größen-Faktoren" "ja" "$(grep -q 'faktoren: ({ klein: 0.8, mittel: 1, gross: 1.25 })' "$W" && echo ja || echo nein)"
assert_eq "Verschieben behält die Größe" "ja" "$(grep -q 'Object.assign({}, w, { x: x, y: y })' "$W" && echo ja || echo nein)"
assert_eq "Größenwahl per Rechtsklick" "ja" "$(grep -q 'fenster.groesse(teil.modelData.id' "$W" && echo ja || echo nein)"
assert_eq "Größe in den Einstellungen" "ja" "$(grep -q 'datei: "WidgetGroessen"' "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
# Alle Reiter gleich hoch, Reiter heißt Übersicht.
assert_eq "feste Höhe der Übersicht" "ja" "$(grep -q 'readonly property int inhaltHoehe: 500' "$U/Uebersicht.qml" && echo ja || echo nein)"
assert_eq "kein Reiter mit dem Namen Dashboard" "" "$(grep -n 'Sprache.t("Dashboard"' "$U"/*.qml || true)"
# Keine Fremdfarbe: kein gedrehter Farbton, keine festen Farben in der Übersicht.
assert_eq "kein gedrehter Akzent" "" "$(grep -n 'hslHue + 0' "$U"/*.qml || true)"
assert_eq "keine festen Farben in der Übersicht" "" "$(grep -nE '"#[0-9a-fA-F]{6,8}"' "$U"/*.qml || true)"
# Eigene Wettersymbole statt Schriftsymbolen in Übersicht und Karten.
assert_eq "Wetter ohne Schriftsymbole" "" "$(grep -n 'Wetter.symbol(' "$U"/*.qml "$K"/*.qml || true)"
assert_file "$K/WetterSymbol.qml"
# Sparsam: die Platte dreht nur bei laufender Musik, Bögen springen nach dem ersten Füllen.
assert_eq "Platte dreht nur bei Musik" "ja" "$(grep -A6 'RotationAnimator on rotation' "$O/module/musik/Platte.qml" | grep -q 'wurzel.laeuft && Bewegung.an' && echo ja || echo nein)"
assert_eq "kein pausierter Animator" "" "$(grep -n 'paused:' "$O/module/musik/Platte.qml" || true)"
assert_eq "Bogen gleitet nur einmal" "ja" "$(grep -q 'enabled: wurzel._erst' "$U/Bogen.qml" && echo ja || echo nein)"
# Glas: ein geteiltes Bild je Fenster.
assert_eq "Fläche nutzt GlasQuelle" "ja" "$(grep -q 'GlasQuelle.hole' "$O/bausteine/Flaeche.qml" && echo ja || echo nein)"
assert_eq "kein eigenes Bild je Fläche" "" "$(grep -n 'ShaderEffectSource' "$O/bausteine/Flaeche.qml" || true)"
finish
