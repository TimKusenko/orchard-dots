#!/usr/bin/env bash
# Orchard – Installation mit einem Befehl (wie bei Serpantinum):
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
#
#   install.sh [--dry-run] [--ja|--yes] [--ohne-bilder|--no-wallpapers] [--apps LISTE | --keine-apps]
#              [--stil NAME | --kein-stil]
#
# Läuft per curl (dann wird das Repo nach ~/.local/share/orchard-dots geklont und das
# Skript von dort neu gestartet) oder direkt aus einem Checkout.
# ~/.config/hypr/ wird nie geschrieben – das gehört Caelestia (`caelestia install`).
# Vor jeder Änderung wird ~/.config komplett gesichert (die erste als
# komplett-ursprung-<Zeitpunkt>.tar.gz, die nie gelöscht wird); zuruecksetzen.sh holt den
# Stand zurück und liegt dafür auch in ~/.local/share/orchard-dots-backup/.
# Browserprofile in ~/.config (auch Firefox in ~/.config/mozilla) sind nicht dabei. Vor
# `caelestia install` kommen user.js und userChrome.css aus den Firefox-Profilen nach
# firefox-<Zeitpunkt>/ im selben Ordner; zuruecksetzen.sh legt sie nicht selbst zurück.
#
# Nach dem Verteilen kann man Programme auswählen (home/.local/bin/orchard-apps):
#   --apps firefox,chrome   ohne Menü; --keine-apps (oder --no-apps) überspringt das.
#   Mit --ja ohne --apps werden keine Programme installiert.
# Beim ersten Mal wird der Stil apple angewendet (home/.local/bin/orchard-style). Ist schon
# einer aktiv oder wurde er abgewählt, bleibt alles, wie es ist – außer mit --stil NAME.
#   --stil apple (oder --style)   --kein-stil (oder --no-style) überspringt das.
#
# Umgebung (vor allem für Tests):
#   ORCHARD_LANG          de oder en; sonst entscheidet LC_ALL, LC_MESSAGES, LANG
#   ORCHARD_TEST_ROOT     Ersatz für $HOME
#   ORCHARD_HOME          Klon-Ziel, Standard ~/.local/share/orchard-dots
#   ORCHARD_REPO_URL      Standard https://github.com/TimKusenko/orchard-dots.git
#   ORCHARD_ARCH_RELEASE  Standard /etc/arch-release
#   ORCHARD_TTY           Woher die Antwort gelesen wird, Standard /dev/tty
set -euo pipefail

# Sprache: ORCHARD_LANG (de|en), sonst LC_ALL, LC_MESSAGES, LANG. msg "deutsch" "english"
case "${ORCHARD_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in de*) L=de ;; *) L=en ;; esac
msg() { if [ "$L" = de ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }

DRY=0
JA=0
OHNE_BILDER=0
APPS=""
KEINE_APPS=0
APPS_WERT=0 # 1 = das nächste Wort ist die Liste zu --apps ("$@" bleibt für den Neustart ganz)
STIL=""
KEIN_STIL=0
STIL_WERT=0 # 1 = das nächste Wort ist der Name zu --stil
for arg in "$@"; do
  if [ "$APPS_WERT" -eq 1 ]; then
    case "$arg" in "" | -*) break ;; esac
    APPS="$arg"
    APPS_WERT=0
    continue
  fi
  if [ "$STIL_WERT" -eq 1 ]; then
    case "$arg" in "" | -* | *[!A-Za-z0-9_-]*) break ;; esac
    STIL="$arg"
    STIL_WERT=0
    continue
  fi
  case "$arg" in
    --stil | --style) STIL_WERT=1 ;;
    --kein-stil | --no-style) KEIN_STIL=1 ;;
    --apps) APPS_WERT=1 ;;
    --keine-apps | --no-apps) KEINE_APPS=1 ;;
    --dry-run) DRY=1 ;;
    --ja | --yes) JA=1 ;;
    --ohne-bilder | --no-wallpapers) OHNE_BILDER=1 ;;
    -h | --help)
      msg "Aufruf: install.sh [--dry-run] [--ja] [--ohne-bilder] [--apps LISTE | --keine-apps]
                  [--stil NAME | --kein-stil]

  --dry-run      nur anzeigen, nichts ändern
  --ja           nicht nachfragen (auch --yes)
  --ohne-bilder  Hintergrundbilder überspringen (auch --no-wallpapers)
  --apps LISTE   diese Programme mitinstallieren, z. B. --apps firefox,chrome
  --keine-apps   keine Programme anbieten (auch --no-apps)
  --stil NAME    Aussehen, auch wenn schon eines gewählt ist, z. B. --stil apple
  --kein-stil    Aussehen nicht ändern (auch --no-style)" \
        "Usage: install.sh [--dry-run] [--yes] [--no-wallpapers] [--apps LIST | --no-apps]
                  [--style NAME | --no-style]

  --dry-run        only show, change nothing
  --yes            do not ask for confirmation (also --ja)
  --no-wallpapers  skip the wallpapers (also --ohne-bilder)
  --apps LIST      also install these apps, e.g. --apps firefox,chrome
  --no-apps        do not offer any apps (also --keine-apps)
  --style NAME     the look, even if one is chosen already, e.g. --style apple
  --no-style       do not change the look (also --kein-stil)"
      exit 0
      ;;
    *)
      msg "Unbekannte Option: $arg" "Unknown option: $arg" >&2
      exit 64
      ;;
  esac
done
if [ "$APPS_WERT" -eq 1 ]; then
  msg "--apps braucht eine Liste, z. B. --apps firefox,chrome" "--apps needs a list, e.g. --apps firefox,chrome" >&2
  exit 64
fi
if [ "$STIL_WERT" -eq 1 ]; then
  msg "--stil braucht einen Namen, z. B. --stil apple" "--style needs a name, e.g. --style apple" >&2
  exit 64
fi
if [ -n "$STIL" ] && [ "$KEIN_STIL" -eq 1 ]; then
  msg "Bitte entweder --stil oder --kein-stil angeben, nicht beides." "Please use either --style or --no-style, not both." >&2
  exit 64
