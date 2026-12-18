#!/usr/bin/env bash
# Prüft dev/sync.sh gegen ein lokales Zielverzeichnis (ORCHARD_TARGET=/pfad)
# und ein kleines Fake-Repo (ORCHARD_REPO), damit die Tests schnell bleiben.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SYNC="$ROOT/dev/sync.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Fake-Repo: shell/ (mit build/), overlay/caelestia/ und home/.local/bin.
REPO="$TMP/repo"
mkdir -p "$REPO/shell/modules" "$REPO/shell/build" "$REPO/overlay/caelestia" "$REPO/home/.local/bin"
echo "// shell" >"$REPO/shell/shell.qml"
echo "// modul" >"$REPO/shell/modules/a.qml"
echo "artefakt" >"$REPO/shell/build/x.o"
echo "gitkram" >"$REPO/shell/.gitignore"
echo '{"orchard":true}' >"$REPO/overlay/caelestia/shell.json"
echo "return {}" >"$REPO/overlay/caelestia/hypr-vars.lua"
echo "-- user" >"$REPO/overlay/caelestia/hypr-user.lua"
echo "-- zusatz" >"$REPO/overlay/caelestia/hypr-zusatz.lua" # gehört Orchard, nicht dem Nutzer
echo '#!/bin/sh' >"$REPO/home/.local/bin/orchard-tool"

run_sync() { # run_sync <ziel> [args…]
  local t="$1"
  shift
  ORCHARD_REPO="$REPO" ORCHARD_TARGET="$t" bash "$SYNC" "$@" 2>&1
}

# --- Ohne ORCHARD_TARGET: verständliche Meldung, Exit 2, kein SSH-Versuch ---
mkdir -p "$TMP/falle"
printf '#!/bin/sh\necho ssh >>"%s/ssh-benutzt"\nexit 1\n' "$TMP" >"$TMP/falle/ssh"
chmod +x "$TMP/falle/ssh"
ohne_ziel() { env -u ORCHARD_TARGET PATH="$TMP/falle:$PATH" ORCHARD_REPO="$REPO" "$@" 2>&1; }
err="$(ohne_ziel bash "$SYNC")"
assert_eq "ohne Ziel: Exit 2" "2" "$?"
case "$err" in *"ORCHARD_TARGET fehlt"*"ORCHARD_TARGET=mein-pc: dev/sync.sh"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "ohne Ziel: Meldung nennt ORCHARD_TARGET mit Beispiel" "ja" "$ok"
err="$(ohne_ziel ORCHARD_TARGET= bash "$SYNC" --dry-run)"
assert_eq "leeres Ziel: Exit 2, auch bei --dry-run" "2" "$?"
err="$(ohne_ziel ORCHARD_LANG=en bash "$SYNC" --watch)"
assert_eq "en: ohne Ziel mit --watch Exit 2" "2" "$?"
case "$err" in *"ORCHARD_TARGET is missing"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "en: ohne Ziel Meldung" "ja" "$ok"
assert_not_file "$TMP/ssh-benutzt"
err="$(ohne_ziel bash "$SYNC" --help)"
assert_eq "ohne Ziel: --help geht trotzdem" "0" "$?"
case "$err" in *"ORCHARD_TARGET"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "--help nennt ORCHARD_TARGET" "ja" "$ok"

# --- Ziel nicht erreichbar ----------------------------------------------
err="$(ORCHARD_TARGET="nichtda.invalid:" bash "$SYNC" 2>&1 >/dev/null)"
assert_eq "unerreichbar: Exit 2" "2" "$?"
case "$err" in
  *"Zielrechner nicht erreichbar (nichtda.invalid:)"*) ok=ja ;;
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

# --- Grundfall: shell/ → quickshell/caelestia mit --delete ----------------
T="$TMP/ziel"
mkdir -p "$T/.config/quickshell/caelestia" "$T/.config/quickshell/andere" \
  "$T/.config/caelestia/monitors/DP-1" "$T/.config/hypr"
