#!/usr/bin/env bash
# Orchard – Installation mit einem Befehl (wie bei Serpantinum):
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
#
#   install.sh [--dry-run] [--ja] [--ohne-bilder]
#
# Läuft per curl (dann wird das Repo nach ~/.local/share/orchard-dots geklont und das
# Skript von dort neu gestartet) oder direkt aus einem Checkout.
# ~/.config/hypr/ wird nie geschrieben – das gehört Caelestia (`caelestia install`).
# Vor jeder Änderung wird ~/.config komplett gesichert (komplett-<Zeitpunkt>.tar.gz);
# zuruecksetzen.sh holt diesen Stand zurück.
#
# Umgebung (vor allem für Tests):
#   ORCHARD_TEST_ROOT     Ersatz für $HOME
#   ORCHARD_HOME          Klon-Ziel, Standard ~/.local/share/orchard-dots
#   ORCHARD_REPO_URL      Standard https://github.com/TimKusenko/orchard-dots.git
#   ORCHARD_ARCH_RELEASE  Standard /etc/arch-release
#   ORCHARD_TTY           Woher die Antwort gelesen wird, Standard /dev/tty
set -euo pipefail

DRY=0
JA=0
OHNE_BILDER=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    --ja) JA=1 ;;
    --ohne-bilder) OHNE_BILDER=1 ;;
    -h | --help)
      echo "Aufruf: install.sh [--dry-run] [--ja] [--ohne-bilder]"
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

HOME_DIR="${ORCHARD_TEST_ROOT:-$HOME}"
ORCHARD_HOME="${ORCHARD_HOME:-$HOME_DIR/.local/share/orchard-dots}"
REPO_URL="${ORCHARD_REPO_URL:-https://github.com/TimKusenko/orchard-dots.git}"
ARCH_RELEASE="${ORCHARD_ARCH_RELEASE:-/etc/arch-release}"
TTY="${ORCHARD_TTY:-/dev/tty}"
BACKUP_ROOT="$HOME_DIR/.local/share/orchard-dots-backup"
STAMP="$(date +%Y%m%d-%H%M%S)"

# --- 1. Prüfungen --------------------------------------------------------------
if [ "$(id -u)" = "0" ]; then
  fehler "Bitte nicht als root oder mit sudo starten, sondern als normaler Benutzer. Das Skript fragt selbst nach sudo, wo es nötig ist."
fi
[ -f "$ARCH_RELEASE" ] || fehler "Orchard ist nur für Arch Linux gedacht ($ARCH_RELEASE fehlt)."
command -v git >/dev/null 2>&1 || fehler "git fehlt. Installieren mit: sudo pacman -S --needed git"

# --- 2. Checkout ---------------------------------------------------------------
complete_checkout() { [ -f "$1/install.sh" ] && [ -f "$1/dev/sync.sh" ] && [ -f "$1/packages/pacman.txt" ]; }
SELF="${BASH_SOURCE[0]:-}"
REPO=""
if [ -n "$SELF" ] && [ -f "$SELF" ]; then
  d="$(cd "$(dirname "$SELF")" && pwd)"
  if complete_checkout "$d"; then REPO="$d"; fi
fi
# Schutz vor einer Endlosschleife: nach dem Neustart aus dem Klon muss ein Checkout da sein.
if [ -z "$REPO" ] && [ -n "${ORCHARD_REEXEC:-}" ]; then
  fehler "$ORCHARD_HOME ist unvollständig (dev/sync.sh oder packages/pacman.txt fehlt)."
fi
if [ -z "$REPO" ]; then
  if [ -d "$ORCHARD_HOME/.git" ]; then
    echo "Aktualisiere $ORCHARD_HOME …"
    git -C "$ORCHARD_HOME" pull --ff-only || fehler "Aktualisieren von $ORCHARD_HOME fehlgeschlagen."
  elif [ -e "$ORCHARD_HOME" ]; then
    fehler "$ORCHARD_HOME existiert, ist aber kein git-Klon. Bitte umbenennen und erneut starten."
  else
    echo "Lade Orchard nach $ORCHARD_HOME …"
    mkdir -p "$(dirname "$ORCHARD_HOME")"
    git clone "$REPO_URL" "$ORCHARD_HOME" || fehler "Herunterladen von $REPO_URL fehlgeschlagen. Besteht eine Internetverbindung?
