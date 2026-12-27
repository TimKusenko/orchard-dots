#!/usr/bin/env bash
# Orchard – Installation mit einem Befehl:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
#
# Läuft per curl (dann wird das Repo nach ~/.local/share/orchard-dots geladen und das Skript
# von dort neu gestartet) oder direkt aus einem Checkout. Ein zweiter Lauf aktualisiert.
#
# Reihenfolge: sichern → Pakete → Dateien bereitlegen → prüfen → umstellen → Login → Bilder.
# Bis „umstellen“ bleiben deine Einstellungen unverändert. Jeder Schritt lässt sich wiederholen.
# Eine frühere Oberfläche wird beim Umstellen ganz entfernt (bin/orchard-altlasten), Programme bleiben.
# Eigene Einstellungen, die Orchard ersetzt, kommen nach ~/.local/share/orchard-dots-backup/alt-<Zeitpunkt>/,
# ~/.config liegt dort zusätzlich komplett als Archiv; uninstall.sh holt die Einstellungen zurück.
#
# Umgebung (vor allem für Tests):
#   ORCHARD_LANG          de oder en; sonst entscheidet LC_ALL, LC_MESSAGES, LANG
#   ORCHARD_HOME          Klon-Ziel, Standard ~/.local/share/orchard-dots
#   ORCHARD_REPO_URL      Standard https://github.com/TimKusenko/orchard-dots.git
#   ORCHARD_WURZEL        Ersatz für / bei Systemdateien
#   ORCHARD_TTY           Woher die Antwort gelesen wird, Standard /dev/tty
set -euo pipefail

case "${ORCHARD_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in de*) L=de ;; *) L=en ;; esac
# msg "deutsch" "english"
msg() { if [ "$L" = de ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }
schritt() { printf '\n\033[1m%s\033[0m\n' "$(msg "$1" "$2")"; }
fehler() {
  msg "Fehler: $1" "Error: $2" >&2
  exit 1
}

DRY=0 JA=0 BILDER=1 LOGIN=1 AGENT=frage APPS="" APPS_ART=menue naechstes=""
for arg in "$@"; do
  if [ -n "$naechstes" ]; then
    case "$arg" in "" | -*) break ;; esac
    APPS="$arg" APPS_ART=liste naechstes=""
    continue
  fi
  case "$arg" in
    --dry-run) DRY=1 ;;
    --ja | --yes) JA=1 ;;
    --ohne-bilder | --no-wallpapers) BILDER=0 ;;
    --ohne-login | --no-login) LOGIN=0 ;;
    --agent) AGENT=1 ;;
    --ohne-agent | --no-agent) AGENT=0 ;;
    --apps) naechstes=apps ;;
    --keine-apps | --no-apps) APPS_ART=keine ;;
    -h | --help)
      msg "Aufruf: install.sh [Optionen]

  --dry-run      nur anzeigen, nichts ändern
  --ja           nicht nachfragen
  --ohne-bilder  die Bildersammlung (190 MB) nicht laden
  --ohne-login   den Login-Bildschirm nicht einrichten
  --agent        den Agenten für Aufgaben im Assistenten laden (11 MB, sonst Frage)
  --ohne-agent   den Agenten nicht laden und nicht fragen
  --apps LISTE   diese Programme mitinstallieren, z. B. --apps firefox,chrome
  --keine-apps   keine Programme anbieten" \
        "Usage: install.sh [options]

  --dry-run        only show, change nothing
  --yes            do not ask
  --no-wallpapers  do not download the wallpaper collection (190 MB)
  --no-login       do not set up the login screen
  --agent          download the agent for tasks in the assistant (11 MB, else asked)
  --no-agent       do not download the agent and do not ask
  --apps LIST      also install these apps, e.g. --apps firefox,chrome
  --no-apps        do not offer any apps"
      exit 0
      ;;
    *)
      msg "Unbekannte Option: $arg" "Unknown option: $arg" >&2
      exit 64
      ;;
  esac
done
if [ -n "$naechstes" ]; then
  msg "--apps braucht eine Liste, z. B. --apps firefox,chrome" "--apps needs a list, e.g. --apps firefox,chrome" >&2
  exit 64
fi
[ "$JA" -eq 1 ] && [ "$APPS_ART" = menue ] && APPS_ART=keine

W="${ORCHARD_WURZEL:-}"
TTY="${ORCHARD_TTY:-/dev/tty}"
KLON="${ORCHARD_HOME:-$HOME/.local/share/orchard-dots}"
KONF="$HOME/.config"
SICHER="$HOME/.local/share/orchard-dots-backup"
STAMP="$(date +%Y%m%d-%H%M%S)"
ALT="$SICHER/alt-$STAMP"

# --- Prüfungen ---------------------------------------------------------------------------
[ "$(id -u)" != 0 ] || fehler "Bitte nicht als root oder mit sudo starten. Das Skript fragt selbst nach sudo, wo es nötig ist." \
  "Please do not run this as root or with sudo. The script asks for sudo itself where it is needed."
[ -f "$W/etc/arch-release" ] || fehler "Orchard ist nur für Arch Linux gedacht." "Orchard is for Arch Linux only."
[ ! -L "$KONF" ] || fehler "Der Ordner ~/.config ist ein Link. Das sichert Orchard nicht zuverlässig – nichts geändert." \
  "The folder ~/.config is a link. Orchard cannot back that up reliably – nothing changed."
