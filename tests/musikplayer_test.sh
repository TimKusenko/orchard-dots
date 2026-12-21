#!/usr/bin/env bash
# Prüft orchard-musik gegen eine Server-Attrappe auf 127.0.0.1 (braucht ffmpeg und openssl).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
if command -v ffmpeg >/dev/null 2>&1 && command -v openssl >/dev/null 2>&1; then
  PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/musikplayer_test.py"
  assert_eq "musikplayer_test.py" "0" "$?"
fi
assert_eq "orchard-musik --help" "0" "$(ORCHARD_LANG=de "$ROOT/bin/orchard-musik" --help >/dev/null; echo $?)"
finish