echo x >"$T/.config/quickshell/caelestia/alt.qml"
echo x >"$T/.config/quickshell/andere/x.qml"
echo '{"monitor":1}' >"$T/.config/caelestia/monitors/DP-1/shell.json"
echo '{"state":1}' >"$T/.config/caelestia/state.json"
echo "hypr-original" >"$T/.config/hypr/hyprland.lua"

run_sync "$T" >/dev/null
assert_eq "Sync endet mit Exit 0" "0" "$?"
assert_file "$T/.config/quickshell/caelestia/shell.qml"
assert_file "$T/.config/quickshell/caelestia/modules/a.qml"
assert_not_file "$T/.config/quickshell/caelestia/alt.qml"
assert_file "$T/.config/quickshell/andere/x.qml"
assert_not_file "$T/.config/quickshell/caelestia/build"
assert_not_file "$T/.config/quickshell/caelestia/.gitignore"
assert_eq "Monitor-Datei unverändert" '{"monitor":1}' "$(cat "$T/.config/caelestia/monitors/DP-1/shell.json")"
assert_eq "state.json unverändert" '{"state":1}' "$(cat "$T/.config/caelestia/state.json")"
assert_eq "Overlay shell.json angekommen" '{"orchard":true}' "$(cat "$T/.config/caelestia/shell.json")"
assert_file "$T/.config/caelestia/hypr-vars.lua"
assert_file "$T/.config/caelestia/hypr-user.lua"
assert_file "$T/.local/bin/orchard-tool"
assert_eq "hypr/ unverändert (Datei)" "hypr-original" "$(cat "$T/.config/hypr/hyprland.lua")"
assert_eq "hypr/ unverändert (Inhalt)" "hyprland.lua" "$(ls -A "$T/.config/hypr")"
assert_not_file "$T/.config/caelestia/shell.json.vor-orchard"


# --- Erster Sync auf leerem Ziel legt kein hypr/ an --------------------------
L="$TMP/ziel-leer"
mkdir -p "$L"
run_sync "$L" >/dev/null
assert_not_file "$L/.config/hypr"
assert_file "$L/.config/caelestia/.orchard-erstlauf"
assert_not_file "$L/.config/caelestia/shell.json.vor-orchard"

# --- Vorhandene abweichende Datei wird einmalig gesichert ------------------
E="$TMP/ziel-eigen"
mkdir -p "$E/.config/caelestia"
echo '{"meins":1}' >"$E/.config/caelestia/shell.json"
echo "-- meine vars" >"$E/.config/caelestia/hypr-vars.lua"
echo "-- meins" >"$E/.config/caelestia/hypr-user.lua"
echo "-- alt" >"$E/.config/caelestia/hypr-zusatz.lua"
run_sync "$E" >/dev/null
assert_eq "hypr-zusatz.lua.vor-orchard enthält das Alte" "-- alt" "$(cat "$E/.config/caelestia/hypr-zusatz.lua.vor-orchard" 2>/dev/null)"
assert_eq "hypr-zusatz.lua durch Overlay ersetzt" "-- zusatz" "$(cat "$E/.config/caelestia/hypr-zusatz.lua")"
# hypr-user.lua gehört dem Nutzer (eigene Hyprland-Anweisungen): bleibt, keine Sicherung.
assert_eq "hypr-user.lua: vorhandene Datei bleibt (1. Sync)" "-- meins" "$(cat "$E/.config/caelestia/hypr-user.lua")"
assert_not_file "$E/.config/caelestia/hypr-user.lua.vor-orchard"
# hypr-vars.lua gehört dem Nutzer (orchard-style schreibt hinein): bleibt, keine Sicherung.
assert_eq "hypr-vars.lua: vorhandene Datei bleibt (1. Sync)" "-- meine vars" "$(cat "$E/.config/caelestia/hypr-vars.lua")"
assert_not_file "$E/.config/caelestia/hypr-vars.lua.vor-orchard"
# shell.json gehört dem Nutzer (Nexus schreibt hinein): bleibt, keine Sicherung.
assert_eq "shell.json: vorhandene Datei bleibt (1. Sync)" '{"meins":1}' "$(cat "$E/.config/caelestia/shell.json")"
assert_not_file "$E/.config/caelestia/shell.json.vor-orchard"
# Zweiter Sync überschreibt die Sicherung nicht
echo "-- zwischendurch" >"$E/.config/caelestia/hypr-user.lua"
echo "-- zwischendurch" >"$E/.config/caelestia/hypr-zusatz.lua"
echo '{"zwischendurch":1}' >"$E/.config/caelestia/shell.json"
run_sync "$E" >/dev/null
assert_eq "Sicherung bleibt die erste" "-- alt" "$(cat "$E/.config/caelestia/hypr-zusatz.lua.vor-orchard")"
assert_eq "hypr-user.lua: vorhandene Datei bleibt (späterer Sync)" "-- zwischendurch" "$(cat "$E/.config/caelestia/hypr-user.lua")"
assert_not_file "$E/.config/caelestia/hypr-user.lua.vor-orchard"
assert_eq "hypr-vars.lua: vorhandene Datei bleibt (späterer Sync)" "-- meine vars" "$(cat "$E/.config/caelestia/hypr-vars.lua")"
assert_eq "shell.json: vorhandene Datei bleibt (späterer Sync)" '{"zwischendurch":1}' "$(cat "$E/.config/caelestia/shell.json")"
assert_not_file "$E/.config/caelestia/shell.json.vor-orchard"

