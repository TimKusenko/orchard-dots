#!/usr/bin/env bash
# Prüft bin/orchard-dateien (Kopieren, Verschieben, Papierkorb, Archive …) und die Terminalfarben.
# Alles läuft in einem Wegwerf-Ordner mit eigenem HOME.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)" || exit 1
[ -n "$TMP" ] && [ -d "$TMP" ] || exit 1
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/heim"

assert_eq "orchard-dateien ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-dateien" ] && echo ja || echo nein)"
if aus="$(env -u XDG_DATA_HOME -u XDG_CONFIG_HOME HOME="$TMP/heim" TMPDIR="$TMP" ORCHARD_TEST_ORDNER="$TMP" \
  PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/dateien_test.py" 2>&1)"; then
  PASSES=$((PASSES + $(printf '%s\n' "$aus" | sed -n 's/^Ran \([0-9]*\) test.*/\1/p')))
  printf '%s\n' "$aus" | tail -n 3
else
  FAILS=$((FAILS + 1))
  printf '%s\n' "$aus" | tail -n 80
fi
finish
