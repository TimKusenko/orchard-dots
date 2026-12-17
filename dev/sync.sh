#!/usr/bin/env bash
# Live-Sync Mac → Acer: kopiert die Dateien aus home/ per rsync (SSH) aufs Ziel.
# Quickshell lädt selbst neu; nur wenn sich Hyprland-Dateien tatsächlich ändern,
# wird `hyprctl reload` ausgelöst.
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

# Skript (POSIX sh) auf dem Ziel ausführen – per stdin, damit die Login-Shell
# des Ziels (z. B. fish) keine Rolle spielt.
run_script() {
  if [ "$LOCAL" -eq 1 ]; then
    (cd "$PREFIX" && sh -c "$1")
  elif [ -n "$PREFIX" ]; then
    # shellcheck disable=SC2029 # Expansion auf dem Client ist gewollt
    printf '%s\n' "$1" | ssh "$HOST" "cd '${PREFIX%/}' && sh -s"
  else
    printf '%s\n' "$1" | ssh "$HOST" "sh -s"
  fi
}

check_target() {
  if [ "$LOCAL" -eq 1 ]; then
    [ -d "$PREFIX" ] && return 0
  else
    ssh -o ConnectTimeout=5 -o BatchMode=yes "$HOST" true >/dev/null 2>&1 && return 0
  fi
  echo "Acer nicht erreichbar ($TARGET). Läuft SSH, seid ihr im selben WLAN und ist dein SSH-Schlüssel geladen (ssh-add)?" >&2
  return 1
}

# rsync mit Auflistung der Änderungen (-i). Im Probelauf wird die Liste angezeigt,
# sonst nur ausgewertet: setzt CHANGED=1, wenn sich etwas geändert hat (bzw. ändern würde).
CHANGED=0
run_rsync() {
  local out
  out="$(rsync -i "$@")"
  CHANGED=0
  if [ -n "$out" ]; then
    CHANGED=1
    [ "$DRY" -eq 1 ] && printf '%s\n' "$out"
  fi
  return 0
}

# Verzeichnis-Paar synchronisieren: sync_dir <quelle-relativ> <delete:0|1>
sync_dir() {
  local rel="$1" del="$2" src="$REPO/home/$1"
  [ -d "$src" ] || return 0
  local -a opts=(-a)
  [ "$del" -eq 1 ] && opts+=(--delete)
  [ "$DRY" -eq 1 ] && opts+=(--dry-run)
  [ "$DRY" -eq 1 ] || run_target "mkdir -p '$rel'"
  run_rsync "${opts[@]}" "$src/" "$(dest "$rel")/"
  case "$rel" in .config/hypr*) [ "$CHANGED" -eq 1 ] && HYPR_CHANGED=1 ;; esac
  return 0
}

# Beim ersten Sync: vorhandene, abweichende Hyprland-Dateien einmalig als
# <name>.vor-orchard sichern (nie eine vorhandene Sicherung überschreiben).
# Die Marke .config/orchard/.sync-erstlauf verhindert, dass spätere Syncs
# die eigene Orchard-Kopie sichern.
backup_first_sync() {
  local f name sum script
  script="mkdir -p '.config/hypr' '.config/orchard'; if [ ! -e '.config/orchard/.sync-erstlauf' ]; then"
  for f in "$@"; do
    name="$(basename "$f")"
    sum="$(cksum <"$f" | cut -d' ' -f1,2)"
    script="$script if [ -f '.config/hypr/$name' ] && [ ! -L '.config/hypr/$name' ] && [ ! -e '.config/hypr/$name.vor-orchard' ] && [ \"\$(cksum <'.config/hypr/$name' | cut -d' ' -f1,2)\" != '$sum' ]; then cp -p '.config/hypr/$name' '.config/hypr/$name.vor-orchard'; fi;"
  done
  script="$script touch '.config/orchard/.sync-erstlauf'; fi"
  run_script "$script"
}

sync_once() {
  HYPR_CHANGED=0

  sync_dir ".config/quickshell/orchard" 1
  sync_dir ".config/hypr/orchard" 1

  # Einzelne Hyprland-Dateien (ohne --delete). Überschrieben werden nur die
  # Dateien, die im Repo unter home/.config/hypr/ liegen; Eigenes steht in eigene.lua.
  local -a confs=()
  local f
  for f in "$REPO"/home/.config/hypr/*.conf "$REPO"/home/.config/hypr/*.lua; do
    [ -f "$f" ] && confs+=("$f")
  done
  if [ "${#confs[@]}" -gt 0 ]; then
    local -a opts=(-a)
    [ "$DRY" -eq 1 ] && opts+=(--dry-run)
    if [ "$DRY" -eq 0 ]; then
      backup_first_sync "${confs[@]}"
    fi
    run_rsync "${opts[@]}" "${confs[@]}" "$(dest ".config/hypr")/"
    [ "$CHANGED" -eq 1 ] && HYPR_CHANGED=1
  fi

  sync_dir ".local/bin" 0

  if [ "$DRY" -eq 1 ]; then
    echo "Probelauf – nichts geändert"
    return 0
  fi

  # .config/orchard/ muss existieren, damit Quickshell ein später angelegtes config.json sieht.
  run_target "mkdir -p '.config/orchard'"

  # Laufzeit-Profil für Animationen: nur anlegen, nie überschreiben. Die Stufe kommt
  # aus config.json (`performance`), bei fehlenden oder unbekannten Werten gilt ausgewogen.
  if [ -f "$REPO/home/.config/hypr/orchard/animations-ausgewogen.lua" ]; then
    # shellcheck disable=SC2016 # Expansion soll erst auf dem Ziel passieren
    run_script '[ -e ".config/hypr/orchard-animations.lua" ] || [ -L ".config/hypr/orchard-animations.lua" ] || {
  lvl=ausgewogen
  if [ -f ".config/orchard/config.json" ] && command -v jq >/dev/null 2>&1; then
    v="$(jq -r ".performance // empty" ".config/orchard/config.json" 2>/dev/null)"
    case "$v" in sparsam | ausgewogen | voll) lvl="$v" ;; esac
  fi
  [ -f ".config/hypr/orchard/animations-$lvl.lua" ] || lvl=ausgewogen
  mkdir -p ".config/hypr"
  ln -s "orchard/animations-$lvl.lua" ".config/hypr/orchard-animations.lua"
}'
  fi

  # Hyprland nur bei tatsächlichen Änderungen neu laden (nur per SSH; läuft Hyprland
  # nicht, wird der Fehler ignoriert). Bei lokalem Ziel wird nur die Entscheidung gemeldet.
  if [ "$HYPR_CHANGED" -eq 1 ]; then
    if [ "$LOCAL" -eq 0 ]; then
      # shellcheck disable=SC2016 # Expansion soll erst auf dem Acer passieren
      run_target 'export HYPRLAND_INSTANCE_SIGNATURE="$(ls -t "/run/user/$(id -u)/hypr" 2>/dev/null | head -n1)"; hyprctl reload' >/dev/null 2>&1 || true
      echo "Hyprland neu geladen"
    else
      echo "Hyprland neu geladen (lokales Ziel: kein hyprctl)"
    fi
  else
    echo "Hyprland unverändert"
  fi
}

check_target || exit 2

sync_once
if [ "$DRY" -eq 0 ]; then echo "Synchronisiert → $TARGET"; fi

if [ "$WATCH" -eq 1 ]; then
  echo "Beobachte $REPO/home (Strg+C beendet)…"
  fswatch -o "$REPO/home" | while read -r _; do
    sync_once && echo "Synchronisiert → $TARGET ($(date +%H:%M:%S))"
  done
fi