if ! command -v git >/dev/null 2>&1; then
  if [ "$DRY" -eq 1 ]; then fehler "git fehlt: sudo pacman -S git" "git is missing: sudo pacman -S git"; fi
  msg "git fehlt und wird installiert …" "git is missing and will be installed …"
  sudo pacman -S --needed git || fehler "git ließ sich nicht installieren." "git could not be installed."
fi

# --- Repo --------------------------------------------------------------------------------
voll() { [ -f "$1/install.sh" ] && [ -f "$1/orchard/shell.qml" ] && [ -f "$1/packages/pacman.txt" ]; }
REPO=""
selbst="${BASH_SOURCE[0]:-}"
if [ -n "$selbst" ] && [ -f "$selbst" ]; then
  d="$(cd "$(dirname "$selbst")" && pwd)"
  if voll "$d"; then REPO="$d"; fi
fi
if [ -z "$REPO" ]; then
  [ -z "${ORCHARD_REEXEC:-}" ] || fehler "$KLON ist unvollständig." "$KLON is incomplete."
  laden=0
  if [ -d "$KLON/.git" ]; then
    msg "Aktualisiere $KLON …" "Updating $KLON …"
    git -C "$KLON" pull --ff-only || laden=1
  elif [ -e "$KLON" ]; then
    fehler "$KLON gibt es schon, ist aber keine Orchard-Kopie. Bitte umbenennen." "$KLON exists but is not a copy of Orchard. Please rename it."
  fi
  if [ ! -d "$KLON/.git" ] || [ "$laden" -eq 1 ]; then
    mkdir -p "$(dirname "$KLON")"
    rm -rf "$KLON.neu"
    git clone --depth 1 "${ORCHARD_REPO_URL:-https://github.com/TimKusenko/orchard-dots.git}" "$KLON.neu" ||
      fehler "Herunterladen fehlgeschlagen. Besteht eine Internetverbindung?" "The download failed. Is there an internet connection?"
    # Passt der alte Stand nicht mehr (eigene Änderungen, neu aufgebaute Geschichte), bleibt er daneben liegen.
    if [ -d "$KLON" ]; then
      msg "Neu geladen. Der alte Ordner bleibt als $KLON.alt-$STAMP." "Downloaded again. The old folder stays as $KLON.alt-$STAMP."
      mv "$KLON" "$KLON.alt-$STAMP"
    fi
    mv "$KLON.neu" "$KLON"
  fi
  voll "$KLON" || fehler "$KLON ist unvollständig." "$KLON is incomplete."
  export ORCHARD_REEXEC=1
  # Bei „curl … | bash“ ist die Eingabe der Rest dieses Skripts; pacman soll die Tastatur fragen.
  if [ ! -t 0 ] && { : <"$TTY"; } 2>/dev/null; then exec bash "$KLON/install.sh" "$@" <"$TTY"; fi
  exec bash "$KLON/install.sh" "$@"
fi

# --- Plan --------------------------------------------------------------------------------
da() { pacman -Qq "$1" >/dev/null 2>&1; }

PAKETE=()
while IFS= read -r p; do PAKETE+=("$p"); done < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$REPO/packages/pacman.txt")
FEHLEN=()
for p in "${PAKETE[@]}"; do da "$p" || FEHLEN+=("$p"); done

# Orchard braucht quickshell und die Symbolschrift aus den Repos. Die -git-Fassungen schließen sie aus;
# solange die alte Oberfläche noch läuft, werden die neuen nur geladen und erst beim Umstellen getauscht.
TAUSCH=()
for p in quickshell ttf-material-symbols-variable; do
  if da "$p-git"; then TAUSCH+=("$p"); fi
done
# Pakete, bei denen pacman gleich selbst fragt, ob es sie ersetzen darf.
ERSETZT=()
for p in tlp hyprland-git; do da "$p" && ERSETZT+=("$p"); done

schreib_pfade() { # eigene Einstellungen (relativ zu ~), die zur Seite gelegt werden
  local f
  # Die alte Oberfläche ist dann schon entfernt (orchard-altlasten); ein Hyprland-Ordner ist jetzt der eigene.
  if [ -e "$KONF/hypr" ] || [ -L "$KONF/hypr" ]; then
    # Schon Orchards eigener Ordner? Dann wird er nur aktualisiert.
    grep -qs '^-- Orchard – Hyprland-Einrichtung' "$KONF/hypr/hyprland.lua" || echo .config/hypr
  fi
  # Reste einer frühen Orchard-Fassung.
  for f in .local/share/orchard-style .local/bin/orchard-apps .local/bin/orchard-shell .local/bin/orchard-style .local/bin/orchard-wallpapers; do
    if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then echo "$f"; fi
  done
  return 0
}
altlasten() { python3 "$REPO/bin/orchard-altlasten" "$@"; }
anmelder() { # der jetzt eingeschaltete Login-Manager, z. B. sddm.service
  local l
  if l="$(readlink "$W/etc/systemd/system/display-manager.service" 2>/dev/null)"; then
    echo "${l##*/}"
    return 0
  fi
  # ly meldet sich nicht als display-manager an.
  for l in "$W"/etc/systemd/system/*.target.wants/ly@*.service "$W"/etc/systemd/system/*.target.wants/ly.service; do
    if [ -L "$l" ]; then
      echo "${l##*/}"
      return 0
    fi
  done
}

