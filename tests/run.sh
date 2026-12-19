#!/usr/bin/env bash
# Führt alle Tests aus. Exit ≠ 0, wenn irgendetwas fehlschlägt.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
rc=0

# Alle Testdateien laufen gleichzeitig, jede in eigenen Temp-Ordnern; die Ausgabe kommt danach geordnet.
AUS="$(mktemp -d)"
trap 'rm -rf "$AUS"' EXIT
pids=()
namen=()
for t in "$ROOT"/tests/*_test.sh; do
  n="$(basename "$t")"
  bash "$t" >"$AUS/$n" 2>&1 &
  pids+=("$!")
  namen+=("$n")
done
for i in "${!pids[@]}"; do
  wait "${pids[$i]}" || rc=1
  echo "== ${namen[$i]}"
  cat "$AUS/${namen[$i]}"
done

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
