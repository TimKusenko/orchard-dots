#!/usr/bin/env bash
# Prüft Dock (Auslösezone, Minimieren, Menü), heiße Ecken und dass das Kontrollzentrum von oben herausfällt.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
O="$ROOT/orchard"
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$O/module/dock/dock.js" "$O/module/raender/ecken.js"; cat "$ROOT/tests/dock_test.js"; } >"$TMP/t.js"
  assert_eq "Dock und Ecken rechnen richtig" "gut" "$(node "$TMP/t.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi

# Kontrollzentrum: fällt oben rechts (bzw. links) heraus, nie seitlich vom Rand.
assert_eq "Kontrollzentrum fällt von oben" "1" "$(grep -c 'lage: seite === "links" ? "obenlinks" : seite === "mitte" ? "oben" : "obenrechts"' "$O/module/schnellzugriff/Schnellzugriff.qml")"
assert_eq "Klappe kennt fallende Lagen" "ja" "$(grep -q 'readonly property bool faellt: lage === "obenrechts" || lage === "obenlinks"' "$O/bausteine/Klappe.qml" && echo ja || echo nein)"
assert_eq "fallende Klappe wächst in der Höhe" "ja" "$(grep -q '(fenster.haengt && !quer) || fenster.faellt ? parent.height \* fenster.auf' "$O/bausteine/Klappe.qml" && echo ja || echo nein)"
assert_eq "rechter Rand zeigt kein zweites Kontrollzentrum" "" "$(grep -o '"rechtsKarten": \[[^]]*\]' "$O/standard.json" | grep -E 'wlan|bluetooth|ton|akku' || true)"

# Einstellungen: jede neue Einstellung hat Vorgabe und Zeile.
for k in dock.zone dock.zoneTiefe dock.ausblendVerzoegerung dock.minimierteEinzeln ecken.an ecken.untenLinks ecken.untenRechts ecken.obenLinks ecken.verzoegerung ecken.groesse ecken.leuchten; do
  assert_eq "Zeile für $k" "ja" "$(grep -q "w: \"$k\"" "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
  if command -v python3 >/dev/null 2>&1; then
    assert_eq "Vorgabe für $k" "ja" "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); a,b=sys.argv[2].split("."); print("ja" if b in d.get(a,{}) else "nein")' "$O/standard.json" "$k")"
  fi
done
# Jede Aktion der Ecken steht auch in der Auswahl.
for a in $(grep -o '"[a-z]*"' <(grep '^var aktionen' "$O/module/raender/ecken.js") | tr -d '"'); do
  assert_eq "Ecken-Aktion $a wählbar" "ja" "$(grep -q "\[\"$a\", " <(grep 'w: "ecken.untenLinks"' "$O/module/einstellungen/Seiten.qml") && echo ja || echo nein)"
done

# Dock: Menü hat alles, was man vom Rechtsklick erwartet.
for t in '"Neues Fenster"' '"Ausblenden"' '"Im Dock behalten"' '"Aus dem Dock entfernen"' '"Optionen"' '"Beenden"' '"Zurückholen"' '"Bei der Anmeldung öffnen"'; do
  assert_eq "Dock-Menü: $t" "ja" "$(grep -q "$t" "$O/module/dock/DockMenue.qml" && echo ja || echo nein)"
done
assert_eq "Minimieren nutzt die Sonderfläche minimiert" "ja" "$(grep -q 'special:minimiert' "$O/module/dock/Dock.qml" && echo ja || echo nein)"
assert_eq "Ecken stecken in der Shell" "1" "$(grep -c '^    Ecken {' "$O/shell.qml")"
assert_eq "Ecken-Fühler im gemeinsamen Randfenster" "1" "$(grep -c 'ecken: heisseEcken' "$O/shell.qml")"
# Fensterübersicht nur geladen, solange sie offen ist.
assert_eq "Fensterübersicht per LazyLoader" "ja" "$(grep -q 'active: wurzel.fensterSchirm !== ""' "$O/module/raender/Ecken.qml" && echo ja || echo nein)"
# Keine fremden Namen.
assert_eq "keine fremden Namen" "" "$(grep -rniE 'apple|macos|siri|caelestia|serpantinum' "$O/module/dock" "$O/module/raender" "$O/bausteine/Klappe.qml" || true)"
finish
