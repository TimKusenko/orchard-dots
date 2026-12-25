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
# Keine fremden Marken in Bezeichnern unter orchard/apps/musik (Spotify ist seit Welle 6 eine gewählte Quelle wie YouTube)
! grep -rniE 'apple|siri' "$ROOT/orchard/apps/musik" "$ROOT/orchard/module/musik" >/dev/null
assert_eq "keine fremden Namen" "0" "$?"
finish
