#!/usr/bin/env bash
# Prüft die Suche über alles (Musikkatalog, MusicBrainz, YouTube über yt-dlp) und Musik aus dem Netz im Dienst
# orchard-musik gegen Attrappen auf 127.0.0.1. Nie ein echter Dienst.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/musik_katalog_test.py"
assert_eq "musik_katalog_test.py" "0" "$?"
# Oberfläche: Suche fragt das Netz, Läuft zeigt Liedtext und Angaben, das Lichtband ist abschaltbar.
grep -q '"netzsuche"' "$ROOT/orchard/apps/musik/Suche.qml"
assert_eq "Suche fragt den Katalog" "0" "$?"
grep -q 'Angaben {}' "$ROOT/orchard/apps/musik/Laeuft.qml"
assert_eq "Läuft hat Angaben" "0" "$?"
grep -q 'bewegung.musikWelle' "$ROOT/orchard/shell.qml"
assert_eq "Lichtband hängt an der Einstellung" "0" "$?"
grep -q '"musikWelle": true' "$ROOT/orchard/standard.json" && grep -q '"netzSuche": true' "$ROOT/orchard/standard.json"
assert_eq "Vorgaben in standard.json" "0" "$?"
grep -q '^yt-dlp' "$ROOT/packages/pacman.txt"
assert_eq "yt-dlp in pacman.txt" "0" "$?"
grep -q '^yt-dlp-ejs' "$ROOT/packages/pacman.txt" && grep -q '^deno' "$ROOT/packages/pacman.txt"
assert_eq "yt-dlp-ejs und deno in pacman.txt" "0" "$?"
# Rand-Wellen: Shader übersetzt und eingebunden, Einstellungen mit Vorgabe und Zeile
assert_eq "Wellen-Shader übersetzt" "0" "$(test -f "$ROOT/orchard/module/musik/randwelle.frag.qsb" && test ! "$ROOT/orchard/module/musik/randwelle.frag" -nt "$ROOT/orchard/module/musik/randwelle.frag.qsb"; echo $?)"
grep -q 'randwelle.frag.qsb' "$ROOT/orchard/module/musik/RandWelle.qml"
assert_eq "RandWelle nutzt den Shader" "0" "$?"
for k in musikWelleStil musikWelleOrt musikWelleHoehe musikWelleStaerke; do
  grep -q "\"$k\":" "$ROOT/orchard/standard.json" && grep -q "bewegung.$k\"" "$ROOT/orchard/module/einstellungen/Seiten.qml"
  assert_eq "Einstellung $k" "0" "$?"
done
grep -q 'interval: 40' "$ROOT/orchard/module/musik/RandWelle.qml"
assert_eq "Wellen höchstens 25 Bilder je Sekunde" "0" "$?"
# Nicht Verfügbares sichtbar: Titelzeile, Offline-Liste, Quellenwahl
grep -q 'Nicht verfügbar' "$ROOT/orchard/apps/musik/TitelZeile.qml" && grep -q 'fehlt_liste' "$ROOT/orchard/apps/musik/Offline.qml" && grep -q 'laden_quelle' "$ROOT/orchard/apps/musik/QuelleWahl.qml"
assert_eq "Nicht verfügbar in der App" "0" "$?"
grep -q 'seite === "offline"' "$ROOT/orchard/apps/musik/Musik.qml"
assert_eq "Offline-Seite auch ohne eigene Quellen" "0" "$?"
# Keine fremden Marken in Bezeichnern unter orchard/apps/musik (Spotify ist seit Welle 6 eine gewählte Quelle wie YouTube)
! grep -rniE 'apple|siri' "$ROOT/orchard/apps/musik" "$ROOT/orchard/module/musik" >/dev/null
assert_eq "keine fremden Namen" "0" "$?"
finish