fi
if [ -n "$APPS" ] && [ "$KEINE_APPS" -eq 1 ]; then
  msg "Bitte entweder --apps oder --keine-apps angeben, nicht beides." "Please use either --apps or --no-apps, not both." >&2
  exit 64
fi

fehler() { # fehler "deutsch" "english"
  msg "Fehler: $1" "Error: $2" >&2
  exit 1
}

HOME_DIR="${ORCHARD_TEST_ROOT:-$HOME}"
ORCHARD_HOME="${ORCHARD_HOME:-$HOME_DIR/.local/share/orchard-dots}"
REPO_URL="${ORCHARD_REPO_URL:-https://github.com/TimKusenko/orchard-dots.git}"
ARCH_RELEASE="${ORCHARD_ARCH_RELEASE:-/etc/arch-release}"
TTY="${ORCHARD_TTY:-/dev/tty}"
BACKUP_ROOT="$HOME_DIR/.local/share/orchard-dots-backup"
STAMP="$(date +%Y%m%d-%H%M%S)"

# Vollsicherungen (gleiche Regeln in zuruecksetzen.sh): Es zählen nur reguläre Dateien
# direkt in $BACKUP_ROOT mit genau dem Namen <art>JJJJMMTT-HHMMSS[-N].tar.gz, art ist
# „komplett-ursprung-“ oder „komplett-“. Alles andere (umbenannt, Zeilenumbruch im
# Namen …) wird übersprungen, also nie gewählt und nie gelöscht.
stempel_ok() {
  case "$1" in
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]) return 0 ;;
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]-*) ;;
    *) return 1 ;;
  esac
  case "${1:16}" in
    "" | *[!0-9]*) return 1 ;;
  esac
  return 0
}
# komplett_liste <art>: passende Dateinamen (ohne Pfad), älteste zuerst. Sortiert wird
# ohne „.tar.gz“, damit <STAMP>-1 (gleiche Sekunde, später) nach <STAMP> kommt.
komplett_liste() {
  local f name rest
  for f in "$BACKUP_ROOT/$1"*.tar.gz; do
    if [ ! -f "$f" ] || [ -L "$f" ]; then continue; fi
    name="${f##*/}"
    rest="${name#"$1"}"
    stempel_ok "${rest%.tar.gz}" || continue
    printf '%s\n' "${name%.tar.gz}"
  done | LC_ALL=C sort | sed 's/$/.tar.gz/'
}
# Die allererste Vollsicherung (noch nie installiert, noch kein Ursprung) ist der Ursprung.
KOMPLETT_ART="komplett-"
if [ ! -e "$BACKUP_ROOT/.installiert" ] && [ -z "$(komplett_liste komplett-ursprung-)" ]; then
  KOMPLETT_ART="komplett-ursprung-"
fi

# --- 1. Prüfungen --------------------------------------------------------------
if [ "$(id -u)" = "0" ]; then
  fehler "Bitte nicht als root oder mit sudo starten, sondern als normaler Benutzer. Das Skript fragt selbst nach sudo, wo es nötig ist." \
    "Please do not run this as root or with sudo, but as a normal user. The script asks for sudo itself where it is needed."
fi
[ -f "$ARCH_RELEASE" ] || fehler "Orchard ist nur für Arch Linux gedacht ($ARCH_RELEASE fehlt)." \
  "Orchard is for Arch Linux only ($ARCH_RELEASE is missing)."
command -v git >/dev/null 2>&1 || fehler "git fehlt. Installieren mit: sudo pacman -S --needed git" \
  "git is missing. Install it with: sudo pacman -S --needed git"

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
  fehler "$ORCHARD_HOME ist unvollständig (dev/sync.sh oder packages/pacman.txt fehlt)." \
    "$ORCHARD_HOME is incomplete (dev/sync.sh or packages/pacman.txt is missing)."
fi
if [ -z "$REPO" ]; then
  if [ -d "$ORCHARD_HOME/.git" ]; then
    msg "Aktualisiere $ORCHARD_HOME …" "Updating $ORCHARD_HOME …"
    git -C "$ORCHARD_HOME" pull --ff-only || fehler "Aktualisieren von $ORCHARD_HOME fehlgeschlagen." \
      "Updating $ORCHARD_HOME failed."
  elif [ -e "$ORCHARD_HOME" ]; then
    fehler "$ORCHARD_HOME existiert, ist aber kein git-Klon. Bitte umbenennen und erneut starten." \
      "$ORCHARD_HOME exists but is not a git clone. Please rename it and start again."
  else
    msg "Lade Orchard nach $ORCHARD_HOME …" "Downloading Orchard to $ORCHARD_HOME …"
    mkdir -p "$(dirname "$ORCHARD_HOME")"
    git clone "$REPO_URL" "$ORCHARD_HOME" || fehler "Herunterladen von $REPO_URL fehlgeschlagen. Besteht eine Internetverbindung?" \
      "Downloading $REPO_URL failed. Is there an internet connection?"
  fi
  complete_checkout "$ORCHARD_HOME" ||
    fehler "$ORCHARD_HOME ist unvollständig (install.sh, dev/sync.sh oder packages/pacman.txt fehlt)." \
      "$ORCHARD_HOME is incomplete (install.sh, dev/sync.sh or packages/pacman.txt is missing)."
  export ORCHARD_REEXEC=1
  exec bash "$ORCHARD_HOME/install.sh" "$@"
fi

# --- 3. Plan -------------------------------------------------------------------
# Was in Schritt 7a mit dem Aussehen passiert: STIL ist der Name oder leer (= nichts tun).
if [ -n "$STIL" ] && [ "$STIL" != standard ] && [ "$STIL" != default ] && [ ! -f "$REPO/styles/$STIL/shell.json" ]; then
  msg "Den Stil $STIL gibt es nicht. Vorhanden: $(cd "$REPO/styles" 2>/dev/null && echo *)" \
    "There is no style $STIL. Available: $(cd "$REPO/styles" 2>/dev/null && echo *)" >&2
  exit 64
