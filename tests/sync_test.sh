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

# --- Eigene Hyprland-Datei bleibt, vorhandene Hauptdatei wird einmalig gesichert ----
E="$TMP/ziel-eigen"
mkdir -p "$E/.config/hypr"
echo "-- meine Einstellungen" > "$E/.config/hypr/eigene.lua"
echo "-- mein altes hyprland" > "$E/.config/hypr/hyprland.lua"
echo "# mein altes lock" > "$E/.config/hypr/hyprlock.conf"
ORCHARD_TARGET="$E" bash "$SYNC" >/dev/null 2>&1
assert_eq "eigene.lua bleibt unberührt" "-- meine Einstellungen" "$(cat "$E/.config/hypr/eigene.lua")"
assert_eq "hyprland.lua.vor-orchard enthält das Alte" "-- mein altes hyprland" "$(cat "$E/.config/hypr/hyprland.lua.vor-orchard" 2>/dev/null)"
assert_eq "hyprlock.conf.vor-orchard enthält das Alte" "# mein altes lock" "$(cat "$E/.config/hypr/hyprlock.conf.vor-orchard" 2>/dev/null)"
if cmp -s "$ROOT/home/.config/hypr/hyprland.lua" "$E/.config/hypr/hyprland.lua"; then c=ja; else c=nein; fi
assert_eq "hyprland.lua wurde durch Orchard-Version ersetzt" "ja" "$c"
assert_not_file "$E/.config/hypr/hypridle.conf.vor-orchard"
# Zweiter Sync sichert die Orchard-Kopie nicht erneut und überschreibt die Sicherung nicht
echo "-- zwischendurch geändert" > "$E/.config/hypr/hyprland.lua"
ORCHARD_TARGET="$E" bash "$SYNC" >/dev/null 2>&1
assert_eq "Sicherung bleibt die erste" "-- mein altes hyprland" "$(cat "$E/.config/hypr/hyprland.lua.vor-orchard")"
# Erster Sync auf leeres Ziel: später keine Sicherung der eigenen Orchard-Kopie
F="$TMP/ziel-leer"
mkdir -p "$F"
ORCHARD_TARGET="$F" bash "$SYNC" >/dev/null 2>&1
ORCHARD_TARGET="$F" bash "$SYNC" >/dev/null 2>&1
assert_not_file "$F/.config/hypr/hyprland.lua.vor-orchard"

# --- Reload nur bei Hyprland-Änderungen -----------------------------------
RR="$TMP/repo2"
mkdir -p "$RR/home/.config/hypr" "$RR/home/.config/quickshell/orchard"
echo "-- a" > "$RR/home/.config/hypr/hyprland.lua"
echo "Item {}" > "$RR/home/.config/quickshell/orchard/shell.qml"
RT="$TMP/ziel-reload"
mkdir -p "$RT"
out="$(ORCHARD_REPO="$RR" ORCHARD_TARGET="$RT" bash "$SYNC" 2>&1)"
case "$out" in *"Hyprland neu geladen"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "erster Sync: Reload" "ja" "$ok"
out="$(ORCHARD_REPO="$RR" ORCHARD_TARGET="$RT" bash "$SYNC" 2>&1)"
case "$out" in *"Hyprland unverändert"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "unveränderter Sync: kein Reload" "ja" "$ok"
echo "Item { width: 1 }" > "$RR/home/.config/quickshell/orchard/shell.qml"
out="$(ORCHARD_REPO="$RR" ORCHARD_TARGET="$RT" bash "$SYNC" 2>&1)"
case "$out" in *"Hyprland unverändert"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "nur QML geändert: kein Reload" "ja" "$ok"
echo "-- b geändert" > "$RR/home/.config/hypr/hyprland.lua"
out="$(ORCHARD_REPO="$RR" ORCHARD_TARGET="$RT" bash "$SYNC" 2>&1)"
case "$out" in *"Hyprland neu geladen"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "Hyprland-Datei geändert: Reload" "ja" "$ok"

# --- --dry-run zeigt die geplanten Änderungen -----------------------------
echo "-- c noch mal anders" > "$RR/home/.config/hypr/hyprland.lua"
out="$(ORCHARD_REPO="$RR" ORCHARD_TARGET="$RT" bash "$SYNC" --dry-run 2>&1)"
case "$out" in *"hyprland.lua"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "--dry-run listet geplante Änderung" "ja" "$ok"
case "$out" in *"Probelauf – nichts geändert"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "--dry-run meldet Probelauf" "ja" "$ok"
case "$out" in *"Synchronisiert"*) ok=nein ;; *) ok=ja ;; esac
assert_eq "--dry-run meldet nicht Synchronisiert" "ja" "$ok"
assert_eq "--dry-run ändert nichts" "-- b geändert" "$(cat "$RT/.config/hypr/hyprland.lua")"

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
echo "# profil" > "$R/home/.config/hypr/orchard/animations-ausgewogen.lua"
echo "# profil" > "$R/home/.config/hypr/orchard/animations-sparsam.lua"
S="$TMP/ziel2"
mkdir -p "$S"
ORCHARD_REPO="$R" ORCHARD_TARGET="$S" bash "$SYNC" >/dev/null 2>&1
assert_file "$S/.config/hypr/orchard/animations-ausgewogen.lua"
assert_eq "Symlink zeigt relativ aufs Profil" "orchard/animations-ausgewogen.lua" \
  "$(readlink "$S/.config/hypr/orchard-animations.lua")"

# Vorhandener Symlink (gewähltes Profil) bleibt erhalten
ln -sfn orchard/animations-sparsam.lua "$S/.config/hypr/orchard-animations.lua"
ORCHARD_REPO="$R" ORCHARD_TARGET="$S" bash "$SYNC" >/dev/null 2>&1
assert_eq "bestehender Symlink wird nicht überschrieben" "orchard/animations-sparsam.lua" \
  "$(readlink "$S/.config/hypr/orchard-animations.lua")"

# Ohne Profil im Repo kein Symlink
S2="$TMP/ziel3"
mkdir -p "$S2" "$TMP/leer/home/.config/quickshell/orchard"
echo q > "$TMP/leer/home/.config/quickshell/orchard/shell.qml"
ORCHARD_REPO="$TMP/leer" ORCHARD_TARGET="$S2" bash "$SYNC" >/dev/null 2>&1
assert_not_file "$S2/.config/hypr/orchard-animations.lua"

# --- Symlink-Stufe aus config.json ---------------------------------------
L="$TMP/ziel-stufe"
mkdir -p "$L/.config/orchard"
echo '{"performance":"sparsam"}' > "$L/.config/orchard/config.json"
ORCHARD_REPO="$R" ORCHARD_TARGET="$L" bash "$SYNC" >/dev/null 2>&1
assert_eq "Symlink folgt config.json (sparsam)" "orchard/animations-sparsam.lua" \
  "$(readlink "$L/.config/hypr/orchard-animations.lua")"
L2="$TMP/ziel-stufe2"
mkdir -p "$L2/.config/orchard"
echo '{"performance":"turbo"}' > "$L2/.config/orchard/config.json"
ORCHARD_REPO="$R" ORCHARD_TARGET="$L2" bash "$SYNC" >/dev/null 2>&1
assert_eq "unbekannte Stufe: ausgewogen" "orchard/animations-ausgewogen.lua" \
  "$(readlink "$L2/.config/hypr/orchard-animations.lua")"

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
