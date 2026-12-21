#!/usr/bin/env bash
# Prüft orchard-aktualisieren gegen Attrappen (checkupdates, pacman, sudo, yay) und ein lokales git-Repo.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/aktualisieren_test.py" "$ROOT"
assert_eq "aktualisieren_test.py" "0" "$?"
finish
