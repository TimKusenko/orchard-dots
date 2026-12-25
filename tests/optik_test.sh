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
# Material „Farbe": Vorgabe Glas, beide Werte in den Einstellungen, im Modus Farbe gilt die Stufe schlicht und alles deckt.
J="$ROOT/orchard/standard.json"
vorgabe() { python3 -c 'import json,sys
d=json.load(open(sys.argv[1]))
for t in sys.argv[2].split("."): d=d.get(t) if isinstance(d,dict) else None
print("fehlt" if d is None else json.dumps(d))' "$J" "$1"; }
assert_eq "Vorgabe optik.material" '"glas"' "$(vorgabe optik.material)"
assert_eq "Material Glas und Farbe wählbar" "ja" "$(grep -q '\["glas", "Glas", "Glass"\], \["farbe", "Farbe", "Colour"\]' "$E/Seiten.qml" && echo ja || echo nein)"
O="$ROOT/orchard/dienste/Optik.qml"
assert_eq "Farbe heißt Stufe schlicht" "ja" "$(grep -A3 'property string stufe' "$O" | grep -q 'if (farbig)' && echo ja || echo nein)"
assert_eq "Farbe deckt überall" "ja" "$(grep -A2 'function decke' "$O" | grep -q 'if (farbig)' && echo ja || echo nein)"
for k in flaecheDunkel flaecheHell flaecheToenung kontrast schatten farbenZuletzt themen; do
  assert_eq "Vorgabe optik.$k" "ja" "$([ "$(vorgabe "optik.$k")" != fehlt ] && echo ja || echo nein)"
done
# Farbwähler: eigene Datei, wird bei jeder Farb-Einstellung geladen, merkt sich die letzten Farben.
assert_file "$E/Farbwaehler.qml"
assert_file "$E/Themen.qml"
assert_eq "Punkt lädt den Farbwähler" "1" "$(grep -c 'sourceComponent: Farbwaehler {' "$E/Punkt.qml")"
for t in 'optik.farbenZuletzt' 'Farbton' '#rrggbb' 'Vorschläge' 'Zuletzt benutzt'; do
  assert_eq "Farbwähler hat $t" "ja" "$(grep -q "$t" "$E/Farbwaehler.qml" && echo ja || echo nein)"
done
# Themen: jeder Schlüssel, den ein Thema setzt oder sichert, hat eine Vorgabe.
while IFS= read -r k; do
  assert_eq "Thema-Schlüssel $k hat Vorgabe" "ja" "$([ "$(vorgabe "$k")" != fehlt ] && echo ja || echo nein)"
done < <(grep -oE '"(optik|leiste)\.[A-Za-z]+"' "$E/Themen.qml" | tr -d '"' | sort -u)
# Bewegung: jede einzeln schaltbare Art hat Vorgabe, Zeile auf der Seite Bewegung und wird benutzt.
B="$ROOT/orchard/dienste/Bewegung.qml"
for t in $(grep -oE 'teil\("[a-z]+"\)' "$B" | cut -d'"' -f2 | sort -u); do
  assert_eq "Vorgabe bewegung.$t" "true" "$(vorgabe "bewegung.$t")"
  assert_eq "Seite zeigt bewegung.$t" "ja" "$(grep -q "w: \"bewegung.$t\"" "$E/Seiten.qml" && echo ja || echo nein)"
  assert_eq "Bewegung.$t wird benutzt" "ja" "$(grep -rqE "Bewegung\.$t\b" "$ROOT/orchard" --include=*.qml --exclude=Bewegung.qml && echo ja || echo nein)"
done
assert_eq "Musik-Welle auf der Seite Bewegung" "ja" "$(grep -q 'w: "bewegung.musikWelle"' "$E/Seiten.qml" && echo ja || echo nein)"
for a in fensterArt arbeitsflaechenArt; do
  assert_eq "Vorgabe bewegung.$a" "ja" "$([ "$(vorgabe "bewegung.$a")" != fehlt ] && echo ja || echo nein)"
done
# Hyprland folgt den Schaltern: Fenster aus/gleiten, Arbeitsflächen überblenden, Schatten-Stärke.
if command -v lua >/dev/null 2>&1; then
  H="$TMP/h"
  mkdir -p "$H/.config/orchard" "$H/.config/hypr" "$H/.config/quickshell/orchard"
  cp "$ROOT/hypr/belegung.lua" "$H/.config/hypr/"
  cp "$ROOT/orchard/tasten.json" "$H/.config/quickshell/orchard/"
  hl() { HOME="$H" XDG_CONFIG_HOME="" lua "$ROOT/tests/hypr_attrappe.lua" "$ROOT/hypr/hyprland.lua" "$H" 2>&1; }
  OUT="$(hl)"
  assert_eq "Vorgabe: Fenster wachsen" "ja" "$(printf '%s\n' "$OUT" | grep -q '^anim windows orchard popin 90% ' && echo ja || echo nein)"
  assert_eq "Vorgabe: Arbeitsflächen schieben" "ja" "$(printf '%s\n' "$OUT" | grep -qE '^anim workspaces orchard slide [0-9.]+$' && echo ja || echo nein)"
  printf 'return { anim_fenster = false, anim_fenster_art = "gleiten", anim_flaechen_art = "blenden", schatten_weite = 22, schatten_farbe = "rgba(00000080)" }\n' >"$H/.config/orchard/hypr-werte.lua"
  OUT="$(hl)"
  assert_eq "Fenster-Animation aus" "ja" "$(printf '%s\n' "$OUT" | grep -qE '^anim windows orchard slide [0-9.]+ aus$' && echo ja || echo nein)"
  assert_eq "Arbeitsflächen überblenden" "ja" "$(printf '%s\n' "$OUT" | grep -qE '^anim workspaces orchard fade [0-9.]+$' && echo ja || echo nein)"
  assert_eq "Schatten-Stärke" "22 rgba(00000080)" "$(printf '%s\n' "$OUT" | sed -n 's/^config\.decoration\.shadow\.range=//p') $(printf '%s\n' "$OUT" | sed -n 's/^config\.decoration\.shadow\.color=//p')"
  printf 'return { anim_fenster_art = "kaputt", anim_flaechen_art = 3 }\n' >"$H/.config/orchard/hypr-werte.lua"
  OUT="$(hl)"
  assert_eq "unbekannte Art fällt auf die Vorgabe" "ja ja" "$(printf '%s\n' "$OUT" | grep -q '^anim windows orchard popin' && echo ja || echo nein) $(printf '%s\n' "$OUT" | grep -qE '^anim workspaces orchard slide ' && echo ja || echo nein)"
fi
finish