schritt "Orchard-Installation" "Orchard installation"
msg "Das passiert:" "This is what happens:"
msg "  1. ~/.config wird komplett gesichert (nach ~/.local/share/orchard-dots-backup/)" \
  "  1. All of ~/.config is backed up (to ~/.local/share/orchard-dots-backup/)"
msg "  2. Arch wird aktualisiert (pacman -Syu) und diese Pakete kommen dazu:" "  2. Arch is updated (pacman -Syu) and these packages are added:"
if [ "${#FEHLEN[@]}" -gt 0 ]; then printf '%s\n' "${FEHLEN[*]}" | fold -s -w 72 | sed 's/^/       /'; else msg "       keine, alle schon da" "       none, all here already"; fi
msg "  3. Orchard wird eingerichtet: ~/.config/quickshell/orchard, ~/.config/hypr, ~/.local/bin/orchard-*" \
  "  3. Orchard is set up: ~/.config/quickshell/orchard, ~/.config/hypr, ~/.local/bin/orchard-*"
if command -v python3 >/dev/null 2>&1; then
  reste="$(altlasten zeige 2>/dev/null || true)"
  case "$reste" in
    "" | *"nichts mehr da"* | *"Nothing of the old"*) ;;
    *)
      msg "     Eine frühere Oberfläche wird ganz entfernt (Programme bleiben):" "     An earlier desktop is removed completely (apps stay):"
      printf '%s\n' "$reste" | head -24 | sed 's/^/       /'
      n="$(printf '%s\n' "$reste" | wc -l | tr -d ' ')"
      [ "$n" -le 24 ] || msg "       … und $((n - 24)) Zeilen mehr (alles: orchard-altlasten zeige)" "       … and $((n - 24)) more lines (all of it: orchard-altlasten zeige)"
      ;;
  esac
else
  msg "     Reste einer früheren Oberfläche werden beim Umstellen gesucht und entfernt (Programme bleiben)." \
    "     Leftovers of an earlier desktop are looked for and removed when switching over (apps stay)."
fi
msg "     Das Systemprotokoll wird auf 100 MB begrenzt (/etc/systemd/journald.conf.d/orchard.conf)." \
  "     The system journal is limited to 100 MB (/etc/systemd/journald.conf.d/orchard.conf)."
zur_seite="$(schreib_pfade)"
if [ -n "$zur_seite" ]; then
  msg "     Eigene Einstellungen, zur Seite gelegt (nicht gelöscht):" "     Your own settings, moved aside (not deleted):"
  printf '%s\n' "$zur_seite" | sed 's|^|       ~/|'
fi
for p in ${ERSETZT[@]+"${ERSETZT[@]}"}; do
  msg "     pacman fragt gleich, ob es $p ersetzen darf – mit j antworten." "     pacman will ask whether it may replace $p – answer y."
done
if [ "$LOGIN" -eq 1 ]; then
  dm="$(anmelder)"
  if [ "$dm" = greetd.service ]; then dm=""; fi
  msg "  4. Login-Bildschirm beim Start (greetd)${dm:+, statt $dm}" "  4. Login screen at startup (greetd)${dm:+, instead of $dm}"
fi
[ "$BILDER" -eq 0 ] || msg "  5. Bildersammlung, 190 MB" "  5. Wallpaper collection, 190 MB"
msg "Deine Programme, Dateien, Browserdaten und WLAN-Netze bleiben." "Your apps, files, browser data and Wi-Fi networks stay."
msg "Dauer: etwa 10–30 Minuten, je nach Internet. sudo fragt einmal am Anfang nach deinem Passwort." \
  "Takes about 10–30 minutes depending on your connection. sudo asks for your password once at the start."
if command -v lspci >/dev/null 2>&1 && grep -qi nvidia < <(lspci 2>/dev/null); then
  msg "Hinweis: Nvidia-Grafik erkannt. Orchard ist mit Intel- und AMD-Grafik getestet; mit Nvidia kann der Login schwarz bleiben (dann Strg+Alt+F3)." \
    "Note: Nvidia graphics found. Orchard is tested with Intel and AMD graphics; with Nvidia the login may stay black (then Ctrl+Alt+F3)."
fi
echo
if [ "$DRY" -eq 1 ]; then
  msg "Probelauf – nichts geändert." "Dry run – nothing changed."
  exit 0
fi

frage() { # frage "deutsch" "english" → 0 bei Ja
  local a=""
  [ "$JA" -eq 0 ] || return 0
  printf '%s' "$(msg "$1 [j/N] " "$2 [y/N] ")"
  if ! { read -r a <"$TTY"; } 2>/dev/null; then
    echo
    fehler "Keine Eingabe möglich. Bitte in einem Terminal starten oder --ja anhängen." "No input possible. Run this in a terminal or add --yes."
  fi
  case "$a" in j | J | ja | Ja | JA | y | Y | yes | Yes) return 0 ;; *) return 1 ;; esac
}
frage "Loslegen?" "Start?" || {
  msg "Abgebrochen – nichts geändert." "Cancelled – nothing changed."
  exit 0
}

