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
# Ist ein Stil aktiv, macht zuerst „orchard-style standard“ dessen Änderungen an den
# Einstellungen und Farben rückgängig; erst danach wird entfernt.
# Was nicht (mehr) Orchards Fassung ist – Einstellungsdateien, der Shell-Ordner, die
# Werkzeuge in ~/.local/bin –, kommt vorher nach
# ~/.local/share/orchard-dots-backup/entfernt-<Zeitpunkt>/.
#
# Umgebung: ORCHARD_TEST_ROOT als Ersatz für $HOME (Tests), ORCHARD_LANG (de|en).
set -euo pipefail

# Sprache: ORCHARD_LANG (de|en), sonst LC_ALL, LC_MESSAGES, LANG. msg "deutsch" "english"
case "${ORCHARD_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in de*) L=de ;; *) L=en ;; esac
msg() { if [ "$L" = de ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }

DRY=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    -h | --help)
      msg "Aufruf: uninstall.sh [--dry-run]" "Usage: uninstall.sh [--dry-run]"
      exit 0
      ;;
    *)
      msg "Unbekannte Option: $arg" "Unknown option: $arg" >&2
      exit 64
      ;;
  esac
done

fehler() { # fehler "deutsch" "english"
  msg "Fehler: $1" "Error: $2" >&2
  exit 1
}

[ "$(id -u)" != "0" ] || fehler "Bitte nicht als root oder mit sudo starten." "Please do not run this as root or with sudo."

HOME_DIR="${ORCHARD_TEST_ROOT:-$HOME}"
BACKUP_ROOT="$HOME_DIR/.local/share/orchard-dots-backup"

if [ ! -e "$BACKUP_ROOT/.installiert" ]; then
  msg "Orchard ist nicht installiert – nichts zu tun." "Orchard is not installed – nothing to do."
  exit 0
fi

BACKUPS=()
# "*/" passt nur auf Ordner: die Vollsicherungen komplett-*.tar.gz (Dateien) sind nie dabei.
for d in "$BACKUP_ROOT"/*/; do # Glob liefert sortiert, also älteste zuerst
  [ -f "$d.orchard-ziele" ] || continue
  d="${d%/}"
  BACKUPS+=("${d##*/}")
done
[ "${#BACKUPS[@]}" -gt 0 ] || fehler "Keine Sicherung in $BACKUP_ROOT gefunden." "No backup found in $BACKUP_ROOT."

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

if [ "$DRY" -eq 1 ]; then
  msg "Stelle Sicherung $START wieder her (Probelauf) …" "Restoring backup $START (dry run) …"
else
  msg "Stelle Sicherung $START wieder her …" "Restoring backup $START …"
fi

# Zuerst der Stil: Seine Sicherung liegt in ~/.config/caelestia/.orchard-stil und würde unten
# gelöscht. Klappt das Zurückstellen nicht, wird deshalb gar nichts entfernt.
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STYLE="$REPO/home/.local/bin/orchard-style"
[ -f "$STYLE" ] || STYLE="$HOME_DIR/.local/bin/orchard-style"
if [ -d "$HOME_DIR/.config/caelestia/.orchard-stil/vorher" ]; then
  STYLE_OPTS=(standard)
  if [ "$DRY" -eq 1 ]; then STYLE_OPTS=(standard --dry-run); fi
  if [ ! -f "$STYLE" ] || ! HOME="$HOME_DIR" bash "$STYLE" "${STYLE_OPTS[@]}"; then
    fehler "Der Stil ließ sich nicht zurückstellen – es wurde nichts entfernt. Zuerst muss orchard-style standard klappen (Skript: $STYLE). Alles auf den Stand vor Orchard: bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh" \
      "The style could not be reverted – nothing was removed. First orchard-style default has to work (script: $STYLE). Everything back to the state before Orchard: bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh"
  fi
fi

frueher() { # frueher <datei>: Ist sie genau eine frühere Fassung der Startdatei aus overlay/?
  [ -f "$1" ] || return 1
  case "${1##*/} $(cksum <"$1" | cut -d' ' -f1,2)" in
    "hypr-vars.lua 2301137134 163" | "hypr-user.lua 3682012335 152" | "hypr-user.lua 4267735104 216") return 0 ;;
  esac
  return 1
}

