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
  assert_eq "Wetterarten, Einrasten und Lage rechnen richtig" "gut" "$(node "$TMP/t.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
# Widgets ab Werk: Uhr, Wetter, Kalender, Musik, System – jede Karte gibt es.
assert_eq "Standard-Widgets" "kalender musik system uhr wetter" "$(python3 -c 'import json,sys;print(" ".join(sorted(w["id"] for w in json.load(open(sys.argv[1]))["widgets"]["liste"])))' "$O/standard.json")"
for w in uhr wetter kalender musik system; do
  assert_eq "Karte $w im Katalog" "ja" "$(grep -q "id: \"$w\"" "$K/Karten.qml" && echo ja || echo nein)"
done
assert_eq "Einrasten in den Einstellungen" "ja" "$(grep -q '"widgets.einrasten"' "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
# Widgets liegen auf dem Schreibtisch fest (Welle 4, wid): kein Ziehen, kein Rechtsklick, kein Kreuz.
W="$O/module/widgets/Widgets.qml"
A="$O/module/einstellungen/WidgetAnordnen.qml"
assert_eq "Schreibtisch ohne Ziehen und Menü" "" "$(grep -nE 'DragHandler|RightButton|TapHandler|MouseArea' "$W" || true)"
assert_eq "Schreibtisch speichert nichts" "" "$(grep -n 'Einstellungen.setze' "$W" || true)"
assert_eq "Schreibtisch und Vorschau rechnen gleich" "2" "$(grep -l 'Masse.masse(' "$W" "$A" | wc -l | tr -d ' ')"
# Anordnen nur in Einstellungen → Widgets: Vorschau mit Raster, Ziehen, Größe, Entfernen, Hinzufügen, Zurücksetzen.
assert_file "$A"
assert_eq "Anordnen-Seite eingetragen" "ja" "$(grep -q 'datei: "WidgetAnordnen"' "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
assert_eq "alte Größenwahl weg" "" "$(grep -rn 'WidgetGroessen' "$O" || true)"
for teil in 'DragHandler' 'Canvas' 'Masse.ablegen(' 'Segment' 'wurzel.entferne(' 'Karten.platz(' 'zuruecksetzen("widgets.liste")' 'sourceSize.width'; do
  assert_eq "Vorschau hat $teil" "ja" "$(grep -qF "$teil" "$A" && echo ja || echo nein)"
done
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
