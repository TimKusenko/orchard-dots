#!/usr/bin/env bash
# Prüft bin/orchard-vpn in Temp-Ordnern (nmcli-Attrappe, keine echte Verbindung).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-vpn ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-vpn" ] && echo ja)"
aus="$(python3 "$ROOT/tests/vpn_test.py" 2>&1)"
code=$?
assert_eq "vpn_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
finish