# Bricht etwas ab (Fehler oder Strg+C), sagt das Skript, wo – ein neuer Lauf macht dort weiter.
STUFE="" probe="" halter=""
aufraeumen() {
  local rc=$?
  [ -z "$halter" ] || kill "$halter" 2>/dev/null || true
  [ -z "$probe" ] || rm -rf "$probe"
  if [ "$rc" -ne 0 ] && [ -n "$STUFE" ]; then
    msg "
Abgebrochen bei Schritt $STUFE – einfach denselben Befehl noch einmal starten, er macht dort weiter.
Sicherung von ~/.config: $SICHER" "
Stopped at step $STUFE – just run the same command again, it continues from there.
Backup of ~/.config: $SICHER" >&2
  fi
  exit "$rc"
}
trap aufraeumen EXIT
trap 'exit 130' INT TERM
# Einmal nach dem Passwort fragen und sudo wach halten, damit der Lauf nicht unbemerkt wartet.
sudo -v || fehler "Ohne sudo geht es nicht – nichts geändert." "This needs sudo – nothing changed."
(while sleep 50; do
  kill -0 "$$" 2>/dev/null || exit 0
  sudo -n -v 2>/dev/null || true
done) >/dev/null 2>&1 </dev/null &
halter=$!

# --- 1. Sicherung ------------------------------------------------------------------------
STUFE="1/6"
schritt "1/6 Sicherung" "1/6 Backup"
mkdir -p "$KONF" "${SICHER%/*}"
(umask 077 && mkdir -p "$SICHER")
chmod 700 "$SICHER"
ARCHIV="$SICHER/config-$STAMP.tar.gz"
rc=0
# Browserprofile und Zwischenspeicher sind groß und werden von Orchard nie angefasst.
(umask 077 && cd "$HOME" && exec tar -czf "$ARCHIV.unfertig" \
  --exclude='.config/chromium' --exclude='.config/google-chrome' --exclude='.config/BraveSoftware' --exclude='.config/mozilla' \
  --exclude='*/Cache' --exclude='*/cache' --exclude='*/CachedData' --exclude='*/Code Cache' .config) || rc=$?
# 1 heißt bei tar nur: Eine Datei hat sich beim Lesen geändert. Das Archiv ist trotzdem ganz.
if [ "$rc" -gt 1 ] || ! tar -tzf "$ARCHIV.unfertig" >/dev/null 2>&1; then
  rm -f "$ARCHIV.unfertig"
  fehler "Die Sicherung von ~/.config ist fehlgeschlagen – nichts geändert. Platz prüfen mit: df -h ~" \
    "Backing up ~/.config failed – nothing changed. Check the free space with: df -h ~"
