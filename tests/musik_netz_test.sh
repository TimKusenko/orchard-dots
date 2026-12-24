#!/usr/bin/env bash
# Prüft orchard-musik-netz (MusicBrainz, Cover Art Archive, Internet Archive, Jamendo) gegen eine Attrappe auf
# 127.0.0.1 und den Abgleich „Playlist aus Text". Nie ein echter Dienst.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/musik_netz_test.py"
assert_eq "musik_netz_test.py" "0" "$?"
assert_eq "ohne Befehl: Hinweis" "64" "$("$ROOT/bin/orchard-musik-netz" 2>/dev/null; echo $?)"
finish
