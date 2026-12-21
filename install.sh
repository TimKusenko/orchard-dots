#!/usr/bin/env bash
# Orchard – Installation mit einem Befehl:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
#
# Läuft per curl (dann wird das Repo nach ~/.local/share/orchard-dots geladen und das Skript
# von dort neu gestartet) oder direkt aus einem Checkout. Ein zweiter Lauf aktualisiert.
#
# Reihenfolge: sichern → Pakete → Dateien bereitlegen → prüfen → umstellen → Login → Bilder.
# Bis „umstellen“ bleibt der bisherige Desktop unverändert. Jeder Schritt lässt sich wiederholen.
# Nichts vom Nutzer wird gelöscht: Ersetzte Einstellungen kommen nach
# ~/.local/share/orchard-dots-backup/alt-<Zeitpunkt>/, uninstall.sh holt sie zurück.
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

DRY=0 JA=0 BILDER=1 LOGIN=1 APPS="" APPS_ART=menue naechstes=""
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
    --apps) naechstes=apps ;;
    --keine-apps | --no-apps) APPS_ART=keine ;;
    -h | --help)
      msg "Aufruf: install.sh [Optionen]

  --dry-run      nur anzeigen, nichts ändern
  --ja           nicht nachfragen
  --ohne-bilder  die Bildersammlung (190 MB) nicht laden
  --ohne-login   den Login-Bildschirm nicht einrichten
  --apps LISTE   diese Programme mitinstallieren, z. B. --apps firefox,chrome
  --keine-apps   keine Programme anbieten" \
        "Usage: install.sh [options]

  --dry-run        only show, change nothing
  --yes            do not ask
  --no-wallpapers  do not download the wallpaper collection (190 MB)
  --no-login       do not set up the login screen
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

# Frühere Desktop-Oberfläche „Caelestia“: Pakete, eigene Dateien (laut ihrer eigenen Liste) und
# Ordner. Programme, die sie mitgebracht hat (Firefox, Thunar, foot …), bleiben.
C_LISTE="$HOME/.local/state/caelestia/dots-state.json"
WEG_PAKETE=()
for p in caelestia-shell caelestia-shell-git caelestia-cli caelestia-cli-git caelestia-meta caelestia-firefox-theme quickshell-git; do
  da "$p" && WEG_PAKETE+=("$p")
done
if [ "${#WEG_PAKETE[@]}" -gt 0 ] || [ -e "$C_LISTE" ]; then
  # Nur das Aussehen von Caelestia, sonst zu nichts gut.
  for p in qtengine darkly-bin papirus-folders; do
    if da "$p" && { [ ! -e "$C_LISTE" ] || grep -q "\"$p\"" "$C_LISTE"; }; then WEG_PAKETE+=("$p"); fi
  done
fi

schreib_pfade() { # alle Pfade (relativ zu ~), die zur Seite gelegt werden
  local f
  if [ -e "$KONF/hypr" ] || [ -L "$KONF/hypr" ]; then
    # Schon Orchards eigener Ordner? Dann wird er nur aktualisiert.
    grep -qs '^-- Orchard – Hyprland-Einrichtung' "$KONF/hypr/hyprland.lua" || echo .config/hypr
  fi
  for f in .config/caelestia .config/quickshell/caelestia .local/state/caelestia .local/share/caelestia .cache/caelestia \
    .config/qtengine .config/btop/themes/caelestia.theme .local/share/orchard-style \
    .local/bin/orchard-apps .local/bin/orchard-shell .local/bin/orchard-style .local/bin/orchard-wallpapers; do
    if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then echo "$f"; fi
  done
  # gtk.css nur, wenn Caelestia sie erzeugt hat (thunar.css daneben ist ihr Zeichen).
  for f in gtk-3.0 gtk-4.0; do
    if [ -e "$KONF/$f/thunar.css" ] && [ -e "$KONF/$f/gtk.css" ]; then printf '.config/%s/gtk.css\n.config/%s/thunar.css\n' "$f" "$f"; fi
  done
  if [ -f "$C_LISTE" ] && command -v jq >/dev/null 2>&1; then
    jq -r '.deployed_files // {} | keys[]' "$C_LISTE" 2>/dev/null | while IFS= read -r f; do
      case "$f" in
        "$KONF/hypr/"* | *$'\n'* | *..*) ;; # hypr/ kommt schon als Ganzes
        "$HOME/"*) if [ -e "$f" ] || [ -L "$f" ]; then echo "${f#"$HOME"/}"; fi ;;
      esac
    done
  fi
  return 0
}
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
zur_seite="$(schreib_pfade)"
if [ -n "$zur_seite" ]; then
  msg "     Zur Seite gelegt (nicht gelöscht) wird:" "     Moved aside (not deleted):"
  printf '%s\n' "$zur_seite" | head -12 | sed 's|^|       ~/|'
  n="$(printf '%s\n' "$zur_seite" | wc -l | tr -d ' ')"
  [ "$n" -le 12 ] || msg "       … und $((n - 12)) weitere" "       … and $((n - 12)) more"