fi
mv "$ARCHIV.unfertig" "$ARCHIV"
cp "$REPO/uninstall.sh" "$SICHER/uninstall.sh"
msg "Gesichert: $ARCHIV" "Saved: $ARCHIV"
# Die erste Sicherung (Stand vor Orchard) und die drei neuesten bleiben.
alle=()
for f in "$SICHER"/config-[0-9]*.tar.gz; do alle+=("$f"); done
i=1
while [ "$i" -lt $((${#alle[@]} - 3)) ]; do
  rm -f "${alle[$i]}"
  i=$((i + 1))
done

# --- 2. Pakete ---------------------------------------------------------------------------
STUFE="2/6"
schritt "2/6 Pakete" "2/6 Packages"
if [ "$JA" -eq 1 ] && da pulseaudio; then
  fehler "pulseaudio ist installiert und muss durch pipewire-pulse ersetzt werden; das fragt pacman nach. Bitte ohne --ja starten." \
    "pulseaudio is installed and has to be replaced by pipewire-pulse; pacman asks about that. Please run this without --yes."
fi
OHNE_FRAGE=()
[ "$JA" -eq 0 ] || OHNE_FRAGE=(--noconfirm)
wiederhole() { # bis zu dreimal, für schlechte Verbindungen; Strg+C beendet sofort
  local v=1 rc
  while :; do
    rc=0
    "$@" || rc=$?
    if [ "$rc" -eq 0 ] || [ "$rc" -eq 130 ] || [ "$v" -ge 3 ]; then return "$rc"; fi
    v=$((v + 1))
    msg "Versuch $v von 3 …" "Attempt $v of 3 …"
    sleep "${ORCHARD_PAUSE:-5}"
  done
}
# Die Tausch-Pakete (siehe TAUSCH oben) werden jetzt nur geladen.
JETZT=()
for p in "${PAKETE[@]}"; do
  case " ${TAUSCH[*]-} " in *" $p "*) continue ;; esac
  JETZT+=("$p")
done
# Ganz aktualisieren: Arch unterstützt keine halben Updates, und die Shell braucht das passende Qt.
wiederhole sudo pacman -Syu --needed ${OHNE_FRAGE[@]+"${OHNE_FRAGE[@]}"} "${JETZT[@]}" ||
  fehler "Die Pakete ließen sich nicht installieren. Am Desktop wurde noch nichts geändert. Meldung von pacman oben lesen, dann den Befehl noch einmal starten." \
    "The packages could not be installed. The desktop has not been changed yet. Read pacman's message above, then run the command again."
if [ "${#TAUSCH[@]}" -gt 0 ]; then
  wiederhole sudo pacman -Sw --noconfirm "${TAUSCH[@]}" || fehler "${TAUSCH[*]} ließ sich nicht laden." "${TAUSCH[*]} could not be downloaded."
fi
# Was Orchard braucht, darf beim Aufräumen nicht als „nicht mehr nötig“ verschwinden.
sudo pacman -D --asexplicit "${JETZT[@]}" >/dev/null
# Ebenso die Login-Shell (etwa fish): Ohne sie könnte man sich nicht mehr anmelden.
shell="$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || true)"
if [ -n "$shell" ] && p="$(pacman -Qqo "$shell" 2>/dev/null)"; then sudo pacman -D --asexplicit "$p" >/dev/null || true; fi

# --- 3. Dateien bereitlegen und prüfen -----------------------------------------------------
STUFE="3/6"
schritt "3/6 Dateien" "3/6 Files"
ablegen() { # ablegen <ordner aus dem repo> <ziel>: erst daneben kopieren, dann tauschen
  mkdir -p "$(dirname "$2")"
  rm -rf "$2.neu"
  cp -R "$1" "$2.neu"
  rm -rf "$2.weg"
  if [ -e "$2" ] || [ -L "$2" ]; then mv "$2" "$2.weg"; fi
  mv "$2.neu" "$2"
  rm -rf "$2.weg"
}
ablegen "$REPO/orchard" "$KONF/quickshell/orchard"
# Welcher Stand eingerichtet ist: orchard-aktualisieren vergleicht damit.
mkdir -p "$HOME/.local/state/orchard" && git -C "$REPO" rev-parse HEAD >"$HOME/.local/state/orchard/stand" 2>/dev/null || true
mkdir -p "$HOME/.local/bin" "$KONF/orchard"
printf '%s\n' "$REPO" >"$KONF/orchard/repo" # „Programme holen“ findet so Themen und Schutzliste
for f in "$REPO"/bin/orchard-*; do
  cp "$f" "$HOME/.local/bin/.${f##*/}.neu"
  chmod 755 "$HOME/.local/bin/.${f##*/}.neu"
  mv -f "$HOME/.local/bin/.${f##*/}.neu" "$HOME/.local/bin/${f##*/}"
done
mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps"
cp "$REPO"/menue/*.desktop "$HOME/.local/share/applications/"
# Fotos öffnet Bilder, solange der Nutzer nichts anderes gewählt hat.
if command -v xdg-mime >/dev/null 2>&1 && [ -z "$(xdg-mime query default image/jpeg 2>/dev/null)" ]; then
  xdg-mime default orchard-fotos.desktop image/jpeg image/png image/webp image/gif image/bmp image/tiff image/heif image/avif || true
fi
# Vorschau öffnet PDFs, solange der Nutzer nichts anderes gewählt hat.
if command -v xdg-mime >/dev/null 2>&1 && [ -z "$(xdg-mime query default application/pdf 2>/dev/null)" ]; then
  xdg-mime default orchard-vorschau.desktop application/pdf || true
fi
# Mail öffnet mailto:-Verweise, solange der Nutzer kein anderes Mailprogramm gewählt hat.
if command -v xdg-mime >/dev/null 2>&1 && [ -z "$(xdg-mime query default x-scheme-handler/mailto 2>/dev/null)" ]; then
  xdg-mime default orchard-mail.desktop x-scheme-handler/mailto || true
fi
# Ebenso Video für Videos.
if command -v xdg-mime >/dev/null 2>&1 && [ -z "$(xdg-mime query default video/mp4 2>/dev/null)" ]; then
  xdg-mime default orchard-video.desktop video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo video/mpeg video/ogg video/x-m4v || true
fi
# Ersatz für fremde Einträge (Terminal-Symbol, doppelte Dateimanager): nie über einen eigenen des Nutzers.
for f in "$REPO"/menue/ersatz/*.desktop; do
  z="$HOME/.local/share/applications/${f##*/}"
  if [ ! -e "$z" ] || grep -qx 'X-Orchard=true' "$z"; then cp "$f" "$z"; fi
done
cp "$REPO"/menue/symbole/*.svg "$HOME/.local/share/icons/hicolor/scalable/apps/"
# Nur die Vorlagen; eingeschaltet werden die Dienste erst in der Infrastruktur-App.
mkdir -p "$HOME/.config/systemd/user"
cp "$REPO"/systemd/orchard-* "$HOME/.config/systemd/user/"
if command -v systemctl >/dev/null 2>&1; then systemctl --user daemon-reload >/dev/null 2>&1 || true; fi
if [ ! -e "$KONF/orchard/eigene.lua" ]; then
  msg "-- Eigene Anweisungen für Hyprland. Orchard überschreibt diese Datei nie.
-- Beispiel: hl.bind(\"SUPER + G\", hl.dsp.exec_cmd(\"gimp\"))" \
    "-- Your own commands for Hyprland. Orchard never overwrites this file.
-- Example: hl.bind(\"SUPER + G\", hl.dsp.exec_cmd(\"gimp\"))" >"$KONF/orchard/eigene.lua"
fi
# Der neue Hyprland-Ordner wird geprüft, bevor er den alten ersetzt.
probe="$(mktemp -d)"
mkdir -p "$probe/hypr"
cp "$REPO"/hypr/*.lua "$probe/hypr/"
if ! pruefung="$(XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$probe}" Hyprland --verify-config --config "$probe/hypr/hyprland.lua" 2>&1)"; then
  printf '%s\n' "$pruefung" | tail -15 >&2
  fehler "Hyprland nimmt die neue Einrichtung nicht an. Dein bisheriger Desktop ist unverändert. Bitte die Meldung oben auf GitHub melden." \
    "Hyprland does not accept the new setup. Your current desktop is unchanged. Please report the message above on GitHub."
fi
msg "Geprüft und bereit." "Checked and ready."

# --- 4. Umstellen ------------------------------------------------------------------------
STUFE="4/6"
schritt "4/6 Umstellen" "4/6 Switching over"
msg "Eine alte Leiste verschwindet jetzt, und Hyprland lädt die neuen Tasten. Das Terminal bleibt offen – bitte nicht schließen. Am Ende neu starten." \
  "An old bar disappears now and Hyprland loads the new keys. The terminal stays open – please do not close it. Restart at the end."
# Die frühere Oberfläche ganz entfernen: Pakete samt allem, was nur sie brauchte, ihre Dateien und
# ihr Aussehen. Programme und Lebenswichtiges bleiben. Die Liste stand im Plan; pacman zeigt sie noch einmal.
altlasten entferne --ja ||
  fehler "Die alte Oberfläche ließ sich nicht ganz entfernen (Meldung oben)." "The old desktop could not be removed completely (message above)."
wiederhole sudo pacman -S --needed --noconfirm quickshell ${TAUSCH[@]+"${TAUSCH[@]}"} ||
  fehler "quickshell ließ sich nicht installieren." "quickshell could not be installed."
if [ "${#TAUSCH[@]}" -gt 0 ]; then sudo pacman -D --asexplicit "${TAUSCH[@]}" >/dev/null; fi

liste="$(schreib_pfade)"
if [ -n "$liste" ]; then
  (umask 077 && mkdir -p "$ALT")
  while IFS= read -r f; do
    [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ] || continue # lag in einem schon verschobenen Ordner
    mkdir -p "$ALT/$(dirname "$f")"
    mv "$HOME/$f" "$ALT/$f"
    printf '%s\n' "$f" >>"$ALT/liste.txt"
  done <<<"$liste"
  msg "Deine bisherigen Einstellungen liegen in: $ALT" "Your previous settings are in: $ALT"
fi
# Liegt dort schon Orchards Ordner, werden nur dessen zwei Dateien ersetzt: Eigene daneben bleiben.
mkdir -p "$KONF/hypr"
for f in "$probe"/hypr/*.lua; do
  cp "$f" "$KONF/hypr/.${f##*/}.neu"
  mv -f "$KONF/hypr/.${f##*/}.neu" "$KONF/hypr/${f##*/}"
done
# Bilderordner einer frühen Orchard-Fassung bekommt den heutigen Namen.
if [ -d "$HOME/Pictures/Wallpapers/serpantinum" ] && [ ! -e "$HOME/Pictures/Wallpapers/Orchard" ]; then
  mv "$HOME/Pictures/Wallpapers/serpantinum" "$HOME/Pictures/Wallpapers/Orchard"
fi

# --- 5. Dienste und Login ------------------------------------------------------------------
STUFE="5/6"
schritt "5/6 Dienste und Login" "5/6 Services and login"
# NetworkManager nur einschalten, wenn sich sonst niemand um das Netz kümmert.
if ! systemctl is-enabled --quiet NetworkManager.service 2>/dev/null; then
  # Gibt es schon eine Verbindung, kümmert sich jemand anderes darum (iwd, dhcpcd, netctl …).
  if ! systemctl is-active --quiet NetworkManager.service 2>/dev/null && [ -n "$(ip route show default 2>/dev/null)" ]; then
    msg "Hinweis: Dein Netz läuft nicht über NetworkManager. Orchard lässt das so; die WLAN-Liste bleibt dann leer.
Umstellen: sudo systemctl disable --now iwd systemd-networkd dhcpcd; sudo systemctl enable --now NetworkManager
Danach das WLAN-Passwort einmal neu eingeben." \
      "Note: your network does not use NetworkManager. Orchard leaves it that way; the Wi-Fi list stays empty then.
To switch: sudo systemctl disable --now iwd systemd-networkd dhcpcd; sudo systemctl enable --now NetworkManager
Then enter the Wi-Fi password once more."
  else
    sudo systemctl enable --now NetworkManager.service || msg "Hinweis: NetworkManager ließ sich nicht einschalten." "Note: NetworkManager could not be enabled."
  fi
fi
if [ -d "$W/sys/class/bluetooth" ]; then
  sudo systemctl enable --now bluetooth.service 2>/dev/null || msg "Hinweis: Bluetooth ließ sich nicht einschalten." "Note: Bluetooth could not be enabled."
fi
# Das Systemprotokoll (journald) begrenzen: es blendet seine Dateien in den Speicher ein und wächst sonst
# bis zu 4 GB auf der Platte. Sichtbar über sudo, nur diese eine Datei; journald liest sie beim Neustart.
journal_begrenzen() {
  local d="$W/etc/systemd/journald.conf.d" inhalt
  inhalt="$(printf '%s\n' "# Von Orchard (install.sh): Systemprotokoll klein halten." "[Journal]" "SystemMaxUse=100M" "SystemMaxFileSize=16M" "RuntimeMaxUse=32M")"
  [ "$(cat "$d/orchard.conf" 2>/dev/null)" = "$inhalt" ] && return 0
  sudo install -d -m 755 "$d" &&
    printf '%s\n' "$inhalt" | sudo tee "$d/orchard.conf" >/dev/null &&
    sudo systemctl restart systemd-journald.service
}
journal_begrenzen || msg "Hinweis: Das Systemprotokoll ließ sich nicht begrenzen." "Note: the system journal could not be limited."

login_einrichten() {
  local ziel="$W/usr/share/orchard-login" dm
  sudo rm -rf "$ziel.neu" &&
    sudo mkdir -p "$ziel.neu" &&
    sudo cp -R "$REPO/orchard" "$ziel.neu/shell" &&
    sudo cp "$REPO/login/hyprland.lua" "$REPO/login/oberflaeche" "$REPO/login/orchard-login" "$REPO/hypr/belegung.lua" "$ziel.neu/" &&
    sudo chown -R root:root "$ziel.neu" &&
    sudo chmod -R u=rwX,go=rX "$ziel.neu" &&
    sudo chmod 755 "$ziel.neu/oberflaeche" "$ziel.neu/orchard-login" &&
    sudo rm -rf "$ziel" && sudo mv "$ziel.neu" "$ziel" || return 1
  # Hier merkt sich der Login den letzten Benutzer; das Aussehen schreibt die Shell des Nutzers.
  sudo install -d -m 750 -o greeter -g greeter "$W/var/lib/orchard-login" || return 1
  sudo install -d -m 755 "$W/var/lib/orchard-aussehen" || return 1
  sudo install -d -m 755 -o "$(id -un)" "$W/var/lib/orchard-aussehen/orchard" || return 1
  sudo install -d -m 755 "$W/etc/orchard-login" "$W/etc/greetd" || return 1
  if [ -f "$W/etc/greetd/config.toml" ] && ! grep -q orchard-login "$W/etc/greetd/config.toml"; then
    sudo cp -p "$W/etc/greetd/config.toml" "$W/etc/greetd/config.toml.vor-orchard" || return 1
  fi
  printf '%s\n' '# Von Orchard. Notschalter für den einfachen Text-Login: sudo touch /etc/orchard-login/text' \
    '[terminal]' 'vt = 1' '' '[default_session]' 'command = "/usr/share/orchard-login/orchard-login"' 'user = "greeter"' |
    sudo tee "$W/etc/greetd/config.toml" >/dev/null || return 1
  dm="$(anmelder)"
  if [ -n "$dm" ] && [ "$dm" != greetd.service ]; then
    printf '%s\n' "$dm" | sudo tee "$W/etc/orchard-login/vorher" >/dev/null || return 1
    sudo systemctl disable "$dm" || return 1
    if ! sudo systemctl enable greetd.service; then
      sudo systemctl enable "$dm" # nie ganz ohne Login dastehen
      return 1
    fi
  else
    if [ -z "$dm" ]; then echo keiner | sudo tee "$W/etc/orchard-login/vorher" >/dev/null || return 1; fi
    sudo systemctl enable greetd.service || return 1
  fi
  sudo systemctl set-default graphical.target >/dev/null || return 1
  schluesselbund || msg "Hinweis: Der Schlüsselbund wird beim Anmelden nicht entsperrt (PAM ließ sich nicht ergänzen)." \
    "Note: the keyring is not unlocked at login (PAM could not be extended)."
}
# Mit sddm wurde der Schlüsselbund (gespeicherte Anmeldungen von Browsern, VS Code, Discord) beim
# Anmelden entsperrt; greetd macht das nur mit diesen zwei Zeilen. Die Marke davor findet uninstall.sh.
PAM_MARKE="# orchard: schluesselbund"
schluesselbund() {
  local pam="$W/etc/pam.d/greetd" neu
  da gnome-keyring || return 0
  [ -f "$pam" ] || return 0
  if grep -qF "$PAM_MARKE" "$pam"; then return 0; fi
  neu="$(awk -v m="$PAM_MARKE" '
    { z[NR] = $0 }
    $1 == "auth" { la = NR }
    $1 == "session" { ls = NR }
    END {
      for (i = 1; i <= NR; i++) {
        print z[i]
        if (i == la) { print m; print "-auth      optional     pam_gnome_keyring.so" }
        if (i == ls) { print m; print "-session   optional     pam_gnome_keyring.so auto_start" }
      }
    }' "$pam")" || return 1
  printf '%s\n' "$neu" | sudo tee "$pam" >/dev/null
}
login_da=0
if [ "$LOGIN" -eq 1 ]; then
  if login_einrichten; then
    login_da=1
    msg "Der Login-Bildschirm kommt beim nächsten Start." "The login screen appears at the next start."
  else
    msg "Hinweis: Der Login ließ sich nicht einrichten (Meldung oben). Orchard geht trotzdem: in der Text-Konsole anmelden und start-hyprland eingeben." \
      "Note: the login could not be set up (message above). Orchard works anyway: log in on the text console and type start-hyprland."
  fi
fi

# --- 6. Bilder und Programme -----------------------------------------------------------------
STUFE="6/6"
schritt "6/6 Bilder und Programme" "6/6 Wallpapers and apps"
if [ "$BILDER" -eq 1 ]; then
  bash "$REPO/bin/orchard-bilder" ||
    msg "Hinweis: Die Bilder ließen sich nicht laden. Später: orchard-bilder, oder in der Bildauswahl der Knopf zum Laden." \
      "Note: the wallpapers could not be downloaded. Later: orchard-bilder, or use the button in the wallpaper picker."
fi
# Agent für Aufgaben im Assistenten: nur auf Wunsch, mit --ja nur zusammen mit --agent.
if [ "$AGENT" = frage ]; then
  AGENT=0
  if [ "$JA" -eq 0 ] && frage "Agent für Aufgaben im Assistenten laden (11 MB, läuft nur bei Bedarf)? Geht auch später in Einstellungen → Assistent." \
    "Download the agent for tasks in the assistant (11 MB, runs only when needed)? Also possible later in Settings → Assistant."; then AGENT=1; fi
fi
if [ "$AGENT" -eq 1 ]; then
  msg "Agent wird geladen und geprüft …" "Downloading and verifying the agent …"
  python3 "$REPO/bin/orchard-agent" installiere >/dev/null ||
    msg "Hinweis: Der Agent ließ sich nicht laden. Später: Einstellungen → Assistent." "Note: the agent could not be downloaded. Later: Settings → Assistant."
fi
# Beim ersten Mal gleich ein Bild aus der Sammlung nehmen.
if [ ! -e "$KONF/orchard/einstellungen.json" ]; then
  erstes="$({ find "$HOME/Pictures/Wallpapers/Orchard" -type f \( -name '*.jpg' -o -name '*.png' -o -name '*.webp' \) 2>/dev/null || true; } | sort | awk '{ a[NR] = $0 } END { if (NR) print a[int(NR / 2) + 1] }')"
  if [ -n "$erstes" ]; then jq -n --arg d "$erstes" '{ bild: { datei: $d } }' >"$KONF/orchard/einstellungen.json"; fi
  # Der Login zeigt das Bild sonst erst, nachdem Orchard einmal lief. Der Ordner gehört dem Nutzer.
  lb="$W/var/lib/orchard-aussehen/orchard"
  if [ -n "$erstes" ] && [ "$login_da" -eq 1 ] && [ -d "$lb" ] && cp "$erstes" "$lb/bild" 2>/dev/null; then
    chmod 644 "$lb/bild"
    printf '{"bild":{"datei":"/var/lib/orchard-aussehen/orchard/bild"}}\n' >"$lb/einstellungen.json"
  fi
fi
APPS_OPT=()
[ "$JA" -eq 0 ] || APPS_OPT=(--ja)
case "$APPS_ART" in
  liste) ORCHARD_REPO="$REPO" bash "$REPO/bin/orchard-programme" ${APPS_OPT[@]+"${APPS_OPT[@]}"} --apps "$APPS" || true ;;
  menue) ORCHARD_REPO="$REPO" ORCHARD_TTY="$TTY" bash "$REPO/bin/orchard-programme" || true ;;
