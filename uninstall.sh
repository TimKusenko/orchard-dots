#!/usr/bin/env bash
# Orchard rückgängig machen:
#   uninstall.sh [--dry-run]
#
# Stellt die Sicherung aus ~/.local/share/orchard-dots-backup/ wieder her, die vor der
# ersten Orchard-Installation angelegt wurde (die neueste solche, falls mehrmals
# installiert und deinstalliert wurde). Was es vorher nicht gab (z. B.
# ~/.config/quickshell/caelestia/), wird entfernt. Pakete und Bilder bleiben; für die
# Pakete, die install.sh selbst installiert hat, gibt es am Ende einen Vorschlag.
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

if [ ! -e "$BACKUP_ROOT/.installiert" ]; then
  echo "Orchard ist nicht installiert – nichts zu tun."
  exit 0
fi

BACKUPS=()
# "*/" passt nur auf Ordner: die Vollsicherungen komplett-*.tar.gz (Dateien) sind nie dabei.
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

safe_rel() {
  case "$1" in
    "" | . | ./* | */. | */./* | *//* | /* | ..* | */..* | .config/hypr | .config/hypr/*) return 1 ;;
  esac
  return 0
}

echo "Stelle Sicherung $START wieder her$([ "$DRY" -eq 1 ] && echo " (Probelauf)") …"

# Jedes Ziel aus dem Startpunkt und allen späteren Läufen wird nach der frühesten
# Sicherung (ab Startpunkt) behandelt, die es kennt: dort gesichert → zurück,
# dort als neu vermerkt → entfernen.
plan() {
  local b started=0 rel
  for b in "${BACKUPS[@]}"; do
    [ "$b" = "$START" ] && started=1
    [ "$started" -eq 1 ] || continue
    while IFS= read -r rel; do
      case "$rel" in *[![:space:]]*) printf '%s\t%s\n' "$rel" "$b" ;; esac # leere Zeilen überspringen
    done <"$BACKUP_ROOT/$b/.orchard-ziele"
  done | awk -F'\t' '!seen[$1]++'
}

while IFS="$(printf '\t')" read -r rel b; do
  [ -n "$rel" ] && [ -n "$b" ] || continue
  case "$b" in */* | . | ..) continue ;; esac # nur direkte Unterordner der Sicherung
  [ -d "$BACKUP_ROOT/$b" ] || continue
  safe_rel "$rel" || continue
  src="$BACKUP_ROOT/$b/$rel"
  if [ -e "$src" ] || [ -L "$src" ]; then
    echo "  zurück: ~/$rel"
    if [ "$DRY" -eq 0 ]; then
      rm -rf "${HOME_DIR:?}/$rel"
      mkdir -p "$(dirname "$HOME_DIR/$rel")"
      cp -PpR "$src" "$HOME_DIR/$rel"
    fi
  elif [ -e "$HOME_DIR/$rel" ] || [ -L "$HOME_DIR/$rel" ]; then
    echo "  entfernt: ~/$rel"
    [ "$DRY" -eq 1 ] || rm -rf "${HOME_DIR:?}/$rel"
  fi
done < <(plan)

if [ "$DRY" -eq 1 ]; then
  echo "Probelauf – nichts geändert"
  exit 0
fi
rm -f "$BACKUP_ROOT/.installiert"

# Pakete, die install.sh selbst installiert hat (ab dem Startpunkt). Fehlt die Liste
# in einer Sicherung, ist das unbekannt – dann gibt es keinen Paket-Vorschlag.
pakete() {
  local b started=0 files=()
  for b in "${BACKUPS[@]}"; do
    [ "$b" = "$START" ] && started=1
    [ "$started" -eq 1 ] || continue
    [ -f "$BACKUP_ROOT/$b/$1" ] || return 0
    files+=("$BACKUP_ROOT/$b/$1")
  done
  grep -hE '^[A-Za-z0-9@._+-]+$' "${files[@]}" | awk '!seen[$0]++' | tr '\n' ' ' | sed 's/ $//'
  return 0
}
REPO_PAKETE="$(pakete .orchard-pakete)"
AUR_PAKETE="$(pakete .orchard-aur-pakete)"

cat <<'EOF'

Orchard ist entfernt. Abmelden und neu anmelden, damit alles frisch startet.
Die Sicherungen bleiben in ~/.local/share/orchard-dots-backup/ – dort liegen auch
spätere Stände (z. B. Änderungen zwischen zwei Installationen, und als *.orchard-stand
der Stand, den ein früherer Live-Sync hinterlassen hatte), falls du sie brauchst.
Die Vollsicherungen von ~/.config (komplett-*.tar.gz) bleiben auch; den ganzen Stand
von vor Orchard holt bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh zurück
(das geht auch, wenn ~/.local/share/orchard-dots schon gelöscht ist).
Leere Ordner wie ~/.config/quickshell oder ~/.local/bin können übrig bleiben.

Dateien, die nur per Live-Sync vom Mac (dev/sync.sh) kamen, kennt dieser Rückweg
nicht. Bei Bedarf von Hand prüfen:
  ~/.local/bin/orchard-*
  ~/.config/caelestia/hypr-vars.lua, hypr-user.lua, orchard.json, *.vor-orchard

Bewusst stehen geblieben (bei Bedarf selbst entfernen):
EOF
if [ -n "$REPO_PAKETE" ]; then
  echo "  Pakete:  sudo pacman -Rns $REPO_PAKETE   (nur, wenn du sie sonst nicht brauchst)"
fi
if [ -n "$AUR_PAKETE" ]; then
  if [ -n "$REPO_PAKETE" ]; then printf '           '; else printf '  Pakete:  '; fi
  echo "yay -Rns $AUR_PAKETE"
fi
cat <<'EOF'
  Bilder:  rm -rf ~/Pictures/Wallpapers/serpantinum
  Repo:    rm -rf ~/.local/share/orchard-dots
EOF
