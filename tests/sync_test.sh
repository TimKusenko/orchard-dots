#!/usr/bin/env bash
# Prüft dev/sync.sh gegen ein lokales Zielverzeichnis (ORCHARD_TARGET=/pfad).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SYNC="$ROOT/dev/sync.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# HINWEIS (Task 2, Weg A): Alle Prüfungen, die home/.config/hypr, quickshell/orchard und
# Animations-Symlink voraussetzen, sind entfernt, weil home/ weg ist. Task 3 schreibt
# dev/sync.sh und diese Datei neu (shell/ + overlay/, .vor-orchard-Sicherung, Löschgrenzen).

# --- Ziel nicht erreichbar ----------------------------------------------
err="$(ORCHARD_TARGET="nichtda.invalid:" bash "$SYNC" 2>&1 >/dev/null)"
assert_eq "unerreichbar: Exit 2" "2" "$?"
case "$err" in
  *"Acer nicht erreichbar (nichtda.invalid:)"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "unerreichbar: Meldung auf stderr" "ja" "$ok"

# --- --watch ohne fswatch (PATH nur mit den nötigen Werkzeugen) ----------
BIN="$TMP/bin"
mkdir -p "$BIN"
for tool in rsync ssh mkdir ln dirname basename cat sh; do
  p="$(command -v "$tool")" && ln -s "$p" "$BIN/$tool"
done
err="$(PATH="$BIN" ORCHARD_TARGET="$TMP/ziel4" /bin/bash "$SYNC" --watch 2>&1 >/dev/null)"
assert_eq "--watch ohne fswatch: Exit 3" "3" "$?"
case "$err" in
  *"brew install fswatch"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "--watch ohne fswatch: Installationshinweis" "ja" "$ok"

finish