fi
if [ "${#WEG_PAKETE[@]}" -gt 0 ]; then
  msg "     Entfernt werden die Pakete: ${WEG_PAKETE[*]}" "     These packages are removed: ${WEG_PAKETE[*]}"
fi
if [ "$LOGIN" -eq 1 ]; then
  dm="$(anmelder)"
  if [ "$dm" = greetd.service ]; then dm=""; fi
  msg "  4. Login-Bildschirm beim Start (greetd)${dm:+, statt $dm}" "  4. Login screen at startup (greetd)${dm:+, instead of $dm}"
fi
[ "$BILDER" -eq 0 ] || msg "  5. Bildersammlung, 190 MB" "  5. Wallpaper collection, 190 MB"
msg "Deine Programme, Dateien, Browserdaten und WLAN-Netze bleiben." "Your apps, files, browser data and Wi-Fi networks stay."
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

# --- 1. Sicherung ------------------------------------------------------------------------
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
schritt "2/6 Pakete (sudo fragt nach deinem Passwort)" "2/6 Packages (sudo asks for your password)"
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
# quickshell und quickshell-git schließen sich aus. Solange die alte Oberfläche noch gebraucht
# wird, wird das neue Paket nur geladen; getauscht wird erst beim Umstellen.
JETZT=()
for p in "${PAKETE[@]}"; do
  if [ "$p" = quickshell ] && da quickshell-git; then continue; fi
  JETZT+=("$p")
done
# Ganz aktualisieren: Arch unterstützt keine halben Updates, und die Shell braucht das passende Qt.
wiederhole sudo pacman -Syu --needed ${OHNE_FRAGE[@]+"${OHNE_FRAGE[@]}"} "${JETZT[@]}" ||
  fehler "Die Pakete ließen sich nicht installieren. Am Desktop wurde noch nichts geändert. Meldung von pacman oben lesen, dann den Befehl noch einmal starten." \
    "The packages could not be installed. The desktop has not been changed yet. Read pacman's message above, then run the command again."
if da quickshell-git; then
  wiederhole sudo pacman -Sw --noconfirm quickshell || fehler "quickshell ließ sich nicht laden." "quickshell could not be downloaded."
fi
# Was Orchard braucht, darf beim Aufräumen nicht als „nicht mehr nötig“ verschwinden.
sudo pacman -D --asexplicit "${JETZT[@]}" >/dev/null
# Ebenso die Login-Shell (etwa fish): Ohne sie könnte man sich nicht mehr anmelden.
shell="$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || true)"
if [ -n "$shell" ] && p="$(pacman -Qqo "$shell" 2>/dev/null)"; then sudo pacman -D --asexplicit "$p" >/dev/null || true; fi

