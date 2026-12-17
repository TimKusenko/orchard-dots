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

# JS-Tests nur, wenn es welche gibt (explizite Dateiliste statt Verzeichnis).
JS_FILES=()
for f in "$ROOT"/tests/js/*.test.mjs; do
  [ -e "$f" ] && JS_FILES+=("$f")
done
if [ "${#JS_FILES[@]}" -gt 0 ]; then
  echo "== node --test tests/js/*.test.mjs"
  if command -v node >/dev/null 2>&1; then
    node --test "${JS_FILES[@]}" || rc=1
  else
    echo "FEHLER: node fehlt, JS-Tests können nicht laufen"
    rc=1
  fi
fi

# Statische Prüfung mit shellcheck (falls installiert). shell/ ist fremder Code (Caelestia-Fork) und wird ausgelassen.
if command -v shellcheck >/dev/null 2>&1; then
  echo "== shellcheck"
  SC_FILES=()
  while IFS= read -r -d '' f; do
    SC_FILES+=("$f")
  done < <(find "$ROOT" \( -name .git -o -name node_modules -o -name .superpowers -o -path "$ROOT/shell" \) -prune -o \
    \( -name '*.sh' -o -path "$ROOT/home/.local/bin/*" \) -type f -print0)
  if [ "${#SC_FILES[@]}" -gt 0 ]; then
    shellcheck -x "${SC_FILES[@]}" || rc=1
  fi
else
  echo "Hinweis: shellcheck nicht installiert – übersprungen"
fi

if [ "$rc" -eq 0 ]; then echo "ALLE TESTS BESTANDEN"; else echo "TESTS FEHLGESCHLAGEN"; fi
exit "$rc"
