#!/usr/bin/env bash
# Prüft bin/orchard-laden in Temp-Ordnern (Attrappen statt echter Paketverwaltung, kein Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-laden ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-laden" ] && echo ja)"
aus="$(python3 "$ROOT/tests/laden_test.py" 2>&1)"
code=$?
assert_eq "laden_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
finish
