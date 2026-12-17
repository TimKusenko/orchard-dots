#!/usr/bin/env bash
# Prüft dev/sync.sh gegen ein lokales Zielverzeichnis (ORCHARD_TARGET=/pfad).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SYNC="$ROOT/dev/sync.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --- Grundfälle ---------------------------------------------------------
T="$TMP/ziel"
mkdir -p "$T/.config/hypr" "$T/.config/quickshell/orchard" "$T/.config/quickshell/andere"
echo x > "$T/.config/hypr/eigene.conf"
echo x > "$T/.config/quickshell/orchard/alt.qml"
echo x > "$T/.config/quickshell/andere/x.qml"

ORCHARD_TARGET="$T" bash "$SYNC" >/dev/null 2>&1
assert_eq "Sync endet mit Exit 0" "0" "$?"
assert_file "$T/.config/quickshell/orchard/shell.qml"
assert_file "$T/.config/hypr/eigene.conf"
assert_not_file "$T/.config/quickshell/orchard/alt.qml"
assert_file "$T/.config/quickshell/andere/x.qml"
[ -d "$T/.config/orchard" ] && d=ja || d=nein
assert_eq ".config/orchard/ wird angelegt" "ja" "$d"

# --- --dry-run ----------------------------------------------------------
D="$TMP/trocken"
mkdir -p "$D"
ORCHARD_TARGET="$D" bash "$SYNC" --dry-run >/dev/null 2>&1
assert_eq "--dry-run endet mit Exit 0" "0" "$?"
assert_eq "--dry-run legt nichts an" "" "$(ls -A "$D")"

# --- Ziel nicht erreichbar ----------------------------------------------
err="$(ORCHARD_TARGET="nichtda.invalid:" bash "$SYNC" 2>&1 >/dev/null)"
assert_eq "unerreichbar: Exit 2" "2" "$?"
case "$err" in
  *"Acer nicht erreichbar (nichtda.invalid:)"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "unerreichbar: Meldung auf stderr" "ja" "$ok"

# --- Animations-Symlink (Repo per ORCHARD_REPO überschrieben) ------------
R="$TMP/repo"
mkdir -p "$R/home/.config/hypr/orchard"
echo "# profil" > "$R/home/.config/hypr/orchard/animations-ausgewogen.conf"
echo "# profil" > "$R/home/.config/hypr/orchard/animations-sparsam.conf"
S="$TMP/ziel2"
mkdir -p "$S"
ORCHARD_REPO="$R" ORCHARD_TARGET="$S" bash "$SYNC" >/dev/null 2>&1
assert_file "$S/.config/hypr/orchard/animations-ausgewogen.conf"
assert_eq "Symlink zeigt relativ aufs Profil" "orchard/animations-ausgewogen.conf" \
  "$(readlink "$S/.config/hypr/orchard-animations.conf")"

# Vorhandener Symlink (gewähltes Profil) bleibt erhalten
ln -sfn orchard/animations-sparsam.conf "$S/.config/hypr/orchard-animations.conf"
ORCHARD_REPO="$R" ORCHARD_TARGET="$S" bash "$SYNC" >/dev/null 2>&1
assert_eq "bestehender Symlink wird nicht überschrieben" "orchard/animations-sparsam.conf" \
  "$(readlink "$S/.config/hypr/orchard-animations.conf")"

# Ohne Profil im Repo kein Symlink
S2="$TMP/ziel3"
mkdir -p "$S2" "$TMP/leer/home/.config/quickshell/orchard"
echo q > "$TMP/leer/home/.config/quickshell/orchard/shell.qml"
ORCHARD_REPO="$TMP/leer" ORCHARD_TARGET="$S2" bash "$SYNC" >/dev/null 2>&1
assert_not_file "$S2/.config/hypr/orchard-animations.conf"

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