esac

# Fensterknöpfe für fremde Programme (hyprbars): Bauen dauert 1–3 Minuten; ein Fehler hält nichts auf.
if [ "$(jq -r '.fenster.knoepfeFremd // true' "$KONF/orchard/einstellungen.json" 2>/dev/null || echo true)" != false ] &&
  command -v hyprpm >/dev/null 2>&1 && ! grep -q hyprbars <<<"$(hyprpm list 2>/dev/null)"; then
  "$HOME/.local/bin/orchard-fenster" einrichten ||
    msg "Hinweis: Die Fensterknöpfe für fremde Programme ließen sich nicht einrichten. Später: Einstellungen → Fenster, oder orchard-fenster einrichten" \
      "Note: the window buttons for other apps could not be set up. Later: Settings → Window, or orchard-fenster einrichten"
fi

# Orchards Terminal nutzt zsh. Die Anmelde-Shell (Konsole, Notfall-Login) bleibt, außer du willst es.
shell="$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || true)"
if [ "$JA" -eq 0 ] && [ "${shell##*/}" = fish ] && [ -x "$W/usr/bin/zsh" ] &&
  frage "Deine Anmelde-Shell ist fish. Auf zsh umstellen, wie im Orchard-Terminal? fish bleibt installiert." \
    "Your login shell is fish. Switch to zsh, like in the Orchard terminal? fish stays installed."; then
  chsh -s /usr/bin/zsh || msg "Hinweis: Die Shell ließ sich nicht umstellen. Später: chsh -s /usr/bin/zsh" "Note: the shell could not be changed. Later: chsh -s /usr/bin/zsh"
