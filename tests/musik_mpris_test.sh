#!/usr/bin/env bash
# Prüft die eigene MPRIS-Schnittstelle „Musik“ (Schein-Bus im Temp-Ordner, nie der echte Sitzungsbus), was der
# Musikdienst dort meldet, und Liedangaben/Cover in heruntergeladenen Dateien.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/musik_mpris_test.py"
assert_eq "musik_mpris_test.py" "0" "$?"
assert_eq "orchard-musik-mpris ist kein eigenes Programm" "64" "$("$ROOT/bin/orchard-musik-mpris" >/dev/null 2>&1; echo $?)"
# Überall heißt der eigene Player „Musik“; mpv-mpris nur noch als Ersatz.
grep -q 'name="Musik" if deutsch() else "Music"' "$ROOT/bin/orchard-musik"
assert_eq "MPRIS-Name Musik" "0" "$?"
grep -q '"liedtextNetz": true' "$ROOT/orchard/standard.json" && grep -q 'musik.liedtextNetz", an: true' "$ROOT/orchard/module/einstellungen/Netzdienste.qml"
assert_eq "Liedtexte aus dem Netz als Vorgabe" "0" "$?"
finish
