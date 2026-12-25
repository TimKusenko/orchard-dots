#!/usr/bin/env bash
# Prüft bin/orchard-aufnahme (Python-Tests in Temp-Ordnern, Attrappen statt echter Aufnahme/Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-aufnahme ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-aufnahme" ] && echo ja)"
aus="$(python3 "$ROOT/tests/aufnahme_test.py" 2>&1)"
code=$?
assert_eq "aufnahme_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep -E '^(Ran |OK)'; else printf '%s\n' "$aus" | tail -60; fi
finish
