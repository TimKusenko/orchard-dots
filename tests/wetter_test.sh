#!/usr/bin/env bash
# Prüft das lebendige Wetter (Welle 5, wetter): Himmel-Rechnung, Sparsamkeit, Einstellungen, Einbau.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
O="$ROOT/orchard"
K="$O/module/karten"
U="$O/module/uebersicht"
H="$K/WetterHimmel.qml"
ja() { "$@" >/dev/null 2>&1 && echo ja || echo nein; }
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$K/wetterart.js"; sed '/^\.pragma/d' "$K/himmel.js"; cat "$ROOT/tests/wetter_test.js"; } >"$TMP/t.js"
  assert_eq "Himmel, Hinweise, Wind und UV rechnen richtig" "gut" "$(node "$TMP/t.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
# Shader: Quelle und fertig übersetzte Fassung liegen nebeneinander, die Fassung ist nicht älter als die Quelle.
assert_file "$K/himmel.frag"
assert_file "$K/himmel.frag.qsb"
assert_eq "Shader übersetzt" "ja" "$(ja test ! "$K/himmel.frag" -nt "$K/himmel.frag.qsb")"
assert_eq "Shader im Himmel" "ja" "$(ja grep -q 'himmel.frag.qsb' "$H")"
# Sparsam: kein Dauer-Animator, Bewegung nur bei Sichtbarkeit, nicht gesperrt, mit Stufe und eigener Bildrate.
assert_eq "kein FrameAnimation oder Dauer-Animator" "" "$(grep -nE 'FrameAnimation|loops: *Animation.Infinite|Animator on' "$H" "$K/WetterSymbol.qml" "$K/KarteWetter.qml" "$U/SeiteWetter.qml" "$U/SonnenBogen.qml" || true)"
assert_eq "Takt nur wenn er läuft" "ja" "$(ja grep -q 'running: wurzel.laeuft' "$H")"
for teil in 'visible' 'Flaechen.gesperrt' 'Bewegung.an' 'bewegt' 'bilder > 0'; do
  assert_eq "läuft nur mit $teil" "ja" "$(grep 'readonly property bool laeuft' "$H" | grep -qF "$teil" && echo ja || echo nein)"
done
assert_eq "ohne Grafikkarte nur Verlauf" "ja" "$(ja grep -q 'GraphicsInfo.Software' "$H")"
assert_eq "Uhrzeit nur einmal je Minute" "2" "$(grep -c 'interval: 60000' "$H" "$U/SonnenBogen.qml" | awk -F: '{s+=$2} END {print s}')"
# Einstellungen: Vorgabe und Zeile in den Einstellungen
assert_eq "Vorgabe bewegung.wetter" "voll 15" "$(python3 -c 'import json,sys;b=json.load(open(sys.argv[1]))["bewegung"];print(b["wetter"],b["wetterBilder"])' "$O/standard.json")"
assert_eq "Einstellung Stufe" "ja" "$(ja grep -q 'w: "bewegung.wetter", art: "wahl"' "$O/module/einstellungen/Seiten.qml")"
assert_eq "Einstellung Bildrate" "ja" "$(ja grep -q 'w: "bewegung.wetterBilder"' "$O/module/einstellungen/Seiten.qml")"
assert_eq "Stufen aus, ruhig, voll" "ja" "$(grep 'w: "bewegung.wetter",' "$O/module/einstellungen/Seiten.qml" | grep -qF '[["aus", "Aus", "Off"], ["ruhig", "Ruhig", "Calm"], ["voll", "Voll", "Full"]]' && echo ja || echo nein)"
# Eingebaut: Wetter-Seite, Kachel/Karte, Widget; Symbole bewegen sich im selben Takt.
assert_eq "Himmel auf der Wetter-Seite" "ja" "$(ja grep -q 'WetterHimmel {' "$U/SeiteWetter.qml")"
assert_eq "Himmel in der Wetter-Karte" "ja" "$(ja grep -q 'WetterHimmel {' "$K/KarteWetter.qml")"
assert_eq "Schreibtisch-Widget bewegt sich nur kurz oder unter der Maus" "ja" "$(ja grep -q 'bewegt: !wurzel.aufSchreibtisch || kurz.running || zeiger.hovered' "$K/KarteWetter.qml")"
assert_eq "Widget weiß vom Schreibtisch" "ja" "$(ja grep -q 'item.aufSchreibtisch = true' "$O/module/widgets/Widgets.qml")"
assert_eq "Symbole im Takt des Himmels" "ja" "$(ja grep -q 'phase: himmel.laeuft' "$U/SeiteWetter.qml")"
# Mehr: Sonnenbogen, Windrichtung, Hinweis, Regenbalken, Auftritt auf allen eigenen Seiten
assert_eq "Sonnenbogen" "ja" "$(ja grep -q 'SonnenBogen {' "$U/SeiteWetter.qml")"
assert_eq "Windrichtung wird geholt" "ja" "$(ja grep -q 'wind_direction_10m' "$O/dienste/Wetter.qml")"
assert_eq "Ortszeit wird geholt" "ja" "$(ja grep -q 'utc_offset_seconds' "$O/dienste/Wetter.qml")"
assert_eq "Hinweis für die nächsten Stunden" "ja" "$(ja grep -q 'Himmel.hinweis(' "$U/SeiteWetter.qml")"
assert_eq "Regenbalken in der Kurve" "ja" "$(ja grep -q 'regenFarbe' "$U/StundenKurve.qml")"
for s in SeiteWetter SeiteDashboard SeiteAuslastung; do
  assert_eq "Auftritt auf $s" "ja" "$(ja grep -q 'Auftritt {' "$U/$s.qml")"
done
assert_eq "Auftritt nur mit Bewegung" "ja" "$(ja grep -q 'if (!Bewegung.an || Bewegung.dezent' "$U/Auftritt.qml")"
# Luft und Pollen (Welle 6): vom selben Dienst, ohne Schlüssel, abschaltbar, ohne eigenen Takt
assert_eq "Luftqualität wird geholt" "ja" "$(ja grep -q 'air-quality-api.open-meteo.com/v1/air-quality' "$O/dienste/Wetter.qml")"
assert_eq "Luft nur nach dem Wetter (kein eigener Timer)" "ja" "$(ja grep -q '_luft(p, lauf, f)' "$O/dienste/Wetter.qml")"
assert_eq "Luft abschaltbar" "ja" "$(ja grep -q 'w: "wetter.luft", art: "schalter"' "$O/module/einstellungen/Seiten.qml")"
assert_eq "Vorgabe wetter.luft" "True" "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["wetter"]["luft"])' "$O/standard.json")"
assert_eq "Luft-Tafel auf der Wetter-Seite" "ja" "$(ja grep -q 'id: luftTafel' "$U/SeiteWetter.qml")"
assert_eq "Pollenarten" "6" "$(grep 'property var pollenArten' "$O/dienste/Wetter.qml" | grep -o '\["[a-z]*", "' | wc -l | tr -d ' ')"
# Texte zweisprachig, keine fremden Namen
assert_eq "keine fremden Namen" "" "$(grep -niE 'apple|macos|ios|siri' "$H" "$K/himmel.js" "$K/himmel.frag" "$U/SonnenBogen.qml" "$U/Auftritt.qml" || true)"
finish