# gleich <a> <b>: gleicher Inhalt? Links zählen nach ihrem Ziel, Ordner samt Unterordnern.
# Weitere Angaben gehen an diff. Im Zweifel (Fehler, diff fehlt) heißt es: nicht gleich.
gleich() {
  local a="$1" b="$2"
  shift 2
  if [ -L "$a" ] || [ -L "$b" ]; then
    [ -L "$a" ] && [ -L "$b" ] && [ "$(readlink "$a")" = "$(readlink "$b")" ]
  else
    diff -rq "$@" "$a" "$b" >/dev/null 2>&1
  fi
}
# anderes_retten <rel> <sicherung>: dasselbe wie eigenes_retten für alle übrigen Ziele.
# Verglichen wird mit dem, was dev/sync.sh verteilt, und mit der Sicherung.
anderes_retten() {
  local jetzt="$HOME_DIR/$1" n="${1##*/}" repo="" ohne=()
  if [ ! -e "$jetzt" ] && [ ! -L "$jetzt" ]; then return 0; fi
  case "$1" in
    .config/caelestia/.orchard-erstlauf | .config/caelestia/.orchard-stil | .local/share/orchard-style) return 0 ;; # nur Orchards Merker
    .config/quickshell/caelestia)
      repo="$REPO/shell"
      ohne=(-x '.git*' -x build -x .DS_Store) # das lässt auch dev/sync.sh aus
      ;;
    .config/caelestia/*.vor-orchard) repo="${2%.vor-orchard}" ;; # Kopie des Originals
    .config/caelestia/*)
      n="${1#.config/caelestia/}"
      repo="$REPO/overlay/caelestia/$n"
      ;;
    .local/bin/*) repo="$REPO/home/$1" ;;
  esac
  if gleich "$jetzt" "$2"; then return 0; fi
  if [ -n "$repo" ] && gleich "$jetzt" "$repo" ${ohne[@]+"${ohne[@]}"}; then return 0; fi
  msg "  anders als Orchards Fassung, aufgehoben in $ABLAGE: $n" "  differs from Orchard's version, kept in $ABLAGE: $n"
  [ "$DRY" -eq 0 ] || return 0
  if (umask 077 && mkdir -p "$(dirname "$ABLAGE/$n")") && mv "$jetzt" "$ABLAGE/$n"; then return 0; fi
  fehler "Verschieben von ~/$1 nach $ABLAGE fehlgeschlagen – abgebrochen. Nach dem Beheben uninstall.sh erneut starten." \
    "Moving ~/$1 to $ABLAGE failed – cancelled. Fix this, then run uninstall.sh again."
}

# eigenes_retten <rel> <sicherung>: Wird gleich etwas entfernt oder ersetzt, das der Nutzer
# geändert hat, kommt seine Fassung vorher in die Ablage.
ABLAGE="$BACKUP_ROOT/entfernt-$(date +%Y%m%d-%H%M%S)"
while [ -e "$ABLAGE" ]; do ABLAGE="$ABLAGE-1"; done
eigenes_retten() {
  local n="${1#.config/caelestia/}" jetzt="$HOME_DIR/$1" davor="$HOME_DIR/.config/caelestia/.orchard-stil/vorher"
  case "$n" in shell.json | orchard.json | hypr-vars.lua | hypr-user.lua) ;; *)
    anderes_retten "$1" "$2"
    return 0
    ;;
  esac
  # Nur im Probelauf ist der Stil hier noch aktiv: Dann zählt der Stand davor.
  if [ -e "$davor/$n.fehlte" ]; then return 0; fi
  if [ -e "$davor/$n" ]; then jetzt="$davor/$n"; fi
  if [ ! -f "$jetzt" ] || frueher "$jetzt" || cmp -s "$jetzt" "$REPO/overlay/caelestia/$n" || cmp -s "$jetzt" "$2"; then return 0; fi
  msg "  von dir geändert, aufgehoben in $ABLAGE: $n" "  changed by you, kept in $ABLAGE: $n"
  [ "$DRY" -eq 0 ] || return 0
  if (umask 077 && mkdir -p "$ABLAGE") && cp -p "$jetzt" "$ABLAGE/$n"; then return 0; fi
  fehler "$n lässt sich nicht nach $ABLAGE sichern – abgebrochen. Nach dem Beheben uninstall.sh erneut starten." \
    "$n cannot be saved to $ABLAGE – cancelled. Fix this, then run uninstall.sh again."
}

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
  eigenes_retten "$rel" "$src"
  if [ -e "$src" ] || [ -L "$src" ]; then
    msg "  zurück: ~/$rel" "  restored: ~/$rel"
    if [ "$DRY" -eq 0 ]; then
      rm -rf "${HOME_DIR:?}/$rel"
      mkdir -p "$(dirname "$HOME_DIR/$rel")"
      cp -PpR "$src" "$HOME_DIR/$rel"
    fi
  elif [ -e "$HOME_DIR/$rel" ] || [ -L "$HOME_DIR/$rel" ]; then
    msg "  entfernt: ~/$rel" "  removed: ~/$rel"
    [ "$DRY" -eq 1 ] || rm -rf "${HOME_DIR:?}/$rel"
  fi
done < <(plan)

if [ "$DRY" -eq 1 ]; then
  msg "Probelauf – nichts geändert" "Dry run – nothing changed"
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

msg "
Orchard ist entfernt. Abmelden und neu anmelden, damit alles frisch startet.
Die Sicherungen bleiben in ~/.local/share/orchard-dots-backup/ – dort liegen auch
spätere Stände (z. B. Änderungen zwischen zwei Installationen, und als *.orchard-stand
der Stand, den ein früherer Live-Sync hinterlassen hatte), falls du sie brauchst.
Die Vollsicherungen von ~/.config (komplett-*.tar.gz) bleiben auch; den ganzen Stand
von vor Orchard holt bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh zurück
(das geht auch, wenn ~/.local/share/orchard-dots schon gelöscht ist).
Leere Ordner wie ~/.config/quickshell oder ~/.local/bin können übrig bleiben.

Dateien, die nur per Live-Sync (dev/sync.sh) kamen, kennt dieser Rückweg
nicht. Bei Bedarf von Hand prüfen:
  ~/.local/bin/orchard-*
  ~/.config/caelestia/hypr-vars.lua, hypr-user.lua, orchard.json, *.vor-orchard

Bewusst stehen geblieben (bei Bedarf selbst entfernen):" "
Orchard has been removed. Log out and back in so that everything starts fresh.
The backups stay in ~/.local/share/orchard-dots-backup/ – they also hold later states
(e.g. changes between two installations, and as *.orchard-stand the state an earlier
live sync had left behind), in case you need them.
The full backups of ~/.config (komplett-*.tar.gz) stay too; to get back everything from
before Orchard, run bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh
(this also works if ~/.local/share/orchard-dots has already been deleted).
Empty folders such as ~/.config/quickshell or ~/.local/bin may be left over.

Files that only came through the live sync (dev/sync.sh) are unknown to this script.
Check them by hand if needed:
  ~/.local/bin/orchard-*
  ~/.config/caelestia/hypr-vars.lua, hypr-user.lua, orchard.json, *.vor-orchard

Left in place on purpose (remove them yourself if you like):"
if [ -n "$REPO_PAKETE" ]; then
  msg "  Pakete:  sudo pacman -Rns $REPO_PAKETE   (nur, wenn du sie sonst nicht brauchst)" \
    "  Packages:   sudo pacman -Rns $REPO_PAKETE   (only if you do not need them otherwise)"
fi
if [ -n "$AUR_PAKETE" ]; then
  if [ -n "$REPO_PAKETE" ]; then
    msg "           yay -Rns $AUR_PAKETE" "              yay -Rns $AUR_PAKETE"
  else
    msg "  Pakete:  yay -Rns $AUR_PAKETE" "  Packages:   yay -Rns $AUR_PAKETE"
  fi
fi
msg "  Bilder:  rm -rf ~/Pictures/Wallpapers/serpantinum
  Repo:    rm -rf ~/.local/share/orchard-dots
  Serpantinum, falls geladen: rm -rf ~/.local/share/orchard-serpantinum
  Mit orchard-apps installierte Programme bleiben ebenfalls." "  Wallpapers: rm -rf ~/Pictures/Wallpapers/serpantinum
  Repo:       rm -rf ~/.local/share/orchard-dots
  Serpantinum, if downloaded: rm -rf ~/.local/share/orchard-serpantinum
  Apps installed with orchard-apps stay as well."