fi
STIL_MERK="$HOME_DIR/.config/caelestia/.orchard-stil"      # Merkordner von orchard-style
STIL_AB="$HOME_DIR/.local/share/orchard-style/abgewaehlt" # bewusst abgewählt
if [ -z "$STIL" ] && [ "$KEIN_STIL" -eq 0 ] && [ ! -e "$STIL_MERK/stil" ] && [ ! -e "$STIL_AB" ]; then
  STIL=apple # auch, wenn ein früherer Lauf unterbrochen wurde: „stil“ entsteht erst am Ende
fi

# Unbekannte Programme gleich melden, nicht erst nach der ganzen Installation. Geprüft wird
# mit orchard-apps selbst; dessen Hinweis nennt einen Befehl, den es hier noch nicht gibt.
if [ -n "$APPS" ]; then
  apps_rc=0
  apps_aus="$(HOME="$HOME_DIR" ORCHARD_REPO="$REPO" bash "$REPO/home/.local/bin/orchard-apps" --apps "$APPS" --dry-run 2>&1)" || apps_rc=$?
  if [ "$apps_rc" -eq 2 ]; then
    printf '%s\n' "$apps_aus" | grep -E '^(Unbekanntes Programm|Unknown app): ' >&2 || true
    msg "Nichts geändert. Alle Programme zeigt: bash $REPO/home/.local/bin/orchard-apps --liste" \
      "Nothing changed. To see all apps: bash $REPO/home/.local/bin/orchard-apps --list" >&2
    exit 2
  fi
fi

installed() { pacman -Q "$1" >/dev/null 2>&1; }

MISSING_REPO=()
while IFS= read -r p; do
  installed "$p" || MISSING_REPO+=("$p")
done < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$REPO/packages/pacman.txt")
MISSING_AUR=()
for p in caelestia-cli caelestia-shell; do
  installed "$p" || MISSING_AUR+=("$p")
done

# Einstellungsdateien des Nutzers (gleiche Liste wie in dev/sync.sh): werden nur angelegt,
# wenn sie fehlen, und nie überschrieben. Nur orchard-style ändert sie, mit eigener Sicherung.
USER_SETTINGS="shell.json orchard.json hypr-vars.lua hypr-user.lua"
is_user_setting() {
  local u
  for u in $USER_SETTINGS; do [ "$1" = ".config/caelestia/$u" ] && return 0; done
  return 1
}
# (Gleiche Liste in uninstall.sh; die für hypr-vars.lua auch in orchard-style.)
frueher() { # frueher <datei>: Ist sie genau eine frühere Fassung der Startdatei aus overlay/?
  [ -f "$1" ] || return 1
  case "${1##*/} $(cksum <"$1" | cut -d' ' -f1,2)" in
    "hypr-vars.lua 2301137134 163" | "hypr-user.lua 3682012335 152" | "hypr-user.lua 4267735104 216") return 0 ;;
  esac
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
  printf '%s\n' "$STIL_ORDNER"
}
# Ordner, die nur orchard-style anlegt: immer „neu“, also nach uninstall.sh weg. Die vom Stil
# geänderten Einstellungen stellt uninstall.sh vorher mit „orchard-style standard“ zurück.
STIL_ORDNER=".config/caelestia/.orchard-stil
.local/share/orchard-style"

msg "Orchard-Installation" "Orchard installation"
echo
msg "Pakete:" "Packages:"
if [ "${#MISSING_REPO[@]}" -gt 0 ]; then
  msg "  aus den Arch-Repos (sudo pacman): ${MISSING_REPO[*]}" "  from the Arch repos (sudo pacman): ${MISSING_REPO[*]}"
fi
if [ "${#MISSING_AUR[@]}" -gt 0 ]; then
  msg "  aus dem AUR (yay): ${MISSING_AUR[*]}" "  from the AUR (yay): ${MISSING_AUR[*]}"
fi
if [ "${#MISSING_REPO[@]}" -eq 0 ] && [ "${#MISSING_AUR[@]}" -eq 0 ]; then
  msg "  alle schon installiert" "  all installed already"
fi
echo
msg "Ziele (vorhandene werden vorher nach ~/.local/share/orchard-dots-backup/ gesichert):" \
  "Targets (existing ones are backed up to ~/.local/share/orchard-dots-backup/ first):"
echo "  ~/.config/quickshell/caelestia/"
while IFS= read -r r; do
  if is_user_setting ".config/caelestia/$r"; then
    msg "  ~/.config/caelestia/$r (deine Einstellungen: nur angelegt, wenn sie fehlt)" \
      "  ~/.config/caelestia/$r (your settings: only created if missing)"
  else
    echo "  ~/.config/caelestia/$r"
  fi
done < <(files_in "$REPO/overlay/caelestia")
while IFS= read -r r; do echo "  ~/.local/bin/$r"; done < <(files_in "$REPO/home/.local/bin")
if [ "$OHNE_BILDER" -eq 0 ]; then
  msg "  ~/Pictures/Wallpapers/serpantinum (Hintergrundbilder, ca. 190 MB)" "  ~/Pictures/Wallpapers/serpantinum (wallpapers, about 190 MB)"
fi
msg "  ~/.config/hypr/ bleibt unberührt." "  ~/.config/hypr/ is not touched."
echo

NEED_YAY=0
[ "${#MISSING_AUR[@]}" -gt 0 ] && NEED_YAY=1
YAY_BEFEHLE="  sudo pacman -S --needed git base-devel
  git clone https://aur.archlinux.org/yay.git && cd yay && makepkg -si"
YAY_HINT="yay fehlt. Installiere es zuerst nach docs/arch-installation.md, Schritt 5 (als normaler Benutzer, nie mit sudo):
$YAY_BEFEHLE
Danach den Installationsbefehl erneut starten."
YAY_HINT_EN="yay is missing. Install it first (as a normal user, never with sudo):
$YAY_BEFEHLE
Then run the install command again."
# Was in Schritt 7b mit den Programmen passiert: liste, menue oder keine.
APPS_ART=menue
if [ -n "$APPS" ]; then
  APPS_ART=liste
