#!/usr/bin/env bash
# Prüft bin/orchard-kalender (Termine, Wiederholungen, ICS, Erinnerungen, CalDAV gegen einen Attrappen-Server auf 127.0.0.1)
# und die Zeitrechnung der Kalender-App. Kein echtes Netz, keine echten Konten.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
O="$ROOT/orchard"
assert_eq "orchard-kalender ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-kalender" ] && echo ja)"
aus="$(python3 "$ROOT/tests/kalender_test.py" 2>&1)"
code=$?
assert_eq "kalender_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
if command -v node >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  { sed '/^\.pragma/d' "$O/apps/kalender/zeit.js"; cat "$ROOT/tests/kalender_zeit_test.js"; } >"$TMP/z.js"
  assert_eq "Kalender: Wochen, Bereiche, Überschneidungen, Balken" "gut" "$(node "$TMP/z.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – zeit.js übersprungen"
fi
# Einbau
for f in kalender.qml apps/kalender/Kalender.qml apps/kalender/Seitenleiste.qml apps/kalender/Zeitraster.qml apps/kalender/Monat.qml apps/kalender/Jahr.qml apps/kalender/Aufgaben.qml apps/kalender/Editor.qml apps/kalender/Konto.qml dienste/Termine.qml; do
  assert_file "$O/$f"
done
assert_file "$ROOT/menue/orchard-kalender.desktop"
assert_eq "Kalender öffnet .ics-Dateien" "1" "$(grep -c '^MimeType=text/calendar;' "$ROOT/menue/orchard-kalender.desktop")"
assert_eq "orchard-app kennt den Kalender" "1" "$(grep -c '| kalender | uhr[ )|]' "$ROOT/bin/orchard-app")"
assert_eq "Karte nutzt die Termine" "ja" "$(grep -q 'Termine.gebraucht' "$O/module/karten/KarteKalender.qml" && echo ja || echo nein)"
assert_eq "Karte öffnet den Tag im Kalender" "ja" "$(grep -q '"tag:" +' "$O/module/karten/KarteKalender.qml" && echo ja || echo nein)"
assert_eq "Erinnerungen über den Wecker-Dienst" "ja" "$(grep -q 'erinnerungen.json' "$O/dienste/Wecker.qml" && echo ja || echo nein)"
std() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d[sys.argv[2]][sys.argv[3]])' "$O/standard.json" "$@"; }
for w in ansicht standard dauer erinnerung erinnerungGanztag mitteilungen abgleichMinuten stundenHoehe; do
  assert_eq "Vorgabe kalender.$w da" "ja" "$(std kalender "$w" >/dev/null 2>&1 && echo ja || echo nein)"
done
for w in kalender.ansicht kalender.dauer kalender.erinnerung kalender.mitteilungen kalender.abgleichMinuten kalender.stundenHoehe; do
  assert_eq "Einstellung $w hat eine Zeile" "ja" "$(grep -q "w: \"$w\"" "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
done
# Konto verbinden ist auffindbar (fi9): große Karte ohne Konto, beschrifteter Knopf in der Seitenleiste, Ablage-Menü.
assert_eq "Kalender: Karte „Konto verbinden“ ohne Konto" "ja" "$(grep -q 'objectName: "kontoVerbinden"' "$O/apps/kalender/Kalender.qml" && grep -q 'wurzel.konten.length === 0 && Einstellungen.wert("kalender.kontoHinweis", true)' "$O/apps/kalender/Kalender.qml" && echo ja || echo nein)"
assert_eq "Kalender: Seitenleiste „Konto“ beschriftet" "ja" "$(grep -A3 'symbol: "cloud_sync"' "$O/apps/kalender/Seitenleiste.qml" | grep -q 'text: Sprache.t("Konto"' && echo ja || echo nein)"
assert_eq "Kalender: Ablage → Konto hinzufügen" "ja" "$(grep -q '{ id: "konto", de: "Konto hinzufügen …"' "$O/kalender.qml" && echo ja || echo nein)"
assert_eq "Vorgabe kalender.kontoHinweis" "True" "$(std kalender kontoHinweis 2>&1)"
assert_eq "Einstellung kalender.kontoHinweis hat eine Zeile" "ja" "$(grep -q 'w: "kalender.kontoHinweis"' "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
# Passwörter nie in Dateien des Kalenders: nur über orchard-geheim
assert_eq "Passwort geht an orchard-geheim" "ja" "$(grep -q 'orchard-geheim' "$ROOT/bin/orchard-kalender" && echo ja || echo nein)"
assert_eq "UI-Texte zweisprachig" "" "$(grep -rhoE 'text: \"[A-ZÄÖÜ][a-zäöüß]+' "$O/apps/kalender" "$O/kalender.qml" | head -3)"
finish
