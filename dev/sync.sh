#!/usr/bin/env bash
# Live-Sync Mac → Acer: kopiert die Dateien aus home/ per rsync (SSH) aufs Ziel.
# Quickshell lädt selbst neu; bei Hyprland-Änderungen wird `hyprctl reload` ausgelöst.
#
#   dev/sync.sh [--watch] [--dry-run]
#
# Umgebung:
#   ORCHARD_TARGET  Ziel, Standard „acer:“ (SSH-Alias). Beginnt der Wert mit „/“,
#                   gilt er als lokales Verzeichnis (für Tests).
#   ORCHARD_REPO    Repo-Wurzel, Standard: das Verzeichnis über dev/ (für Tests).
set -euo pipefail

REPO="${ORCHARD_REPO:-$(cd "$(dirname "$0")/.." && pwd)}"
TARGET="${ORCHARD_TARGET:-acer:}"
WATCH=0
DRY=0

for arg in "$@"; do
  case "$arg" in
    --watch) WATCH=1 ;;
    --dry-run) DRY=1 ;;
    -h | --help)
      echo "Aufruf: dev/sync.sh [--watch] [--dry-run]"
      exit 0
      ;;
    *)
      echo "Unbekannte Option: $arg" >&2
      exit 64
      ;;
  esac
done

if [ "$WATCH" -eq 1 ] && ! command -v fswatch >/dev/null 2>&1; then
  echo "fswatch fehlt. Installieren mit: brew install fswatch" >&2
  exit 3
fi

# Ziel zerlegen: lokal (/pfad) oder SSH (host:pfad).
LOCAL=0
HOST=""
PREFIX=""
case "$TARGET" in
  /*)
    LOCAL=1
    PREFIX="${TARGET%/}"
    ;;
  *)
    HOST="${TARGET%%:*}"
    PREFIX="${TARGET#*:}"
    [ "$PREFIX" = "$TARGET" ] && PREFIX=""
    ;;
esac

# Zielpfad für rsync (relativ zum Home bzw. Zielverzeichnis).
dest() {
  if [ "$LOCAL" -eq 1 ]; then
    printf '%s/%s' "$PREFIX" "$1"
  elif [ -n "$PREFIX" ]; then
    printf '%s:%s/%s' "$HOST" "${PREFIX%/}" "$1"
  else
    printf '%s:%s' "$HOST" "$1"
  fi
}

# Befehl auf dem Ziel ausführen (im Zielverzeichnis bzw. Home).
run_target() {
  if [ "$LOCAL" -eq 1 ]; then
    (cd "$PREFIX" && sh -c "$1")
  elif [ -n "$PREFIX" ]; then
    # shellcheck disable=SC2029 # Expansion auf dem Client ist gewollt
    ssh "$HOST" "cd '${PREFIX%/}' && $1"
  else
    # shellcheck disable=SC2029
    ssh "$HOST" "$1"
  fi
}

check_target() {
  if [ "$LOCAL" -eq 1 ]; then
    [ -d "$PREFIX" ] && return 0
  else
    ssh -o ConnectTimeout=5 -o BatchMode=yes "$HOST" true >/dev/null 2>&1 && return 0
  fi
  echo "Acer nicht erreichbar ($TARGET). Läuft SSH und seid ihr im selben WLAN?" >&2
  return 1
}

# Verzeichnis-Paar synchronisieren: sync_dir <quelle-relativ> <delete:0|1>
sync_dir() {
  local rel="$1" del="$2" src="$REPO/home/$1"
  [ -d "$src" ] || return 0
  local -a opts=(-a)
  [ "$del" -eq 1 ] && opts+=(--delete)
  [ "$DRY" -eq 1 ] && opts+=(--dry-run)
  [ "$DRY" -eq 1 ] || run_target "mkdir -p '$rel'"
  rsync "${opts[@]}" "$src/" "$(dest "$rel")/"
  case "$rel" in .config/hypr*) HYPR_CHANGED=1 ;; esac
}

sync_once() {
  HYPR_CHANGED=0

  sync_dir ".config/quickshell/orchard" 1
  sync_dir ".config/hypr/orchard" 1

  # Einzelne Hyprland-Dateien (ohne --delete, Eigenes auf dem Acer bleibt).
  local -a confs=()
  local f
  for f in "$REPO"/home/.config/hypr/*.conf "$REPO"/home/.config/hypr/*.lua; do
    [ -f "$f" ] && confs+=("$f")
  done
  if [ "${#confs[@]}" -gt 0 ]; then
    local -a opts=(-a)
    [ "$DRY" -eq 1 ] && opts+=(--dry-run)
    [ "$DRY" -eq 1 ] || run_target "mkdir -p '.config/hypr'"
    rsync "${opts[@]}" "${confs[@]}" "$(dest ".config/hypr")/"
    HYPR_CHANGED=1
  fi

  sync_dir ".local/bin" 0

  [ "$DRY" -eq 1 ] && return 0

  # .config/orchard/ muss existieren, damit Quickshell ein später angelegtes config.json sieht.
  run_target "mkdir -p '.config/orchard'"

  # Laufzeit-Profil für Animationen: nur anlegen, nie überschreiben.
  if [ -f "$REPO/home/.config/hypr/orchard/animations-ausgewogen.lua" ]; then
    run_target "[ -e '.config/hypr/orchard-animations.lua' ] || [ -L '.config/hypr/orchard-animations.lua' ] || ln -s 'orchard/animations-ausgewogen.lua' '.config/hypr/orchard-animations.lua'"
  fi

  # Hyprland neu laden (nur per SSH; läuft Hyprland nicht, wird der Fehler ignoriert).
  if [ "$HYPR_CHANGED" -eq 1 ] && [ "$LOCAL" -eq 0 ]; then
    # shellcheck disable=SC2016 # Expansion soll erst auf dem Acer passieren
    run_target 'export HYPRLAND_INSTANCE_SIGNATURE="$(ls -t "/run/user/$(id -u)/hypr" 2>/dev/null | head -n1)"; hyprctl reload' >/dev/null 2>&1 || true
  fi
}

check_target || exit 2

sync_once
echo "Synchronisiert → $TARGET"

if [ "$WATCH" -eq 1 ]; then
  echo "Beobachte $REPO/home (Strg+C beendet)…"
  fswatch -o "$REPO/home" | while read -r _; do
    sync_once && echo "Synchronisiert → $TARGET ($(date +%H:%M:%S))"
  done
fi