elif [ "$KEINE_APPS" -eq 1 ] || [ "$JA" -eq 1 ]; then
  APPS_ART=keine
fi
case "$APPS_ART" in
  liste) msg "Programme (nach dem Verteilen): $APPS" "Apps (after the files are in place): $APPS" ;;
  menue) msg "Programme: Nach dem Verteilen kommt ein Auswahlmenü (Browser, Chat, Büro …)." "Apps: after the files are in place, a selection menu follows (browsers, chat, office …)." ;;
esac
[ "$APPS_ART" = keine ] || echo
if [ -n "$STIL" ]; then
  msg "Stil: $STIL (nur Einstellungen und Farben, zurück mit: orchard-style standard)" "Style: $STIL (settings and colours only, back with: orchard-style default)"
elif [ "$KEIN_STIL" -eq 0 ]; then
  msg "Stil: bleibt, wie er ist (neu anwenden mit --stil apple)" "Style: stays as it is (apply again with --style apple)"
fi
echo

if [ "$DRY" -eq 1 ]; then
  if [ "$NEED_YAY" -eq 1 ] && ! command -v yay >/dev/null 2>&1; then msg "Achtung: $YAY_HINT" "Warning: $YAY_HINT_EN"; fi
  msg "Würde ~/.config komplett sichern nach $BACKUP_ROOT/$KOMPLETT_ART$STAMP.tar.gz" \
    "Would back up all of ~/.config to $BACKUP_ROOT/$KOMPLETT_ART$STAMP.tar.gz"
  msg "Probelauf – nichts geändert" "Dry run – nothing changed"
  exit 0
fi

if [ "$NEED_YAY" -eq 1 ] && ! command -v yay >/dev/null 2>&1; then fehler "$YAY_HINT" "$YAY_HINT_EN"; fi

# --- 4. Rückfrage ----------------------------------------------------------------
if [ "$JA" -eq 0 ]; then
  printf '%s' "$(msg "Fortfahren? [j/N] " "Continue? [y/N] ")"
  ans=""
  if { read -r ans <"$TTY"; } 2>/dev/null; then
    :
  elif [ -t 0 ] && read -r ans; then
    :
  else
    echo
    fehler "Keine Eingabe möglich (kein Terminal). Starte den Befehl in einem Terminal oder hänge --ja an." \
      "No input possible (no terminal). Run the command in a terminal or add --yes."
  fi
  case "$ans" in
    j | J | ja | Ja | JA | y | Y | yes) ;;
    *)
      msg "Abgebrochen – nichts geändert." "Cancelled – nothing changed."
      exit 0
      ;;
  esac
fi

# --- 4b. Vollsicherung ---------------------------------------------------------------
# Vor allem anderen (Pakete, caelestia install, Verteilen): ~/.config und die
# Shell-Startdateien kommen als Archiv in die Sicherung, Pfade relativ zum Home (tar -C).
# Die allererste heißt komplett-ursprung-<STAMP>.tar.gz (Stand vor Orchard) und wird nie
# gelöscht; spätere heißen komplett-<STAMP>.tar.gz, davon bleiben die 3 neuesten.
# zuruecksetzen.sh holt ohne Angabe den Ursprung zurück.
# Ausgeschlossen, weil groß und für die Einrichtung unwichtig:
#   .config/chromium, .config/google-chrome, .config/BraveSoftware,
#   .config/mozilla (neuere Firefox-Versionen)                       Browserprofile
#                                     (zuruecksetzen.sh übernimmt sie vom jetzigen Stand)
#   .config/Code/Cache*, .config/Code/CachedData                     VS-Code-Caches
#   */Cache, */cache                                                 Caches überall
# Nur Optionen, die GNU tar (Arch) und bsdtar (macOS, Tests) beide kennen.
KOMPLETT_AUS=(
  --exclude='.config/chromium'
  --exclude='.config/google-chrome'
  --exclude='.config/BraveSoftware'
  --exclude='.config/mozilla'
  --exclude='.config/Code/Cache*'
  --exclude='.config/Code/CachedData'
  --exclude='*/Cache'
  --exclude='*/cache'
)
if [ -L "$HOME_DIR/.config" ]; then
  fehler "Der Ordner ~/.config ist ein Link (auf $(readlink "$HOME_DIR/.config")). Die Vollsicherung würde nur den Link sichern, nicht den Inhalt – abgebrochen, nichts geändert." \
    "The folder ~/.config is a link (to $(readlink "$HOME_DIR/.config")). The full backup would only save the link, not its content – cancelled, nothing changed."
fi
# Gibt es ~/.config noch nicht, wird es leer angelegt und so gesichert. Dann kennt auch
# diese Sicherung den Stand „~/.config war leer“, und zuruecksetzen.sh räumt Orchards
# ~/.config später richtig zur Seite.
CONFIG_NEU=0
if [ ! -e "$HOME_DIR/.config" ]; then
  mkdir -p "$HOME_DIR/.config" || fehler "Der Ordner ~/.config lässt sich nicht anlegen – nichts geändert." \
    "The folder ~/.config cannot be created – nothing changed."
  CONFIG_NEU=1
  msg "Hinweis: ~/.config gab es noch nicht; gesichert wird ein leerer Ordner." "Note: ~/.config did not exist yet; an empty folder is backed up."
fi
SICHERN=()
for f in .config .bashrc .bash_profile .profile .zshrc; do
  if [ -e "$HOME_DIR/$f" ] || [ -L "$HOME_DIR/$f" ]; then SICHERN+=("$f"); fi
done
# Ordner in ~/.config, die Links sind: gesichert wird nur der Link, nicht der Inhalt.
# „|| true“: find endet bei nicht lesbaren Ordnern mit Fehler; das darf hier nicht still
# abbrechen (set -e). Ob die Sicherung klappt, entscheidet gleich tar – mit Meldung.
LINKS=""
if [ -d "$HOME_DIR/.config" ]; then
  LINKS="$(cd "$HOME_DIR" && find .config -mindepth 1 -maxdepth 2 -type l -exec test -d {} \; -print 2>/dev/null | sort)" || true