Ist das Repo noch privat, geht es nur mit Anmeldung bei GitHub:
  sudo pacman -S --needed github-cli
  gh auth login
  gh repo clone TimKusenko/orchard-dots ~/.local/share/orchard-dots && bash ~/.local/share/orchard-dots/install.sh"
  fi
  complete_checkout "$ORCHARD_HOME" ||
    fehler "$ORCHARD_HOME ist unvollständig (install.sh, dev/sync.sh oder packages/pacman.txt fehlt)."
  export ORCHARD_REEXEC=1
  exec bash "$ORCHARD_HOME/install.sh" "$@"
fi

# --- 3. Plan -------------------------------------------------------------------
installed() { pacman -Q "$1" >/dev/null 2>&1; }

MISSING_REPO=()
while IFS= read -r p; do
  installed "$p" || MISSING_REPO+=("$p")
done < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$REPO/packages/pacman.txt")
MISSING_AUR=()
for p in caelestia-cli caelestia-shell; do
  installed "$p" || MISSING_AUR+=("$p")
done

# des Nutzers Einstellungsdateien (gleiche Liste wie in dev/sync.sh): werden nur angelegt,
# wenn sie fehlen, und nie überschrieben.
USER_SETTINGS="shell.json orchard.json"
is_user_setting() {
  local u
  for u in $USER_SETTINGS; do [ "$1" = ".config/caelestia/$u" ] && return 0; done
  return 1
}

# Alle Pfade (relativ zum Home), die das Verteilen anlegen oder ersetzen kann –
# inklusive der Sicherungen und der Erstlauf-Marke von dev/sync.sh.
files_in() { [ -d "$1" ] && (cd "$1" && find . -type f ! -name '.DS_Store' | sed 's|^\./||' | sort); return 0; }
targets() {
  echo ".config/quickshell/caelestia"
  local r
  while IFS= read -r r; do
    echo ".config/caelestia/$r"
    echo ".config/caelestia/$r.vor-orchard"
  done < <(files_in "$REPO/overlay/caelestia")
  echo ".config/caelestia/.orchard-erstlauf"
  while IFS= read -r r; do echo ".local/bin/$r"; done < <(files_in "$REPO/home/.local/bin")
}

echo "Orchard-Installation"
echo
echo "Pakete:"
if [ "${#MISSING_REPO[@]}" -gt 0 ]; then
  echo "  aus den Arch-Repos (sudo pacman): ${MISSING_REPO[*]}"
fi
if [ "${#MISSING_AUR[@]}" -gt 0 ]; then
  echo "  aus dem AUR (yay): ${MISSING_AUR[*]}"
fi
if [ "${#MISSING_REPO[@]}" -eq 0 ] && [ "${#MISSING_AUR[@]}" -eq 0 ]; then
  echo "  alle schon installiert"
fi
echo
echo "Ziele (vorhandene werden vorher nach ~/.local/share/orchard-dots-backup/ gesichert):"
echo "  ~/.config/quickshell/caelestia/"
while IFS= read -r r; do
  if is_user_setting ".config/caelestia/$r"; then
    echo "  ~/.config/caelestia/$r (deine Einstellungen: nur angelegt, wenn sie fehlt)"
  else
    echo "  ~/.config/caelestia/$r"
  fi
done < <(files_in "$REPO/overlay/caelestia")
while IFS= read -r r; do echo "  ~/.local/bin/$r"; done < <(files_in "$REPO/home/.local/bin")
if [ "$OHNE_BILDER" -eq 0 ]; then echo "  ~/Pictures/Wallpapers/serpantinum (Hintergrundbilder, ca. 190 MB)"; fi
echo "  ~/.config/hypr/ bleibt unberührt."
echo

NEED_YAY=0
[ "${#MISSING_AUR[@]}" -gt 0 ] && NEED_YAY=1
YAY_HINT="yay fehlt. Installiere es zuerst nach docs/ACER-INSTALLATION.md, Schritt 5 (als normaler Benutzer, nie mit sudo):
  sudo pacman -S --needed git base-devel
  git clone https://aur.archlinux.org/yay.git && cd yay && makepkg -si
Danach den Installationsbefehl erneut starten."

if [ "$DRY" -eq 1 ]; then
  if [ "$NEED_YAY" -eq 1 ] && ! command -v yay >/dev/null 2>&1; then echo "Achtung: $YAY_HINT"; fi
  echo "Würde ~/.config komplett sichern nach $BACKUP_ROOT/komplett-$STAMP.tar.gz"
  echo "Probelauf – nichts geändert"
  exit 0
fi

if [ "$NEED_YAY" -eq 1 ] && ! command -v yay >/dev/null 2>&1; then fehler "$YAY_HINT"; fi

