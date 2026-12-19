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

# Statische Prüfung mit shellcheck (falls installiert).
if command -v shellcheck >/dev/null 2>&1; then
  echo "== shellcheck"
  # bin/ enthält auch Python-Helfer; die prüft py_compile weiter unten.
  skripte=()
  for f in bin/*; do head -1 "$f" | grep -q bash && skripte+=("$f"); done
  shellcheck -x ./*.sh "${skripte[@]}" login/orchard-login login/oberflaeche tests/*.sh dev/*.sh dev/vm/*.sh dev/vm/gast/*.sh || rc=1
else
  echo "Hinweis: shellcheck nicht installiert – übersprungen"
fi

for f in bin/* dev/*.py; do
  head -1 "$f" | grep -q python3 || continue
  python3 -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1])' "$f" || rc=1
done

if [ "$rc" -eq 0 ]; then echo "ALLE TESTS BESTANDEN"; else echo "TESTS FEHLGESCHLAGEN"; fi
exit "$rc"