fi
if [ -n "$LINKS" ]; then
  msg "Hinweis: Diese Ordner in ~/.config sind Links. Gesichert wird nur der Link, nicht der Inhalt:" \
    "Note: These folders in ~/.config are links. Only the link is backed up, not the content:"
  printf '%s\n' "$LINKS" | sed 's|^|  ~/|'
fi

# Sicherungen können Privates enthalten: Ordner und Archive sind nur für den Nutzer lesbar.
# umask gilt nur in den Klammern, damit alles andere seine normalen Rechte bekommt.
{ mkdir -p "${BACKUP_ROOT%/*}" && (umask 077 && mkdir -p "$BACKUP_ROOT"); } || fehler "Sicherungsordner $BACKUP_ROOT lässt sich nicht anlegen – nichts geändert." \
  "The backup folder $BACKUP_ROOT cannot be created – nothing changed."
chmod 700 "$BACKUP_ROOT" || # frühere Versionen legten ihn für alle lesbar an
  msg "Hinweis: Die Rechte von $BACKUP_ROOT ließen sich nicht einschränken; andere Benutzer können die Sicherungen eventuell lesen." \
    "Note: The permissions of $BACKUP_ROOT could not be restricted; other users may be able to read the backups."
KOMPLETT="$BACKUP_ROOT/$KOMPLETT_ART$STAMP.tar.gz"
n=1
while [ -e "$KOMPLETT" ] || [ -L "$KOMPLETT" ] || [ -e "$KOMPLETT.unfertig" ]; do
  KOMPLETT="$BACKUP_ROOT/$KOMPLETT_ART$STAMP-$n.tar.gz"
  n=$((n + 1))
done
# Erst unter anderem Namen schreiben: Ein abgebrochenes Archiv hat nie den Namen einer
# Vollsicherung und wird von zuruecksetzen.sh nie genommen.
UNFERTIG="$KOMPLETT.unfertig"
msg "Sichere ~/.config komplett (das kann einen Moment dauern) …" "Backing up all of ~/.config (this can take a moment) …"
tar_rc=0
(umask 077 && exec tar -czf "$UNFERTIG" "${KOMPLETT_AUS[@]}" -C "$HOME_DIR" "${SICHERN[@]}") || tar_rc=$?
# GNU tar endet mit 1, wenn sich eine Datei beim Lesen geändert hat („file changed as
# we read it“, z. B. Logs laufender Programme). Das Archiv ist dann trotzdem fertig
# geschrieben – das ist nur eine Warnung, aber nur, wenn es da ist und sich lesen lässt.
# Ab 2 ist es ein echter Fehler (Datei nicht lesbar, Platte voll …).
liste=""
if [ "$tar_rc" -le 1 ] && [ -s "$UNFERTIG" ] && liste="$(tar -tzf "$UNFERTIG" 2>/dev/null)" && [ -n "$liste" ]; then
  if [ "$tar_rc" -eq 1 ]; then
    msg "Hinweis: Einige Dateien haben sich beim Sichern verändert (normal bei laufenden Programmen). Die Sicherung ist trotzdem lesbar." \
      "Note: Some files changed during the backup (normal while programs are running). The backup is readable anyway."
  fi
  mv "$UNFERTIG" "$KOMPLETT" || fehler "Vollsicherung ließ sich nicht ablegen – nichts geändert." \
    "The full backup could not be saved – nothing changed."
else
  rm -f "$UNFERTIG" # nur das eigene, unbrauchbare Teilarchiv
  if [ "$CONFIG_NEU" -eq 1 ]; then rmdir "$HOME_DIR/.config" 2>/dev/null || true; fi
  fehler "Vollsicherung von ~/.config fehlgeschlagen (leer oder Fehler) – nichts geändert.
Prüfe die Meldungen von tar oben. Häufige Ursachen:
  - Nicht lesbare Dateien oder Ordner (die Namen stehen oben bei tar)
  - Dateien in ~/.config, die root gehören: find ~/.config ! -user \"\$USER\"
  - Platte voll: df -h ~" "The full backup of ~/.config failed (empty or error) – nothing changed.
Check the messages from tar above. Common causes:
  - Unreadable files or folders (tar names them above)
  - Files in ~/.config owned by root: find ~/.config ! -user \"\$USER\"
  - Disk full: df -h ~"
fi
# Notausgang neben die Sicherungen legen (jedes Mal neu): Er funktioniert auch, wenn
# ~/.local/share/orchard-dots gelöscht wurde, und braucht keine Repo-Dateien.
if ! cp "$REPO/zuruecksetzen.sh" "$BACKUP_ROOT/zuruecksetzen.sh.neu" ||
  ! mv "$BACKUP_ROOT/zuruecksetzen.sh.neu" "$BACKUP_ROOT/zuruecksetzen.sh"; then
  rm -f "$BACKUP_ROOT/zuruecksetzen.sh.neu"
  fehler "zuruecksetzen.sh ließ sich nicht nach $BACKUP_ROOT kopieren – abgebrochen (nur die Sicherung wurde angelegt)." \
    "zuruecksetzen.sh could not be copied to $BACKUP_ROOT – cancelled (only the backup was created)."
fi
chmod 755 "$BACKUP_ROOT/zuruecksetzen.sh" 2>/dev/null || true
GROESSE="$(du -h "$KOMPLETT" | cut -f1)" || true # nur Anzeige, darf nie abbrechen
if [ "$KOMPLETT_ART" = "komplett-ursprung-" ]; then
  msg "Vollsicherung (Stand vor Orchard, wird nie gelöscht): $KOMPLETT ($GROESSE)" \
    "Full backup (state before Orchard, never deleted): $KOMPLETT ($GROESSE)"
else
  msg "Vollsicherung: $KOMPLETT ($GROESSE)" "Full backup: $KOMPLETT ($GROESSE)"
fi
msg "Falls etwas kaputtgeht: bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh (geht auch in der Text-Konsole, Strg+Alt+F3)" \
  "If something breaks: bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh (also works in the text console, Ctrl+Alt+F3)"

