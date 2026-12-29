#!/usr/bin/env bash
# Prüft bin/orchard-geschaeft: Beträge, Nummern, Unveränderlichkeit, Sicherungen und Wartung.
# Alles in Temp-Ordnern mit Attrappen für typst, ssh, xdg-open und xdg-email; kein Netz.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-geschaeft ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-geschaeft" ] && echo ja)"
AUS="$(mktemp -d)"
trap 'rm -rf "$AUS"' EXIT
# Die Gruppen laufen gleichzeitig, jede in eigenen Temp-Ordnern.
gruppen="Rechnen Belege Ausgaben Sicherungen Wartung Arbeit Regeln"
for k in $gruppen; do
  (
    python3 "$ROOT/tests/geschaeft_test.py" "$k" >"$AUS/$k" 2>&1
    echo "$?" >"$AUS/$k.code"
  ) &
done
wait
for k in $gruppen; do
  assert_eq "geschaeft_test.py $k" "0" "$(cat "$AUS/$k.code")"
  if [ "$(cat "$AUS/$k.code")" = 0 ]; then grep '^Ran ' "$AUS/$k" | sed "s/^/$k: /"; else tail -60 "$AUS/$k"; fi
done
finish