# --- --dry-run ----------------------------------------------------------
D="$TMP/trocken"
mkdir -p "$D"
out="$(run_sync "$D" --dry-run)"
assert_eq "--dry-run endet mit Exit 0" "0" "$?"
assert_eq "--dry-run legt nichts an" "" "$(ls -A "$D")"
case "$out" in
  *"Probelauf – nichts geändert"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "--dry-run: Probelauf-Meldung" "ja" "$ok"
case "$out" in
  *"shell.qml"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "--dry-run: Liste enthält shell.qml" "ja" "$ok"

# --- --dry-run mit abweichendem Ziel: keine Sicherung, keine Marke ---------
DD="$TMP/trocken-eigen"
mkdir -p "$DD/.config/caelestia"
echo "-- meine vars" >"$DD/.config/caelestia/hypr-vars.lua"
run_sync "$DD" --dry-run >/dev/null
assert_not_file "$DD/.config/caelestia/hypr-vars.lua.vor-orchard"
assert_not_file "$DD/.config/caelestia/.orchard-erstlauf"
assert_eq "--dry-run lässt hypr-vars.lua unverändert" "-- meine vars" "$(cat "$DD/.config/caelestia/hypr-vars.lua")"

# --- Leeres shell/ → Abbruch, Ziel unverändert --------------------------------
EMPTY="$TMP/repo-leer"
mkdir -p "$EMPTY/shell" "$EMPTY/overlay/caelestia"
echo '{}' >"$EMPTY/overlay/caelestia/shell.json"
G="$TMP/ziel-guard"
mkdir -p "$G/.config/quickshell/caelestia"
echo behalten >"$G/.config/quickshell/caelestia/shell.qml"
out="$(ORCHARD_REPO="$EMPTY" ORCHARD_TARGET="$G" bash "$SYNC" 2>&1)"
rc=$?
assert_eq "leeres shell/: Exit 1" "1" "$rc"
case "$out" in
  *"shell/ ist unvollständig (shell.qml fehlt)"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "leeres shell/: Meldung" "ja" "$ok"
assert_eq "leeres shell/: Ziel unverändert" "behalten" "$(cat "$G/.config/quickshell/caelestia/shell.qml")"
assert_not_file "$G/.config/caelestia"

# --- Reload nur bei geänderter hypr-*.lua -----------------------------------
R="$TMP/ziel-reload"
mkdir -p "$R"
run_sync "$R" >/dev/null
out="$(run_sync "$R")"
case "$out" in
  *"Hyprland unverändert"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "Reload: ohne Änderung unverändert" "ja" "$ok"
echo "-- zusatz 2" >"$REPO/overlay/caelestia/hypr-zusatz.lua"
out="$(run_sync "$R")"
case "$out" in
  *"Hyprland neu geladen"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "Reload: hypr-zusatz.lua geändert → neu geladen" "ja" "$ok"