# Von den normalen Vollsicherungen nur die 3 neuesten behalten. Gelöscht werden
# ausschließlich reguläre Dateien mit genau dem Namen komplett-JJJJMMTT-HHMMSS[-N].tar.gz
# direkt in $BACKUP_ROOT – nie der Ursprung, nie die gerade angelegte.
ALLE=()
while IFS= read -r f; do ALLE+=("$f"); done < <(komplett_liste "komplett-")
i=0
while [ "$i" -lt $((${#ALLE[@]} - 3)) ]; do
  if [ "$BACKUP_ROOT/${ALLE[$i]}" != "$KOMPLETT" ]; then
    rm -f "$BACKUP_ROOT/${ALLE[$i]}" ||
      msg "Hinweis: Alte Sicherung ${ALLE[$i]} ließ sich nicht löschen." "Note: The old backup ${ALLE[$i]} could not be deleted."
  fi
  i=$((i + 1))
done

# --- 5. Pakete ---------------------------------------------------------------------
NOCONFIRM=()
[ "$JA" -eq 1 ] && NOCONFIRM=(--noconfirm)
# wiederhole <Befehl …>: bei schlechter Verbindung (gerade beim AUR) bis zu dreimal versuchen.
# Fertig geladene Pakete bleiben im Zwischenspeicher. Strg+C (130) beendet sofort.
wiederhole() {
  local versuch=1 rc
  while :; do
    rc=0
    "$@" || rc=$?
    if [ "$rc" -eq 0 ] || [ "$rc" -eq 130 ] || [ "$versuch" -ge 3 ]; then return "$rc"; fi
    versuch=$((versuch + 1))
    msg "Das hat nicht geklappt. Versuch $versuch von 3 in ${ORCHARD_PAUSE:-15} Sekunden (Strg+C bricht ab) …" \
      "That did not work. Attempt $versuch of 3 in ${ORCHARD_PAUSE:-15} seconds (Ctrl+C cancels) …"
    sleep "${ORCHARD_PAUSE:-15}"
  done
}
if [ "${#MISSING_REPO[@]}" -gt 0 ]; then
  msg "Installiere ${MISSING_REPO[*]} (sudo fragt nach deinem Passwort) …" "Installing ${MISSING_REPO[*]} (sudo asks for your password) …"
  wiederhole sudo pacman -S --needed ${NOCONFIRM[@]+"${NOCONFIRM[@]}"} "${MISSING_REPO[@]}" ||
    fehler "Paketinstallation fehlgeschlagen." "Installing the packages failed."
fi
if [ "$NEED_YAY" -eq 1 ]; then
  msg "Installiere Caelestia aus dem AUR (das kann auf älteren Rechnern lange dauern) …" "Installing Caelestia from the AUR (this can take long on older machines) …"
  wiederhole yay -S --needed ${NOCONFIRM[@]+"${NOCONFIRM[@]}"} caelestia-cli caelestia-shell ||
    fehler "Installation von Caelestia fehlgeschlagen." "Installing Caelestia failed."
fi

# Caelestias hyprland.lua bindet ~/.config/caelestia/ ein (package.path, hypr-vars.lua).
# Die leere Liste heißt: keine Zusatzprogramme, und Caelestia fragt nicht danach. Programme
# bietet Orchard am Ende selbst an.
CAELESTIA_OPTS=(--enable-components=)
[ "$JA" -eq 1 ] && CAELESTIA_OPTS+=(--noconfirm)
# Die Marke steht, solange caelestia install nicht bis zum Ende lief. hyprland.lua allein
# sagt das nicht: Sie kann auch nach einem Abbruch schon da sein.
HYPR_CONF="$HOME_DIR/.config/hypr/hyprland.lua"
LAEUFT="$BACKUP_ROOT/.caelestia-laeuft"
caelestia_fehler() {
  fehler "caelestia install fehlgeschlagen. Prüfe die Meldungen oben. Starte den Installer erneut; er führt caelestia install dann noch einmal aus." \
    "caelestia install failed. Check the messages above. Start the installer again; it will then run caelestia install once more."
}
# caelestia install ersetzt in Firefox-Profilen user.js und chrome/userChrome.css. Beide
# liegen außerhalb der Vollsicherung und kommen deshalb vorher nach firefox-<Zeitpunkt>/.
# Die Dots schreiben bisher nur nach ~/.mozilla/firefox/*.default*; ~/.config/mozilla ist
# der Ort neuerer Firefox-Versionen und wird vorsorglich mitgenommen.
firefox_sichern() {
  local ziel="$BACKUP_ROOT/firefox-$STAMP" n=1 f rel da=0
  while [ -e "$ziel" ]; do
    ziel="$BACKUP_ROOT/firefox-$STAMP-$n"
    n=$((n + 1))
  done
  for f in "$HOME_DIR"/.mozilla/firefox/*.default*/user.js "$HOME_DIR"/.mozilla/firefox/*.default*/chrome/userChrome.css \
    "$HOME_DIR"/.config/mozilla/firefox/*.default*/user.js "$HOME_DIR"/.config/mozilla/firefox/*.default*/chrome/userChrome.css; do
    if [ ! -e "$f" ] && [ ! -L "$f" ]; then continue; fi
    rel="${f#"$HOME_DIR"/}"
    (umask 077 && mkdir -p "$(dirname "$ziel/$rel")" && cp -PpR "$f" "$ziel/$rel") ||
      fehler "Die Datei ~/$rel lässt sich nicht nach $ziel sichern. caelestia install würde sie ersetzen und wurde deshalb nicht gestartet." \
        "The file ~/$rel cannot be saved to $ziel. caelestia install would replace it, so that step was not started."
    da=1
  done
  [ "$da" -eq 0 ] || msg "Firefox-Dateien (user.js, userChrome.css) gesichert, weil caelestia install sie ersetzt: $ziel" \
    "Firefox files (user.js, userChrome.css) saved because caelestia install replaces them: $ziel"
}
if [ ! -e "$LAEUFT" ] && [ -f "$HYPR_CONF" ] && grep -qi caelestia "$HYPR_CONF"; then
  msg "Caelestia ist schon eingerichtet (~/.config/hypr/hyprland.lua)." "Caelestia is already set up (~/.config/hypr/hyprland.lua)."
else
  if [ -e "$LAEUFT" ]; then
    msg "Beim letzten Mal lief caelestia install nicht bis zum Ende – es wird wiederholt." \
      "Last time caelestia install did not finish – it is run again."
  fi
  # Caelestia lädt alle Pakete in einem Zug: Bricht ein AUR-Download ab, scheitert alles.
  # Deshalb kommen die AUR-Pakete vorher einzeln dran. Klappt es nicht, versucht es Caelestia.
  msg "Lade die AUR-Pakete für Caelestia …" "Getting the AUR packages for Caelestia …"
  for p in darkly-bin qtengine papirus-folders; do
    rc=0
    wiederhole yay -S --needed ${NOCONFIRM[@]+"${NOCONFIRM[@]}"} "$p" || rc=$?
    [ "$rc" -ne 130 ] || exit 130
    [ "$rc" -eq 0 ] || msg "Hinweis: $p ließ sich nicht installieren." "Note: $p could not be installed."
  done
  firefox_sichern
  : >"$LAEUFT" || fehler "$LAEUFT lässt sich nicht anlegen – caelestia install wurde nicht gestartet." \
    "$LAEUFT cannot be created – caelestia install was not started."
  msg "Richte Caelestia ein: caelestia install. Bei Rückfragen ist die Standardantwort (Enter) richtig." \
    "Setting up Caelestia: caelestia install. If it asks, the default answer (Enter) is right."
  if { : <"$TTY"; } 2>/dev/null; then
    caelestia install ${CAELESTIA_OPTS[@]+"${CAELESTIA_OPTS[@]}"} <"$TTY" || caelestia_fehler
  else
    caelestia install ${CAELESTIA_OPTS[@]+"${CAELESTIA_OPTS[@]}"} || caelestia_fehler
  fi
  rm -f "$LAEUFT" || true # bleibt sie liegen, läuft caelestia install nur noch einmal
fi

# --- 6. Sicherung ------------------------------------------------------------------
BK="$BACKUP_ROOT/$STAMP"
n=1
while [ -e "$BK" ]; do
  BK="$BACKUP_ROOT/$STAMP-$n"
  n=$((n + 1))
done
(umask 077 && mkdir -p "$BK")
: >"$BK/.orchard-ziele"
: >"$BK/.orchard-neu"
# Was dieser Lauf an Paketen installiert hat (für den Hinweis in uninstall.sh).
if [ "${#MISSING_REPO[@]}" -gt 0 ]; then printf '%s\n' "${MISSING_REPO[@]}"; fi >"$BK/.orchard-pakete"
if [ "${#MISSING_AUR[@]}" -gt 0 ]; then printf '%s\n' "${MISSING_AUR[@]}"; fi >"$BK/.orchard-aur-pakete"
# Erste Installation: diese Sicherung ist der Zustand vor Orchard (für uninstall.sh).
ERST=0
[ -e "$BACKUP_ROOT/.installiert" ] || ERST=1
[ "$ERST" -eq 1 ] && touch "$BK/.orchard-ursprung"
# Hat vorher schon ein Live-Sync (dev/sync.sh) Orchard verteilt, ist der jetzige
# Stand nicht mehr der vor Orchard. Dann gilt: <name>.vor-orchard ist das Original
# von <name> (der jetzige Stand bleibt als <name>.orchard-stand in der Sicherung);
# Marke und .vor-orchard-Dateien sind „neu“. Der Shell-Ordner wird normal gesichert
# (er kann .git/ oder build/ enthalten, die der Sync nie löscht).
VORSYNC=0
[ "$ERST" -eq 1 ] && [ -e "$HOME_DIR/.config/caelestia/.orchard-erstlauf" ] && VORSYNC=1
while IFS= read -r rel; do
  src="$HOME_DIR/$rel"
  if grep -qxF "$rel" <<<"$STIL_ORDNER"; then
    echo "$rel" >>"$BK/.orchard-ziele"
    echo "$rel" >>"$BK/.orchard-neu"
    continue
  fi
  # Vorhandene Einstellungsdatei des Nutzers: Das Verteilen ändert sie nie, also auch
  # nicht sichern oder beim Rückweg zurücksetzen (für den Stil sichert orchard-style).
  if is_user_setting "$rel" && { [ -e "$src" ] || [ -L "$src" ]; } && [ ! -e "$src.vor-orchard" ]; then
    # Ausnahme nach einem Sync: gleicht sie der Startdatei aus dem Repo, hat sie
    # der Sync angelegt – dann gilt sie als neu. Ist schon ein Stil aktiv, zählt der
    # Stand davor.
    davor="$STIL_MERK/vorher/${rel##*/}"
    [ -e "$davor" ] || davor="$src"
    if [ "$VORSYNC" -eq 1 ] && [ -f "$davor" ] && [ ! -L "$davor" ] &&
      { cmp -s "$davor" "$REPO/overlay/caelestia/${rel#.config/caelestia/}" || frueher "$davor"; }; then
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
            mv "$orig" "$orig.orchard-stand" ||
              fehler "Sicherung von ~/$rel fehlgeschlagen – in diesem Lauf wurden keine Orchard-Dateien verteilt." \
                "Backing up ~/$rel failed – no Orchard files were copied in this run."
          fi
          cp -p "$src" "$orig" ||
            fehler "Sicherung von ~/$rel fehlgeschlagen – in diesem Lauf wurden keine Orchard-Dateien verteilt." \
              "Backing up ~/$rel failed – no Orchard files were copied in this run."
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
    cp -PpR "$src" "$BK/$rel" ||
      fehler "Sicherung von ~/$rel fehlgeschlagen – es wurden keine Orchard-Dateien verteilt." \
        "Backing up ~/$rel failed – no Orchard files were copied."
  else
    echo "$rel" >>"$BK/.orchard-neu"
  fi
done < <(targets)
touch "$BACKUP_ROOT/.installiert"
msg "Sicherung: $BK" "Backup: $BK"

# Ist der Shell-Ordner ein Symlink, würde rsync --delete im Linkziel löschen. Der Link
# ist gesichert; er wird entfernt (nur der Link, nie das Ziel), damit rsync einen echten
# Ordner anlegt. uninstall.sh stellt den Link wieder her.
QS="$HOME_DIR/.config/quickshell/caelestia"
if [ -L "$QS" ]; then
  msg "Hinweis: ~/.config/quickshell/caelestia war ein Link; er wird durch einen Ordner ersetzt (Linkziel bleibt unberührt)." \
    "Note: ~/.config/quickshell/caelestia was a link; it is replaced by a folder (the link target is not touched)."
  rm "$QS"
fi

# --- 7. Verteilen (gleiche Paare wie der Live-Sync) ----------------------------------
ORCHARD_REPO="$REPO" ORCHARD_TARGET="$HOME_DIR" bash "$REPO/dev/sync.sh" >/dev/null ||
  fehler "Verteilen fehlgeschlagen. Rückweg: bash $REPO/uninstall.sh" "Copying the files failed. To go back: bash $REPO/uninstall.sh"
msg "Dateien verteilt." "Files are in place."

# --- 7a. Aussehen ---------------------------------------------------------------------
# Scheitert der Stil, läuft die Installation weiter; orchard-style ändert dann nichts oder
# sagt, wie es zurückgeht.
if [ -n "$STIL" ]; then
  if ! HOME="$HOME_DIR" ORCHARD_REPO="$REPO" bash "$REPO/home/.local/bin/orchard-style" "$STIL"; then
    msg "Hinweis: Der Stil $STIL wurde nicht vollständig angewendet; der Rest der Installation läuft weiter. Später erneut versuchen mit: bash $REPO/home/.local/bin/orchard-style $STIL" \
      "Note: The style $STIL was not fully applied; the rest of the installation continues. Try again later with: bash $REPO/home/.local/bin/orchard-style $STIL"
  fi
elif [ "$KEIN_STIL" -eq 1 ] && [ ! -e "$STIL_MERK/stil" ]; then
  # Merken, damit eine spätere Installation ohne Angabe den Stil nicht doch anwendet.
  if mkdir -p "${STIL_AB%/*}"; then : >"$STIL_AB" || true; fi
fi

# --- 7b. Programme (freiwillig) -------------------------------------------------------
# Scheitern, Ablehnen oder Strg+C beendet nur diesen Schritt, nie die Installation.
# Befehl für später. Liegt das Repo nicht am Standardort, braucht orchard-apps den Pfad
# zur Liste; in einfachen Anführungszeichen geht er in bash, zsh und fish.
# shellcheck disable=SC2088 # nur Anzeige, die Tilde soll stehen bleiben
APPS_SPAETER="~/.local/bin/orchard-apps"
if [ ! "$REPO" -ef "$HOME_DIR/.local/share/orchard-dots" ]; then
  APPS_SPAETER="ORCHARD_REPO='$(printf '%s' "$REPO" | sed "s/'/'\\\\''/g")' $APPS_SPAETER"
fi
apps_starten() {
  local rc=0
  trap ':' INT
  HOME="$HOME_DIR" ORCHARD_REPO="$REPO" ORCHARD_TTY="$TTY" bash "$REPO/home/.local/bin/orchard-apps" "$@" || rc=$?
  trap - INT
  [ "$rc" -ne 130 ] || echo # nach ^C in eine neue Zeile
  if [ "$rc" -ne 0 ]; then
    msg "Hinweis: Nicht alle Programme wurden installiert; der Rest der Installation läuft weiter. Später erneut versuchen mit: $APPS_SPAETER" \
      "Note: Not all apps were installed; the rest of the installation continues. Try again later with: $APPS_SPAETER"
  fi
}
APPS_OPTS=()
[ "$JA" -eq 1 ] && APPS_OPTS=(--ja)
case "$APPS_ART" in
  liste) apps_starten ${APPS_OPTS[@]+"${APPS_OPTS[@]}"} --apps "$APPS" ;;
  menue) apps_starten ;;
  *) msg "Programme kannst du später auswählen mit: $APPS_SPAETER" "You can choose apps later with: $APPS_SPAETER" ;;
esac

# --- 8. Bilder ---------------------------------------------------------------------
if [ "$OHNE_BILDER" -eq 0 ]; then
  msg "Lade Hintergrundbilder …" "Downloading wallpapers …"
  if ! HOME="$HOME_DIR" bash "$REPO/home/.local/bin/orchard-wallpapers" --ziel "$HOME_DIR/Pictures/Wallpapers/serpantinum"; then
    msg "Hinweis: Die Hintergrundbilder konnten nicht geladen werden. Später erneut versuchen mit: ~/.local/bin/orchard-wallpapers" \
      "Note: The wallpapers could not be downloaded. Try again later with: ~/.local/bin/orchard-wallpapers"
  fi
fi

# --- 9. Ende ------------------------------------------------------------------------
msg "
Fertig! Abmelden und neu anmelden – dann startet alles frisch.
Läuft die Shell noch nicht, starte sie mit: caelestia shell -d
Nur die Orchard-Teile entfernen: bash $REPO/uninstall.sh
Alles auf den Stand vor Orchard: bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh
  (das betrifft ~/.config und ~/.bashrc, ~/.bash_profile, ~/.profile, ~/.zshrc; Pakete,
  ~/.local/share und die Login-Shell bleiben – die Login-Shell zurück: chsh -s /bin/bash)" "
Done! Log out and back in – then everything starts fresh.
If the shell is not running yet, start it with: caelestia shell -d
Remove only the Orchard parts: bash $REPO/uninstall.sh
Everything back to the state before Orchard: bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh
  (this covers ~/.config and ~/.bashrc, ~/.bash_profile, ~/.profile, ~/.zshrc; packages,
  ~/.local/share and the login shell stay – login shell back: chsh -s /bin/bash)"