fi
STUFE=""

echo
bash "$REPO/bin/orchard-pruefen" || true
if [ "$login_da" -eq 1 ] && grep -qx sddm.service "$W/etc/orchard-login/vorher" 2>/dev/null; then
  msg "sddm ist nur abgeschaltet (für den Rückweg). Entfernen, wenn alles passt: sudo pacman -Rns sddm" \
    "sddm is only disabled (for the way back). Remove it once all is well: sudo pacman -Rns sddm"
fi
if [ "$login_da" -eq 1 ]; then
  weiter_de="Nach dem Neustart kommt der Login-Bildschirm und danach Orchard."
  weiter_en="After a restart you get the login screen and then Orchard."
else
  weiter_de="Nach dem Anmelden startet Orchard mit: start-hyprland"
  weiter_en="After logging in, start Orchard with: start-hyprland"
fi
msg "
Fertig. $weiter_de
  Super + Leertaste  Suche        Super + Enter  Terminal
  Super + A          Schnellzugriff   Super + I  Einstellungen
Alles rückgängig machen: bash $REPO/uninstall.sh" "
Done. $weiter_en
  Super + Space  Search           Super + Enter  Terminal
  Super + A      Quick access     Super + I      Settings
To undo everything: bash $REPO/uninstall.sh"
if [ "$JA" -eq 0 ] && frage "Jetzt neu starten?" "Restart now?"; then sudo systemctl reboot; fi