# --- 4. Rückfrage ----------------------------------------------------------------
if [ "$JA" -eq 0 ]; then
  printf 'Fortfahren? [j/N] '
  ans=""
  if { read -r ans <"$TTY"; } 2>/dev/null; then
    :
  elif [ -t 0 ] && read -r ans; then
    :
  else
    echo
    fehler "Keine Eingabe möglich (kein Terminal). Starte den Befehl in einem Terminal oder hänge --ja an."
  fi
  case "$ans" in
    j | J | ja | Ja | JA | y | Y | yes) ;;
    *)
      echo "Abgebrochen – nichts geändert."
      exit 0
      ;;
  esac
fi

# --- 4b. Vollsicherung ---------------------------------------------------------------
# Vor allem anderen (Pakete, caelestia install, Verteilen): ~/.config und die
# Shell-Startdateien kommen als komplett-<STAMP>.tar.gz in die Sicherung, Pfade relativ
# zum Home (tar -C). zuruecksetzen.sh holt genau diesen Stand zurück.
# Ausgeschlossen, weil groß und für die Einrichtung unwichtig:
#   .config/chromium, .config/google-chrome, .config/BraveSoftware   Browserprofile
#                                     (zuruecksetzen.sh übernimmt sie vom jetzigen Stand)
#   .config/Code/Cache*, .config/Code/CachedData                     VS-Code-Caches
#   */Cache, */cache                                                 Caches überall
# Nur Optionen, die GNU tar (Arch) und bsdtar (macOS, Tests) beide kennen.
KOMPLETT_AUS=(
  --exclude='.config/chromium'
  --exclude='.config/google-chrome'
  --exclude='.config/BraveSoftware'
  --exclude='.config/Code/Cache*'
  --exclude='.config/Code/CachedData'
  --exclude='*/Cache'
  --exclude='*/cache'
)
SICHERN=()
for f in .config .bashrc .bash_profile .profile .zshrc; do
  if [ -e "$HOME_DIR/$f" ] || [ -L "$HOME_DIR/$f" ]; then SICHERN+=("$f"); fi
done
if [ "${#SICHERN[@]}" -eq 0 ]; then
  echo "Vollsicherung: ~/.config gibt es noch nicht – nichts zu sichern."
else
  mkdir -p "$BACKUP_ROOT" || fehler "Sicherungsordner $BACKUP_ROOT lässt sich nicht anlegen – nichts geändert."
  KOMPLETT="$BACKUP_ROOT/komplett-$STAMP.tar.gz"
  n=1
  while [ -e "$KOMPLETT" ] || [ -e "$KOMPLETT.unfertig" ]; do
    KOMPLETT="$BACKUP_ROOT/komplett-$STAMP-$n.tar.gz"
    n=$((n + 1))
  done
  # Erst unter anderem Namen schreiben: Ein abgebrochenes Archiv heißt nie komplett-*.tar.gz
  # und wird von zuruecksetzen.sh nie als „neueste Sicherung“ genommen.
  UNFERTIG="$KOMPLETT.unfertig"
  echo "Sichere ~/.config komplett (das kann einen Moment dauern) …"
  tar_rc=0
  tar -czf "$UNFERTIG" "${KOMPLETT_AUS[@]}" -C "$HOME_DIR" "${SICHERN[@]}" || tar_rc=$?
  # GNU tar endet mit 1, wenn sich eine Datei beim Lesen geändert hat („file changed as
  # we read it“, z. B. Logs laufender Programme). Das Archiv ist dann trotzdem fertig
  # geschrieben – das ist nur eine Warnung, aber nur, wenn es da ist und sich lesen lässt.
  # Ab 2 ist es ein echter Fehler (Datei nicht lesbar, Platte voll …).
  liste=""
  if [ "$tar_rc" -le 1 ] && [ -s "$UNFERTIG" ] && liste="$(tar -tzf "$UNFERTIG" 2>/dev/null)" && [ -n "$liste" ]; then
    if [ "$tar_rc" -eq 1 ]; then
      echo "Hinweis: Einige Dateien haben sich beim Sichern verändert (normal bei laufenden Programmen). Die Sicherung ist trotzdem lesbar."
    fi
    mv "$UNFERTIG" "$KOMPLETT" || fehler "Vollsicherung ließ sich nicht ablegen – nichts geändert."
  else
    rm -f "$UNFERTIG" # nur das eigene, unbrauchbare Teilarchiv
    fehler "Vollsicherung von ~/.config fehlgeschlagen (leer oder Fehler) – nichts geändert.
