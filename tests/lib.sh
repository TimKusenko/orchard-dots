#!/usr/bin/env bash
# Gemeinsame Test-Helfer (kompatibel mit bash 3.2).
FAILS=0
PASSES=0
# Die Erwartungen in den Tests sind deutsch, egal welche Sprache das System hat.
# Sprachtests setzen ORCHARD_LANG selbst oder entfernen es (env -u).
export ORCHARD_LANG=de

assert_eq() {
  local label="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    PASSES=$((PASSES + 1))
  else
    FAILS=$((FAILS + 1))
    printf 'FEHLER: %s\n  erwartet: %s\n  ist:      %s\n' "$label" "$expected" "$actual"
  fi
}

assert_file() {
  if [ -f "$1" ]; then
    PASSES=$((PASSES + 1))
  else
    FAILS=$((FAILS + 1))
    printf 'FEHLER: Datei fehlt: %s\n' "$1"
  fi
}

assert_not_file() {
  if [ ! -e "$1" ]; then
    PASSES=$((PASSES + 1))
  else
    FAILS=$((FAILS + 1))
    printf 'FEHLER: Datei sollte nicht existieren: %s\n' "$1"
  fi
}

finish() {
  printf '%s: %d bestanden, %d fehlgeschlagen\n' "$(basename "$0")" "$PASSES" "$FAILS"
  [ "$FAILS" -eq 0 ] || exit 1
  exit 0
}
