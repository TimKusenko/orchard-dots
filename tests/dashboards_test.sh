#!/usr/bin/env bash
# Prüft bin/orchard-geschaeft-dashboards gegen einen lokalen Fake-Server (Grafana, Uptime Kuma,
# Invoice Ninja, Firefly III, JSON). Kein echtes Netz, alles in Temp-Ordnern.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-geschaeft-dashboards ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-geschaeft-dashboards" ] && echo ja)"
AUS="$(mktemp -d)"
trap 'rm -rf "$AUS"' EXIT
gruppen="Speichern Abfragen Regeln"
for k in $gruppen; do
  (
    python3 "$ROOT/tests/dashboards_test.py" "$k" >"$AUS/$k" 2>&1
    echo "$?" >"$AUS/$k.code"
  ) &
done
wait
for k in $gruppen; do
  assert_eq "dashboards_test.py $k" "0" "$(cat "$AUS/$k.code")"
  if [ "$(cat "$AUS/$k.code")" = 0 ]; then grep '^Ran ' "$AUS/$k" | sed "s/^/$k: /"; else tail -60 "$AUS/$k"; fi
done
finish
