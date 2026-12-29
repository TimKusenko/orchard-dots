#!/usr/bin/env bash
# Prüft die Uhr-App: Zeitrechnung (node), Weltkarte, Klingeltöne, Einbau in Oberfläche und Sperre, Fokus, sparsame Takte.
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
  # Wecker-Rechnung aus dem Dienst (reines JS): Werktags-Wecker, „nächstes Mal auslassen“ springt einen Tag weiter.
  { sed -n '/^    function naechstesMal(w, ab) {/,/^    }$/p' "$O/dienste/Wecker.qml"
    cat <<'JS'
const ab = new Date(2026, 11, 28, 20, 0).getTime(); // Mo 28.12., 20 Uhr
const w = { an: true, zeit: "06:45", tage: [1, 2, 3, 4, 5] };
const a = naechstesMal(w, ab), b = naechstesMal(Object.assign({}, w, { auslassen: a }), ab);
const t = d => new Date(d).getDate() + "." + new Date(d).getHours() + ":" + new Date(d).getMinutes();
console.log([t(a), t(b), naechstesMal(Object.assign({}, w, { an: false }), ab), t(naechstesMal({ an: true, zeit: "07:00", tage: [0, 6] }, ab))].join("|"));
JS
  } >"$TMP/w.js"
  assert_eq "Wecker: nächstes Mal und Auslassen" "29.6:45|30.6:45|0|2.7:0" "$(node "$TMP/w.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
for t in sanft glocke puls; do
  assert_eq "Klingelton $t ist eine WAV-Datei" "RIFF" "$(head -c 4 "$O/klang/wecker/$t.wav" 2>/dev/null)"
done
for f in uhr.qml apps/uhr/Weltzeit.qml apps/uhr/WeckerSeite.qml apps/uhr/Stoppuhr.qml apps/uhr/TimerSeite.qml apps/uhr/Fokus.qml apps/uhr/Ring.qml apps/uhr/Zifferblatt.qml apps/uhr/Zeitschieber.qml module/uhr/Klingeln.qml module/uhr/KlingelFenster.qml; do
  assert_file "$O/$f"
done
assert_file "$ROOT/menue/orchard-uhr.desktop"
# Ein Dienst für Timer und Wecker: alte Schnittstelle bleibt, die App baut nichts doppelt.
for f in starte dazu stoppe timerNeu timerPause timerWeiter timerWeg timerDazu weckerSetze weckerWeg weckerAuslassen schlummern ausschalten naechstesMal fokusStart fokusUeberspringen fokusStopp fokusSekunden; do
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
for k in analog zeitschieber hundertstel fokusMinuten pauseMinuten langePauseMinuten fokusRunden fokusZiel fokusAuto fokusTon vorlagen; do
  assert_eq "Vorgabe uhr.$k vorhanden" "ja" "$(python3 -c 'import json,sys; print("ja" if sys.argv[2] in json.load(open(sys.argv[1]))["uhr"] else "nein")' "$O/standard.json" "$k")"
done
for w in uhr.ton uhr.lautstaerke uhr.schlummerMinuten uhr.klingelMinuten uhr.analog uhr.zeitschieber uhr.hundertstel uhr.fokusMinuten uhr.pauseMinuten uhr.langePauseMinuten uhr.fokusRunden uhr.fokusZiel uhr.fokusAuto uhr.fokusTon; do
  assert_eq "Einstellung $w hat eine Zeile" "ja" "$(grep -q "w: \"$w\"" "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
done
# Der Reiter wird einmal beim Start gesetzt; eine Bindung an uhr.seite liefe mit dem Speichern im Kreis.
assert_eq "Uhr-Reiter ohne Bindungsschleife" "0" "$(grep -c 'property string reiter:.*Einstellungen.wert' "$O/uhr.qml")"
# Fokus klingelt nicht in Schleife, sondern meldet sich kurz; die nächste Phase steht bereit.
assert_eq "Fokus landet nicht im Dauerklingeln" "ja" "$(grep -q 'fertig = alle.filter(t => t.art !== "fokus")' "$O/dienste/Wecker.qml" && echo ja || echo nein)"
assert_eq "Fokus-Reiter mit Strg+5" "ja" "$(grep -q '"s.fokus".*Strg+5' "$O/uhr.qml" && echo ja || echo nein)"
# Sekundentakte nur bei sichtbarem Fenster: jeder schnelle Timer der Seiten hängt an „sichtbar“.
schnell=$(grep -n -A3 'interval: \(wurzel.hundertstel ? 33\|500\|1000\|wurzel.sekunden ? 1000\)' "$O"/apps/uhr/*.qml | grep -c 'running:.*wurzel.sichtbar')
assert_eq "Schnelle Takte ruhen bei verborgenem Fenster" "4" "$schnell"
assert_eq "Fenster reicht Sichtbarkeit an die Seiten" "4" "$(grep -c 'sichtbar: fenster.sichtbar' "$O/uhr.qml")"
assert_eq "Keine Fremdnamen in der Uhr" "" "$(grep -rliE 'pomodoro|apple|siri' "$O/apps/uhr" "$O/uhr.qml" || true)"
assert_eq "Hyprland lässt die Uhr schweben" "ja" "$(grep -q 'orchard-(rechner|uhr|' "$ROOT/hypr/hyprland.lua" && echo ja || echo nein)"
finish