echo "-- user 2" >"$REPO/overlay/caelestia/hypr-user.lua"
out="$(run_sync "$R")"
case "$out" in
  *"Hyprland unverändert"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "Reload: vorhandene hypr-user.lua bleibt → unverändert" "ja" "$ok"
echo "-- user" >"$REPO/overlay/caelestia/hypr-user.lua"
echo "return { x = 1 }" >"$REPO/overlay/caelestia/hypr-vars.lua"
out="$(run_sync "$R")"
case "$out" in
  *"Hyprland unverändert"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "Reload: vorhandene hypr-vars.lua bleibt → unverändert" "ja" "$ok"
rm "$R/.config/caelestia/hypr-vars.lua"
out="$(run_sync "$R")"
case "$out" in
  *"Hyprland neu geladen"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "Reload: fehlende hypr-vars.lua angelegt → neu geladen" "ja" "$ok"
echo '{"orchard":false}' >"$REPO/overlay/caelestia/shell.json"
out="$(run_sync "$R")"
case "$out" in
  *"Hyprland unverändert"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "Reload: nur shell.json geändert → unverändert" "ja" "$ok"

# --- orchard.json ist Nutzer-Einstellung: nie überschreiben ---------------
echo '{"desktopIcons":{"enabled":true}}' >"$REPO/overlay/caelestia/orchard.json"
O="$TMP/ziel-orchard"
mkdir -p "$O/.config/caelestia"
echo '{"desktopIcons":{"enabled":false}}' >"$O/.config/caelestia/orchard.json"
run_sync "$O" >/dev/null
assert_eq "orchard.json: vorhandene Datei bleibt (1. Sync)" '{"desktopIcons":{"enabled":false}}' "$(cat "$O/.config/caelestia/orchard.json")"
assert_not_file "$O/.config/caelestia/orchard.json.vor-orchard"
echo '{"desktopIcons":{"enabled":true,"iconSize":64}}' >"$REPO/overlay/caelestia/orchard.json"
run_sync "$O" >/dev/null
assert_eq "orchard.json: vorhandene Datei bleibt (späterer Sync)" '{"desktopIcons":{"enabled":false}}' "$(cat "$O/.config/caelestia/orchard.json")"
assert_eq "orchard.json: übrige Overlay-Dateien kommen trotzdem an" "-- user" "$(cat "$O/.config/caelestia/hypr-user.lua" 2>/dev/null)"
O2="$TMP/ziel-orchard-neu"
mkdir -p "$O2"
run_sync "$O2" >/dev/null
assert_eq "orchard.json: fehlende Datei wird angelegt" '{"desktopIcons":{"enabled":true,"iconSize":64}}' "$(cat "$O2/.config/caelestia/orchard.json" 2>/dev/null)"
rm -f "$REPO/overlay/caelestia/orchard.json"

# --- Echtes Repo: shell.qml kommt an --------------------------------------
if [ -f "$ROOT/shell/shell.qml" ]; then
  Z="$TMP/ziel-echt"
  mkdir -p "$Z"
  ORCHARD_TARGET="$Z" bash "$SYNC" >/dev/null 2>&1
  assert_eq "Echtes Repo: Exit 0" "0" "$?"
  assert_file "$Z/.config/quickshell/caelestia/shell.qml"
  assert_file "$Z/.config/caelestia/shell.json"
fi

# --- Englisch -------------------------------------------------------------
out="$(ORCHARD_LANG=en run_sync "$R")"
case "$out" in
  *"Hyprland unchanged"*"Synced → $R"*) ok=ja ;;
  *) ok=nein ;;
esac
assert_eq "en: Meldungen" "ja" "$ok"
err="$(ORCHARD_LANG=en ORCHARD_TARGET="nichtda.invalid:" bash "$SYNC" 2>&1 >/dev/null)"
assert_eq "en: unerreichbar Exit 2" "2" "$?"
case "$err" in *"Target not reachable (nichtda.invalid:)"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "en: unerreichbar Meldung" "ja" "$ok"

finish
