#!/usr/bin/env bash
# Prüft die Uhr-App: Zeitrechnung (node), Weltkarte, Klingeltöne, Einbau in Oberfläche und Sperre.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
O="$ROOT/orchard"
if command -v node >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  { sed '/^\.pragma/d' "$O/apps/uhr/zeit.js"; cat "$ROOT/tests/uhr_zeit_test.js"; } >"$TMP/u.js"
  assert_eq "Uhr: Dauer, Zonen, Sonnenstand, Wochentage" "gut" "$(node "$TMP/u.js" 2>&1)"
  { sed '/^\.pragma/d' "$O/apps/uhr/weltkarte.js"; echo 'console.log(zeilen.length + " " + new Set(zeilen.map(z => z.length)).size + " " + /^[01]+$/.test(zeilen.join("")) + " " + (zeilen.join("").split("1").length > 1500));'; } >"$TMP/k.js"
  assert_eq "Weltkarte: 72 gleich lange Zeilen mit Land" "72 1 true true" "$(node "$TMP/k.js" 2>&1)"
  { sed '/^\.pragma/d' "$O/apps/uhr/staedte.js"; echo 'console.log([name("America/Los_Angeles#San Francisco", true), name("Asia/Tokyo", true), name("Asia/Tokyo", false), name("Pacific/Fiji", true), liste.every(s => s.length === 5 && Math.abs(s[3]) <= 90)].join("|"));'; } >"$TMP/s.js"
  assert_eq "Städte: Namen und Koordinaten" "San Francisco|Tokio|Tokyo|Fiji|true" "$(node "$TMP/s.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
for t in sanft glocke puls; do
  assert_eq "Klingelton $t ist eine WAV-Datei" "RIFF" "$(head -c 4 "$O/klang/wecker/$t.wav" 2>/dev/null)"
done
for f in uhr.qml apps/uhr/Weltzeit.qml apps/uhr/WeckerSeite.qml apps/uhr/Stoppuhr.qml apps/uhr/TimerSeite.qml module/uhr/Klingeln.qml module/uhr/KlingelFenster.qml; do
  assert_file "$O/$f"
done
assert_file "$ROOT/menue/orchard-uhr.desktop"
# Ein Dienst für Timer und Wecker: alte Schnittstelle bleibt, die App baut nichts doppelt.
for f in starte dazu stoppe timerNeu timerPause timerWeiter timerWeg weckerSetze weckerWeg schlummern ausschalten naechstesMal; do
  assert_eq "Wecker kann $f" "1" "$(grep -c "function $f(" "$O/dienste/Wecker.qml")"
done
assert_eq "Nur die Oberfläche klingelt" "ja" "$(grep -q 'zustaendig: (Quickshell.env("ORCHARD_APP") || "") === ""' "$O/dienste/Wecker.qml" && echo ja || echo nein)"
assert_eq "Uhr-App hat keinen eigenen Timer-Ablauf" "" "$(grep -rln 'klingelt.push\|mpv' "$O/apps/uhr" || true)"
assert_eq "Klingeln auch auf der Sperre" "ja" "$(grep -q 'uhr/Klingeln.qml' "$O/module/sperre/Sperre.qml" && echo ja || echo nein)"
assert_eq "Klingel-Fenster in der Oberfläche" "ja" "$(grep -q 'KlingelFenster' "$O/shell.qml" && echo ja || echo nein)"
assert_eq "Taktgeber nur bei Bedarf" "ja" "$(grep -q 'running: wurzel.sekunden' "$O/dienste/Wecker.qml" && echo ja || echo nein)"
std() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d[sys.argv[2]][sys.argv[3]])' "$O/standard.json" "$@"; }
assert_eq "Vorgabe uhr.ton" "sanft" "$(std uhr ton)"
assert_eq "Vorgabe uhr.schlummerMinuten" "9" "$(std uhr schlummerMinuten)"
for w in uhr.ton uhr.lautstaerke uhr.schlummerMinuten uhr.klingelMinuten; do
  assert_eq "Einstellung $w hat eine Zeile" "ja" "$(grep -q "w: \"$w\"" "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
done
# Der Reiter wird einmal beim Start gesetzt; eine Bindung an uhr.seite liefe mit dem Speichern im Kreis.
assert_eq "Uhr-Reiter ohne Bindungsschleife" "0" "$(grep -c 'property string reiter:.*Einstellungen.wert' "$O/uhr.qml")"
assert_eq "Hyprland lässt die Uhr schweben" "ja" "$(grep -q 'orchard-(rechner|uhr|' "$ROOT/hypr/hyprland.lua" && echo ja || echo nein)"
finish
