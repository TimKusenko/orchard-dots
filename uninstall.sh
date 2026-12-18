#!/usr/bin/env bash
# Orchard rückgängig machen:
#   uninstall.sh [--dry-run]
#
# Stellt die Sicherung aus ~/.local/share/orchard-dots-backup/ wieder her, die vor der
# ersten Orchard-Installation angelegt wurde (die neueste solche, falls mehrmals
# installiert und deinstalliert wurde). Was es vorher nicht gab (z. B.
# ~/.config/quickshell/caelestia/), wird entfernt. Pakete und Bilder bleiben.
# ~/.config/hypr/ wird nie angefasst.
#
# Umgebung: ORCHARD_TEST_ROOT als Ersatz für $HOME (Tests).
set -euo pipefail

DRY=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    -h | --help)
      echo "Aufruf: uninstall.sh [--dry-run]"
      exit 0
      ;;
    *)
      echo "Unbekannte Option: $arg" >&2
      exit 64
      ;;
  esac
done

fehler() {
  echo "Fehler: $*" >&2
  exit 1
}

[ "$(id -u)" != "0" ] || fehler "Bitte nicht als root oder mit sudo starten."

HOME_DIR="${ORCHARD_TEST_ROOT:-$HOME}"
BACKUP_ROOT="$HOME_DIR/.local/share/orchard-dots-backup"

BACKUPS=()
for d in "$BACKUP_ROOT"/*/; do # Glob liefert sortiert, also älteste zuerst
  [ -f "$d.orchard-ziele" ] || continue
  d="${d%/}"
  BACKUPS+=("${d##*/}")
done
[ "${#BACKUPS[@]}" -gt 0 ] || fehler "Keine Sicherung in $BACKUP_ROOT gefunden."

# Startpunkt: neueste Sicherung mit Ursprungs-Marke, sonst die neueste überhaupt.
START=""
for b in "${BACKUPS[@]}"; do
  [ -e "$BACKUP_ROOT/$b/.orchard-ursprung" ] && START="$b"
done
[ -n "$START" ] || START="${BACKUPS[${#BACKUPS[@]} - 1]}"
SB="$BACKUP_ROOT/$START"

safe_rel() {
  case "$1" in
    "" | /* | ..* | */..* | .config/hypr | .config/hypr/*) return 1 ;;
  esac
  return 0
}

echo "Stelle Sicherung $START wieder her$([ "$DRY" -eq 1 ] && echo " (Probelauf)") …"

while IFS= read -r rel; do
  safe_rel "$rel" || continue
  if [ -e "$SB/$rel" ] || [ -L "$SB/$rel" ]; then
    echo "  zurück: ~/$rel"
    if [ "$DRY" -eq 0 ]; then
      rm -rf "${HOME_DIR:?}/$rel"
      mkdir -p "$(dirname "$HOME_DIR/$rel")"
      cp -pR "$SB/$rel" "$HOME_DIR/$rel"
    fi
  fi
done <"$SB/.orchard-ziele"

# Entfernen, was es vor Orchard nicht gab (Startpunkt und alle späteren Läufe).
started=0
for b in "${BACKUPS[@]}"; do
  [ "$b" = "$START" ] && started=1
  [ "$started" -eq 1 ] || continue
  [ -f "$BACKUP_ROOT/$b/.orchard-neu" ] || continue
  while IFS= read -r rel; do
    safe_rel "$rel" || continue
    [ -e "$SB/$rel" ] && continue
    if [ -e "$HOME_DIR/$rel" ] || [ -L "$HOME_DIR/$rel" ]; then
      echo "  entfernt: ~/$rel"
      [ "$DRY" -eq 1 ] || rm -rf "${HOME_DIR:?}/$rel"
    fi
  done <"$BACKUP_ROOT/$b/.orchard-neu"
done

if [ "$DRY" -eq 1 ]; then
  echo "Probelauf – nichts geändert"
  exit 0
fi
rm -f "$BACKUP_ROOT/.installiert"

cat <<'EOF'

Orchard ist entfernt. Abmelden und neu anmelden, damit alles frisch startet.
Die Sicherungen bleiben in ~/.local/share/orchard-dots-backup/.

Bewusst stehen geblieben (bei Bedarf selbst entfernen):
  Pakete:  sudo pacman -Rns jq rsync openssh   (nur, wenn du sie sonst nicht brauchst)
           yay -Rns caelestia-shell caelestia-cli
  Bilder:  rm -rf ~/Pictures/Wallpapers/serpantinum
  Repo:    rm -rf ~/.local/share/orchard-dots
EOF
