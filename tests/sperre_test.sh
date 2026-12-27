#!/usr/bin/env bash
# Prüft den Sperrbildschirm statisch: neue Einstellungen mit Vorgabe und Zeile, Freigabe nur nach PAM-Erfolg,
# nichts Geheimes im Log, Vorschau ohne Wirkung.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
O="$ROOT/orchard"
S="$O/module/sperre"
std() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d[sys.argv[2]].get(sys.argv[3], "FEHLT"))' "$O/standard.json" "$@"; }
for w in uhrLage uhrGroesse uhrFarbe uhrFarbeEigen uhr24 anzeigeName nachricht verlauf verlaufFarbe diashowOrdner diashowMinuten tastatur; do
  assert_eq "Vorgabe anmeldung.$w" "ja" "$([ "$(std anmeldung "$w")" != FEHLT ] && echo ja)"
  assert_eq "Zeile anmeldung.$w" "1" "$(grep -c "w: \"anmeldung.$w\"" "$O/module/einstellungen/Seiten.qml")"
done
for w in mitteilungen kalender kalenderInhalt wecker ausschalten animation; do
  assert_eq "Vorgabe sperre.$w" "ja" "$([ "$(std sperre "$w")" != FEHLT ] && echo ja)"
  assert_eq "Zeile sperre.$w" "1" "$(grep -c "w: \"sperre.$w\"" "$O/module/einstellungen/Seiten.qml")"
done
assert_eq "Mitteilungen auf der Sperre: Vorgabe nur Anzahl" "anzahl" "$(std sperre mitteilungen)"
assert_eq "Termine auf der Sperre: Vorgabe ohne Titel" "punkte" "$(std sperre kalenderInhalt)"
assert_eq "Titel nur im Modus titel" "ja" "$(grep -q 'heuteListe: mitTiteln && mitDaten' "$S/Sperransicht.qml" && echo ja)"
assert_eq "Login fasst Termine/Wecker nicht an" "ja" "$(grep -q 'mitWecker: wurzel.sperre &&' "$S/Sperransicht.qml" && grep -q 'mitDaten: mitWoche && wurzel.sperre' "$S/Sperransicht.qml" && echo ja)"
assert_eq "Termine-Dienst liest Anzahl je Tag" "ja" "$(grep -q 'wurzel.zahl = o.zahl' "$O/dienste/Termine.qml" && grep -q 'faellig=faellig' "$ROOT/bin/orchard-kalender" && echo ja)"
# Jede Wahl, die die Ansicht kennt, steht auch in den Einstellungen.
for s in gross gestapelt klein analog aus; do
  assert_eq "Uhrstil $s wählbar" "ja" "$(grep 'w: "sperre.uhrStil"' "$O/module/einstellungen/Seiten.qml" | grep -q "\[\"$s\"," && echo ja)"
done
for s in bild eigen diashow farbe; do
  assert_eq "Hintergrund $s wählbar" "ja" "$(grep 'w: "anmeldung.hintergrund"' "$O/module/einstellungen/Seiten.qml" | grep -q "\[\"$s\"," && echo ja)"
done
# Freigabe nur über den Erfolgszweig von PAM: freigeben() hängt nur am Timer, der Timer startet nur dort.
assert_eq "freigeben nur vom Timer" "1" "$(grep -c 'wurzel.freigeben()' "$S/Sperre.qml")"
assert_eq "Timer startet nur nach Erfolg" "1" "$(grep -c 'ausblenden.restart()' "$S/Sperre.qml")"
assert_eq "Start nur im Erfolgszweig" "ja" "$(grep -B3 'ausblenden.restart()' "$S/Sperre.qml" | grep -q 'PamResult.Success' && echo ja)"
assert_eq "locked=false nur in freigeben" "1" "$(grep -c 'sperre.locked = false' "$S/Sperre.qml")"
assert_eq "kein console.* auf der Sperre" "" "$(grep -rn 'console\.' "$S" || true)"
# Vorschau löst nichts aus (Ausschalten, Tastatur, Musik).
assert_eq "Ausschalten in der Vorschau aus" "ja" "$(grep -A3 'onGedrueckt: {' "$S/Sperransicht.qml" | grep -q 'if (wurzel.vorschau)' && echo ja)"
assert_eq "Ausschalten zweistufig" "ja" "$(grep -q 'energie.frage = modelData\[0\]' "$S/Sperransicht.qml" && echo ja)"
assert_eq "Kein Netz für Cover auf der Sperre" "ja" "$(grep -q 'file|data|image' "$S/Sperransicht.qml" && echo ja)"
assert_file "$O/module/einstellungen/SperreVorschau.qml"
assert_eq "Vorschau auf der Sperre-Seite" "ja" "$(grep -q 'datei: "SperreVorschau"' "$O/module/einstellungen/Seiten.qml" && echo ja)"
finish
