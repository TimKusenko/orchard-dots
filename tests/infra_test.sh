#!/usr/bin/env bash
# Prüft orchard-infra gegen Attrappen (ssh, ping, ip, rclone, notify-send, …) und Server auf 127.0.0.1.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/infra_test.py" "$ROOT"
assert_eq "infra_test.py" "0" "$?"
for f in "$ROOT"/systemd/orchard-waechter.service "$ROOT"/systemd/orchard-waechter.timer "$ROOT"/systemd/orchard-netzordner@.service; do
  assert_file "$f"
done
finish
