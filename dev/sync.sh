#!/usr/bin/env bash
# Live-Sync vom Entwicklungsrechner auf den Zielrechner (per rsync/SSH):
#   shell/             → ~/.config/quickshell/caelestia/   (mit --delete, ohne build/ und .git*)
#   overlay/caelestia/ → ~/.config/caelestia/              (ohne --delete)
#     Ausnahme shell.json, orchard.json, hypr-vars.lua und hypr-user.lua: Einstellungs-
#     dateien des Nutzers (in shell.json schreiben Caelestias Einstellungs-App und orchard-style, in
#     hypr-vars.lua orchard-style). Sie werden nur angelegt, wenn sie fehlen
#     (rsync --ignore-existing), und nie überschrieben oder gesichert.
#   home/.local/bin/   → ~/.local/bin/                     (ohne --delete, falls vorhanden)
# ~/.config/hypr/ wird nie angefasst. Quickshell lädt selbst neu; nur wenn sich
# eine hypr-*.lua tatsächlich ändert, wird `hyprctl reload` ausgelöst.
#
#   ORCHARD_TARGET=mein-pc: dev/sync.sh [--watch] [--dry-run]
#
# Umgebung:
#   ORCHARD_TARGET  Ziel, Pflichtangabe: SSH-Alias oder nutzer@rechner mit „:“ am Ende.
#                   Beginnt der Wert mit „/“, gilt er als lokales Verzeichnis (install.sh,
#                   Tests).
#                   Das Präfix darf keine Leerzeichen enthalten.
#   ORCHARD_REPO    Repo-Wurzel, Standard: das Verzeichnis über dev/ (für Tests).
#   ORCHARD_LANG    de oder en; sonst entscheidet LC_ALL, LC_MESSAGES, LANG
set -euo pipefail

# Sprache: ORCHARD_LANG (de|en), sonst LC_ALL, LC_MESSAGES, LANG. msg "deutsch" "english"
case "${ORCHARD_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in de*) L=de ;; *) L=en ;; esac
msg() { if [ "$L" = de ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }

REPO="${ORCHARD_REPO:-$(cd "$(dirname "$0")/.." && pwd)}"
TARGET="${ORCHARD_TARGET:-}"
WATCH=0
DRY=0

for arg in "$@"; do
  case "$arg" in
    --watch) WATCH=1 ;;
    --dry-run) DRY=1 ;;
    -h | --help)
      msg "Aufruf: ORCHARD_TARGET=ZIEL dev/sync.sh [--watch] [--dry-run]

  ORCHARD_TARGET  Zielrechner (SSH-Alias mit Doppelpunkt, z. B. mein-pc:) oder ein
                  lokales Verzeichnis (/pfad). Pflichtangabe.
  --watch         bei jeder Änderung erneut synchronisieren (braucht fswatch)
  --dry-run       nur anzeigen, nichts ändern" \
        "Usage: ORCHARD_TARGET=TARGET dev/sync.sh [--watch] [--dry-run]

  ORCHARD_TARGET  target machine (SSH alias with a colon, e.g. my-pc:) or a local
                  folder (/path). Required.
  --watch         sync again on every change (needs fswatch)
  --dry-run       only show, change nothing"
      exit 0
      ;;
    *)
      msg "Unbekannte Option: $arg" "Unknown option: $arg" >&2
      exit 64
      ;;
  esac
done

if [ -z "$TARGET" ]; then
  msg "ORCHARD_TARGET fehlt: Es muss feststehen, auf welchen Zielrechner synchronisiert wird.
Beispiel (mein-pc ist ein Name aus ~/.ssh/config): ORCHARD_TARGET=mein-pc: dev/sync.sh" \
    "ORCHARD_TARGET is missing: please say which target machine to sync to.
Example (my-pc is a name from ~/.ssh/config): ORCHARD_TARGET=my-pc: dev/sync.sh" >&2
  exit 2
fi

if [ "$WATCH" -eq 1 ] && ! command -v fswatch >/dev/null 2>&1; then
  msg "fswatch fehlt. Installieren mit: brew install fswatch (macOS) oder sudo pacman -S fswatch (Arch)" \
    "fswatch is missing. Install it with: brew install fswatch (macOS) or sudo pacman -S fswatch (Arch)" >&2
  exit 3
fi

# Schutz: ein leeres/unvollständiges shell/ würde per --delete das Ziel leeren.
if [ -d "$REPO/shell" ] && [ ! -f "$REPO/shell/shell.qml" ]; then
  msg "shell/ ist unvollständig (shell.qml fehlt) – Abbruch, damit nichts gelöscht wird." \
    "shell/ is incomplete (shell.qml is missing) – stopping so that nothing gets deleted." >&2
  exit 1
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
  msg "Zielrechner nicht erreichbar ($TARGET). Läuft dort SSH, sind beide im selben Netz und ist dein SSH-Schlüssel geladen (ssh-add)?" \
    "Target not reachable ($TARGET). Is SSH running, are both on the same network and is your SSH key loaded (ssh-add)?" >&2
  return 1
}

# Overlay-Dateien, die dem Nutzer gehören: werden nie überschrieben und nie gesichert.
# (Gleiche Liste in install.sh.)
USER_SETTINGS="shell.json orchard.json hypr-vars.lua hypr-user.lua"

# rsync mit Auflistung der Änderungen (-i). OUT enthält die Liste; im Probelauf wird
# sie angezeigt.
OUT=""
run_rsync() {
  OUT="$(rsync -i "$@")"
  if [ -n "$OUT" ] && [ "$DRY" -eq 1 ]; then printf '%s\n' "$OUT"; fi
  return 0
}