# --- 3. Dateien bereitlegen und prüfen -----------------------------------------------------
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
trap 'rm -rf "$probe"' EXIT
mkdir -p "$probe/hypr"
cp "$REPO"/hypr/*.lua "$probe/hypr/"
if ! pruefung="$(XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$probe}" Hyprland --verify-config --config "$probe/hypr/hyprland.lua" 2>&1)"; then
  printf '%s\n' "$pruefung" | tail -15 >&2
  fehler "Hyprland nimmt die neue Einrichtung nicht an. Dein bisheriger Desktop ist unverändert. Bitte die Meldung oben auf GitHub melden." \
    "Hyprland does not accept the new setup. Your current desktop is unchanged. Please report the message above on GitHub."
fi
msg "Geprüft und bereit." "Checked and ready."

# --- 4. Umstellen ------------------------------------------------------------------------
schritt "4/6 Umstellen" "4/6 Switching over"
if [ "${#WEG_PAKETE[@]}" -gt 0 ]; then
  # Läuft die alte Oberfläche noch, startet sie sonst beim nächsten Klick ins Leere.
  if command -v caelestia >/dev/null 2>&1; then caelestia shell -k >/dev/null 2>&1 || true; fi
  # Nur diese Pakete: Was sie mitgebracht haben (Programme, fish …), bleibt.
  sudo pacman -R --noconfirm "${WEG_PAKETE[@]}" ||
    fehler "Die alten Pakete ließen sich nicht entfernen (Meldung oben). Deine Einstellungen sind unverändert." \
      "The old packages could not be removed (message above). Your settings are unchanged."
fi
if [ "${#WEG_PAKETE[@]}" -gt 0 ]; then
  (umask 077 && mkdir -p "$ALT")
  printf '%s\n' "${WEG_PAKETE[@]}" >"$ALT/pakete.txt"
fi
sudo pacman -S --needed --noconfirm quickshell || fehler "quickshell ließ sich nicht installieren. Bitte den Befehl noch einmal starten." \
  "quickshell could not be installed. Please run the command again."

liste="$(schreib_pfade)"
if [ -n "$liste" ]; then
  (umask 077 && mkdir -p "$ALT")
  while IFS= read -r f; do
    [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ] || continue # lag in einem schon verschobenen Ordner
    mkdir -p "$ALT/$(dirname "$f")"
    mv "$HOME/$f" "$ALT/$f"
    printf '%s\n' "$f" >>"$ALT/liste.txt"
  done <<<"$liste"
  msg "Das Alte liegt in: $ALT" "The old files are in: $ALT"
  # Leere Ordner, die Caelestia hinterlässt.
  for d in fish foot fastfetch btop micro Thunar; do find "$KONF/$d" -depth -type d -empty -delete 2>/dev/null || true; done
fi
# Liegt dort schon Orchards Ordner, werden nur dessen zwei Dateien ersetzt: Eigene daneben bleiben.
mkdir -p "$KONF/hypr"
for f in "$probe"/hypr/*.lua; do
  cp "$f" "$KONF/hypr/.${f##*/}.neu"
  mv -f "$KONF/hypr/.${f##*/}.neu" "$KONF/hypr/${f##*/}"
done
if [ -d "$HOME/Pictures/Wallpapers/serpantinum" ] && [ ! -e "$HOME/Pictures/Wallpapers/Orchard" ]; then
  mv "$HOME/Pictures/Wallpapers/serpantinum" "$HOME/Pictures/Wallpapers/Orchard"
fi

# --- 5. Dienste und Login ------------------------------------------------------------------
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
schritt "6/6 Bilder und Programme" "6/6 Wallpapers and apps"
if [ "$BILDER" -eq 1 ]; then
  bash "$REPO/bin/orchard-bilder" ||
    msg "Hinweis: Die Bilder ließen sich nicht laden. Später: orchard-bilder, oder in der Bildauswahl der Knopf zum Laden." \
      "Note: the wallpapers could not be downloaded. Later: orchard-bilder, or use the button in the wallpaper picker."
fi
# Beim ersten Mal gleich ein Bild aus der Sammlung nehmen.
if [ ! -e "$KONF/orchard/einstellungen.json" ]; then
  erstes="$({ find "$HOME/Pictures/Wallpapers/Orchard" -type f \( -name '*.jpg' -o -name '*.png' -o -name '*.webp' \) 2>/dev/null || true; } | sort | awk '{ a[NR] = $0 } END { if (NR) print a[int(NR / 2) + 1] }')"
  if [ -n "$erstes" ]; then jq -n --arg d "$erstes" '{ bild: { datei: $d } }' >"$KONF/orchard/einstellungen.json"; fi
fi
APPS_OPT=()
[ "$JA" -eq 0 ] || APPS_OPT=(--ja)
case "$APPS_ART" in
  liste) ORCHARD_REPO="$REPO" bash "$REPO/bin/orchard-programme" ${APPS_OPT[@]+"${APPS_OPT[@]}"} --apps "$APPS" || true ;;
  menue) ORCHARD_REPO="$REPO" ORCHARD_TTY="$TTY" bash "$REPO/bin/orchard-programme" || true ;;
esac

echo
bash "$REPO/bin/orchard-pruefen" || true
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