Prüfe die Meldungen von tar oben. Häufige Ursachen:
  - Dateien in ~/.config, die root gehören: find ~/.config ! -user \"\$USER\"
  - Platte voll: df -h ~"
  fi
  echo "Vollsicherung: $KOMPLETT ($(du -h "$KOMPLETT" | cut -f1))"
  echo "Falls etwas kaputtgeht: bash $REPO/zuruecksetzen.sh (geht auch in der Text-Konsole, Strg+Alt+F3)"

  # Nur die 3 neuesten Vollsicherungen behalten. Gelöscht werden ausschließlich Dateien
  # namens komplett-*.tar.gz direkt in $BACKUP_ROOT (keine Ordner, keine Links).
  # Sortiert wird ohne „.tar.gz“, damit komplett-<STAMP>-1 (gleiche Sekunde, später)
  # nach komplett-<STAMP> kommt – genauso wie in zuruecksetzen.sh.
  ALLE=()
  while IFS= read -r f; do ALLE+=("$f"); done < <(
    for f in "$BACKUP_ROOT"/komplett-*.tar.gz; do
      if [ -f "$f" ] && [ ! -L "$f" ]; then echo "${f%.tar.gz}"; fi
    done | sort
  )
  i=0
  while [ "$i" -lt $((${#ALLE[@]} - 3)) ]; do
    rm -f "${ALLE[$i]}.tar.gz"
    i=$((i + 1))
  done
fi

# --- 5. Pakete ---------------------------------------------------------------------
NOCONFIRM=()
[ "$JA" -eq 1 ] && NOCONFIRM=(--noconfirm)
if [ "${#MISSING_REPO[@]}" -gt 0 ]; then
  echo "Installiere ${MISSING_REPO[*]} (sudo fragt nach deinem Passwort) …"
  sudo pacman -S --needed ${NOCONFIRM[@]+"${NOCONFIRM[@]}"} "${MISSING_REPO[@]}" || fehler "Paketinstallation fehlgeschlagen."
fi
if [ "$NEED_YAY" -eq 1 ]; then
  echo "Installiere Caelestia aus dem AUR (das kann auf dem i3 lange dauern) …"
  yay -S --needed ${NOCONFIRM[@]+"${NOCONFIRM[@]}"} caelestia-cli caelestia-shell || fehler "Installation von Caelestia fehlgeschlagen."
fi

# Caelestias hyprland.lua bindet ~/.config/caelestia/ ein (package.path, hypr-vars.lua).
CAELESTIA_OPTS=()
[ "$JA" -eq 1 ] && CAELESTIA_OPTS=(--noconfirm)
HYPR_CONF="$HOME_DIR/.config/hypr/hyprland.lua"
if [ -f "$HYPR_CONF" ] && grep -qi caelestia "$HYPR_CONF"; then
  echo "Caelestia ist schon eingerichtet (~/.config/hypr/hyprland.lua)."
else
  echo "Richte Caelestia ein: caelestia install. Bei Rückfragen ist die Standardantwort (Enter) richtig."
  if { : <"$TTY"; } 2>/dev/null; then
    caelestia install ${CAELESTIA_OPTS[@]+"${CAELESTIA_OPTS[@]}"} <"$TTY" || fehler "caelestia install fehlgeschlagen."
  else
    caelestia install ${CAELESTIA_OPTS[@]+"${CAELESTIA_OPTS[@]}"} || fehler "caelestia install fehlgeschlagen."
  fi
fi

# --- 6. Sicherung ------------------------------------------------------------------
BK="$BACKUP_ROOT/$STAMP"
n=1
while [ -e "$BK" ]; do
  BK="$BACKUP_ROOT/$STAMP-$n"
  n=$((n + 1))
done
mkdir -p "$BK"
: >"$BK/.orchard-ziele"
: >"$BK/.orchard-neu"
# Was dieser Lauf an Paketen installiert hat (für den Hinweis in uninstall.sh).
if [ "${#MISSING_REPO[@]}" -gt 0 ]; then printf '%s\n' "${MISSING_REPO[@]}"; fi >"$BK/.orchard-pakete"
if [ "${#MISSING_AUR[@]}" -gt 0 ]; then printf '%s\n' "${MISSING_AUR[@]}"; fi >"$BK/.orchard-aur-pakete"
# Erste Installation: diese Sicherung ist der Zustand vor Orchard (für uninstall.sh).
ERST=0
[ -e "$BACKUP_ROOT/.installiert" ] || ERST=1
[ "$ERST" -eq 1 ] && touch "$BK/.orchard-ursprung"
# Hat vorher schon ein Sync vom Mac (dev/sync.sh) Orchard verteilt, ist der jetzige
# Stand nicht mehr der vor Orchard. Dann gilt: <name>.vor-orchard ist das Original
# von <name> (der jetzige Stand bleibt als <name>.orchard-stand in der Sicherung);
# Marke und .vor-orchard-Dateien sind „neu“. Der Shell-Ordner wird normal gesichert
# (er kann .git/ oder build/ enthalten, die der Sync nie löscht).
VORSYNC=0
[ "$ERST" -eq 1 ] && [ -e "$HOME_DIR/.config/caelestia/.orchard-erstlauf" ] && VORSYNC=1
while IFS= read -r rel; do
  src="$HOME_DIR/$rel"
  # Vorhandene Einstellungsdatei von der Nutzer: Orchard ändert sie nie, also auch nicht
  # sichern oder beim Rückweg zurücksetzen.
  if is_user_setting "$rel" && { [ -e "$src" ] || [ -L "$src" ]; } && [ ! -e "$src.vor-orchard" ]; then
    # Ausnahme nach einem Sync: gleicht sie der Startdatei aus dem Repo, hat sie
    # der Sync angelegt – dann gilt sie als neu.
    if [ "$VORSYNC" -eq 1 ] && [ -f "$src" ] && [ ! -L "$src" ] &&
      cmp -s "$src" "$REPO/overlay/caelestia/${rel#.config/caelestia/}"; then
      echo "$rel" >>"$BK/.orchard-ziele"
      echo "$rel" >>"$BK/.orchard-neu"
    fi
    continue
  fi
  echo "$rel" >>"$BK/.orchard-ziele"
  if [ "$VORSYNC" -eq 1 ]; then
    case "$rel" in
      *.vor-orchard)
        orig="$BK/${rel%.vor-orchard}"
        if [ -f "$src" ] && [ ! -L "$src" ] && [ ! -e "$orig.orchard-stand" ]; then
          mkdir -p "$(dirname "$orig")"
          if [ -e "$orig" ] || [ -L "$orig" ]; then
            mv "$orig" "$orig.orchard-stand" || fehler "Sicherung von ~/$rel fehlgeschlagen – nichts geändert."
          fi
          cp -p "$src" "$orig" || fehler "Sicherung von ~/$rel fehlgeschlagen – nichts geändert."
        fi
        echo "$rel" >>"$BK/.orchard-neu"
        continue
        ;;
      .config/caelestia/.orchard-erstlauf)
        echo "$rel" >>"$BK/.orchard-neu"
        continue
        ;;
    esac
  fi
  if [ -e "$src" ] || [ -L "$src" ]; then
    mkdir -p "$(dirname "$BK/$rel")"
    cp -PpR "$src" "$BK/$rel" || fehler "Sicherung von ~/$rel fehlgeschlagen – nichts geändert."
  else
    echo "$rel" >>"$BK/.orchard-neu"
  fi
done < <(targets)
touch "$BACKUP_ROOT/.installiert"
echo "Sicherung: $BK"

# Ist der Shell-Ordner ein Symlink, würde rsync --delete im Linkziel löschen. Der Link
# ist gesichert; er wird entfernt (nur der Link, nie das Ziel), damit rsync einen echten
# Ordner anlegt. uninstall.sh stellt den Link wieder her.
QS="$HOME_DIR/.config/quickshell/caelestia"
if [ -L "$QS" ]; then
  echo "Hinweis: ~/.config/quickshell/caelestia war ein Link; er wird durch einen Ordner ersetzt (Linkziel bleibt unberührt)."
  rm "$QS"
fi

# --- 7. Verteilen (gleiche Paare wie der Live-Sync) ----------------------------------
ORCHARD_REPO="$REPO" ORCHARD_TARGET="$HOME_DIR" bash "$REPO/dev/sync.sh" >/dev/null ||
  fehler "Verteilen fehlgeschlagen. Rückweg: bash $REPO/uninstall.sh"
echo "Dateien verteilt."

# --- 8. Bilder ---------------------------------------------------------------------
if [ "$OHNE_BILDER" -eq 0 ]; then
  echo "Lade Hintergrundbilder …"
  if ! HOME="$HOME_DIR" bash "$REPO/home/.local/bin/orchard-wallpapers" --ziel "$HOME_DIR/Pictures/Wallpapers/serpantinum"; then
    echo "Hinweis: Die Hintergrundbilder konnten nicht geladen werden. Später erneut versuchen mit: ~/.local/bin/orchard-wallpapers"
  fi
fi

# --- 9. Ende ------------------------------------------------------------------------
cat <<EOF

Fertig! Abmelden und neu anmelden – dann startet alles frisch.
Läuft die Shell noch nicht, starte sie mit: caelestia shell -d
Rückgängig machen: bash $REPO/uninstall.sh
Alles auf den Stand vor der Installation: bash $REPO/zuruecksetzen.sh
EOF