# Verzeichnis-Paar synchronisieren: sync_dir <quelle-abs> <ziel-rel> <delete:0|1> [rsync-optionen…]
sync_dir() {
  local src="$1" rel="$2" del="$3"
  shift 3
  [ -d "$src" ] || return 0
  local -a opts=(-a --exclude '.DS_Store' "$@")
  if [ "$del" -eq 1 ]; then
    opts+=(--delete --exclude 'build/' --exclude '.git*')
  fi
  [ "$DRY" -eq 1 ] && opts+=(--dry-run)
  [ "$DRY" -eq 1 ] || run_target "mkdir -p '$rel'"
  run_rsync "${opts[@]}" "$src/" "$(dest "$rel")/"
  return 0
}

# Beim ersten Sync: vorhandene, abweichende Zieldateien, die das Overlay gleich
# überschreibt, einmalig als <name>.vor-orchard sichern (nie eine vorhandene Sicherung
# überschreiben). Die Marke .config/caelestia/.orchard-erstlauf verhindert, dass
# spätere Syncs die eigene Orchard-Kopie sichern.
is_user_setting() {
  local u
  for u in $USER_SETTINGS; do [ "$1" = "$u" ] && return 0; done
  return 1
}

backup_first_sync() {
  local base="$1" f rel sum script
  script="mkdir -p '.config/caelestia'; if [ ! -e '.config/caelestia/.orchard-erstlauf' ]; then"
  while IFS= read -r f; do
    rel="${f#"$base"/}"
    is_user_setting "$rel" && continue
    sum="$(cksum <"$f" | cut -d' ' -f1,2)"
    script="$script t='.config/caelestia/$rel'; if [ -f \"\$t\" ] && [ ! -L \"\$t\" ] && [ ! -e \"\$t.vor-orchard\" ] && [ \"\$(cksum <\"\$t\" | cut -d' ' -f1,2)\" != '$sum' ]; then cp -p \"\$t\" \"\$t.vor-orchard\" || exit 1; fi;"
  done < <(find "$base" -type f ! -name '.DS_Store' | sort)
  script="$script touch '.config/caelestia/.orchard-erstlauf'; fi"
  run_script "$script"
}

sync_once() {
  HYPR_CHANGED=0

  sync_dir "$REPO/shell" ".config/quickshell/caelestia" 1

  local ov="$REPO/overlay/caelestia"
  if [ -d "$ov" ]; then
    [ "$DRY" -eq 1 ] || backup_first_sync "$ov" || return 1
    local -a excl=()
    local u
    for u in $USER_SETTINGS; do excl+=(--exclude "/$u"); done
    sync_dir "$ov" ".config/caelestia" 0 "${excl[@]}"
    if grep -Eq 'hypr-[^/ ]*\.lua$' <<<"$OUT"; then HYPR_CHANGED=1; fi
    # Nutzer-Einstellungen: nur anlegen, nie überschreiben.
    for u in $USER_SETTINGS; do
      [ -f "$ov/$u" ] || continue
      local -a ign=(-a --ignore-existing)
      [ "$DRY" -eq 1 ] && ign+=(--dry-run)
      run_rsync "${ign[@]}" "$ov/$u" "$(dest ".config/caelestia")/"
      case "$u" in hypr-*.lua) [ -z "$OUT" ] || HYPR_CHANGED=1 ;; esac
    done
  fi

  sync_dir "$REPO/home/.local/bin" ".local/bin" 0

  if [ "$DRY" -eq 1 ]; then
    msg "Probelauf – nichts geändert" "Dry run – nothing changed"
    return 0
  fi

  # Hyprland nur bei geänderter hypr-*.lua neu laden (nur per SSH; läuft Hyprland
  # nicht, wird der Fehler ignoriert). Bei lokalem Ziel wird nur die Entscheidung gemeldet.
  if [ "$HYPR_CHANGED" -eq 1 ]; then
    if [ "$LOCAL" -eq 0 ]; then
      # shellcheck disable=SC2016 # Expansion soll erst auf dem Zielrechner passieren
      run_target 'export HYPRLAND_INSTANCE_SIGNATURE="$(ls -t "/run/user/$(id -u)/hypr" 2>/dev/null | head -n1)"; hyprctl reload' >/dev/null 2>&1 || true
      msg "Hyprland neu geladen" "Hyprland reloaded"
    else
      msg "Hyprland neu geladen (lokales Ziel: kein hyprctl)" "Hyprland reloaded (local target: no hyprctl)"
    fi
  else
    msg "Hyprland unverändert" "Hyprland unchanged"
  fi
}

check_target || exit 2

sync_once
if [ "$DRY" -eq 0 ]; then msg "Synchronisiert → $TARGET" "Synced → $TARGET"; fi

if [ "$WATCH" -eq 1 ]; then
  msg "Beobachte shell/, overlay/ und home/ (Strg+C beendet)…" "Watching shell/, overlay/ and home/ (Ctrl+C to stop)…"
  WATCH_DIRS=()
  for d in shell overlay home; do
    [ -d "$REPO/$d" ] && WATCH_DIRS+=("$REPO/$d")
  done
  if [ "${#WATCH_DIRS[@]}" -eq 0 ]; then
    msg "Nichts zu beobachten (shell/, overlay/, home/ fehlen)." "Nothing to watch (shell/, overlay/, home/ are missing)." >&2
    exit 1
  fi
  fswatch -o "${WATCH_DIRS[@]}" | while read -r _; do
    sync_once && msg "Synchronisiert → $TARGET ($(date +%H:%M:%S))" "Synced → $TARGET ($(date +%H:%M:%S))"
  done
fi
