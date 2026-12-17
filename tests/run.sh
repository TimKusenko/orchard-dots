#!/usr/bin/env bash
# Führt alle Tests aus. Exit ≠ 0, wenn irgendetwas fehlschlägt.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
rc=0

for t in "$ROOT"/tests/*_test.sh; do
  [ -e "$t" ] || continue
  echo "== $(basename "$t")"
  bash "$t" || rc=1
done

# JS-Tests nur, wenn es welche gibt.
if ls "$ROOT"/tests/js/*.test.mjs >/dev/null 2>&1; then
  echo "== node --test tests/js/"
  if command -v node >/dev/null 2>&1; then
    node --test "$ROOT/tests/js/" || rc=1
  else
    echo "FEHLER: node fehlt, JS-Tests können nicht laufen"
    rc=1
  fi
fi

# shellcheck, falls installiert.
if command -v shellcheck >/dev/null 2>&1; then
  echo "== shellcheck"
  files=""
  for f in $(find "$ROOT" -name '*.sh' -not -path '*/.git/*' -not -path '*/node_modules/*') "$ROOT"/home/.local/bin/*; do
    [ -f "$f" ] && files="$files $f"
  done
  # shellcheck disable=SC2086
  [ -z "$files" ] || shellcheck -x $files || rc=1
else
  echo "Hinweis: shellcheck nicht installiert – übersprungen"
fi

if [ "$rc" -eq 0 ]; then echo "ALLE TESTS BESTANDEN"; else echo "TESTS FEHLGESCHLAGEN"; fi
exit "$rc"
