#!/usr/bin/env bash
# Prüft install.sh und uninstall.sh mit falschem pacman, sudo, systemctl und Hyprland.
# shellcheck disable=SC2016,SC2012,SC2088 # Tilde ist erwarteter Text; die Stubs sollen $-Namen erst selbst auflösen
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
S="$T/stubs"
mkdir -p "$S"
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" >"$S/$1" && chmod +x "$S/$1"; }
# $DB ist die Liste der installierten Pakete, $LOG alle Aufrufe. KAPUTT=<muster> lässt einen Aufruf scheitern.
stub sudo 'if [ "$1" = -v ]; then echo "sudo -v" >>"$LOG"; [ "${KAPUTT:-}" != "sudo -v" ]; exit; fi; exec "$@"'
stub chown 'exit 0'
stub install 'a=(); while [ $# -gt 0 ]; do case "$1" in -o | -g | -m) shift ;; -d) ;; *) a+=("$1") ;; esac; shift; done; mkdir -p "${a[@]}"'
cp "$ROOT/tests/attrappe_pacman.sh" "$S/pacman"
stub systemctl '
echo "systemctl $*" >>"$LOG"
v="$ORCHARD_WURZEL/etc/systemd/system/display-manager.service"
case "$1 $2" in
  "enable greetd.service" | "enable sddm.service") mkdir -p "${v%/*}"; ln -sfn "/usr/lib/systemd/system/$2" "$v" ;;
  "disable greetd.service" | "disable sddm.service") rm -f "$v" ;;
  "is-enabled --quiet" | "is-active --quiet") exit 1 ;;
esac'
stub getent 'echo "x:x:1:1::/h:/usr/bin/fish"'
stub ip 'exit 0'
stub Hyprland 'echo "Hyprland $*" >>"$LOG"; [ "${HYPR_OK:-1}" = 1 ]'
stub caelestia 'echo "caelestia $*" >>"$LOG"'

neu() { # neu <name>: frischer Rechner
  H="$T/$1/home" W="$T/$1/wurzel" DB="$T/$1/db" LOG="$T/$1/log"
  mkdir -p "$H/.config" "$W/etc"
  : >"$W/etc/arch-release"
  : >"$DB"
  : >"$LOG"
  rm -f "$DB".*
  export DB LOG
}
alt() { # Rechner mit dem alten Desktop, wie ihn dessen Installer hinterlässt
  printf '%s\n' caelestia-shell caelestia-cli quickshell-git qtengine ttf-material-symbols-variable-git firefox foot gnome-keyring >>"$DB"
  mkdir -p "$H/.config/hypr" "$H/.config/caelestia" "$W/etc/pam.d" "$H/.config/foot" "$H/.config/quickshell/caelestia" "$H/.local/state/caelestia" "$H/.mozilla/firefox/x.default" "$H/.local/bin" "$H/.config/gtk-3.0"
  echo alt >"$H/.config/hypr/hyprland.lua"
  printf '%s\n' '#%PAM-1.0' 'auth       required     pam_securetty.so' 'auth       include      system-local-login' \
    'account    include      system-local-login' 'session    include      system-local-login' >"$W/etc/pam.d/greetd"
  echo c >"$H/.config/caelestia/shell.json"
  echo f >"$H/.config/foot/foot.ini"
  echo mein >"$H/.config/foot/eigenes.ini"
  echo g >"$H/.config/gtk-3.0/gtk.css"
  echo t >"$H/.config/gtk-3.0/thunar.css"
  echo u >"$H/.mozilla/firefox/x.default/user.js"
  echo passwoerter >"$H/.mozilla/firefox/x.default/logins.json"
  echo x >"$H/.local/bin/orchard-style"
  printf '{"packages":{"qtengine":"qtengine","firefox":"firefox"},"deployed_files":{"%s":"foot/foot.ini","%s":"firefox/user.js","%s":"hypr/hyprland.lua","/etc/passwd":"x"}}' \
    "$H/.config/foot/foot.ini" "$H/.mozilla/firefox/x.default/user.js" "$H/.config/hypr/hyprland.lua" >"$H/.local/state/caelestia/dots-state.json"
  mkdir -p "$W/etc/systemd/system" "$W/etc/greetd"
  ln -s /usr/lib/systemd/system/sddm.service "$W/etc/systemd/system/display-manager.service"
  echo original >"$W/etc/greetd/config.toml"
}
lauf() { # lauf <skript> [optionen] → AUS, RC
  local s="$1"
  shift
  RC=0
  AUS="$(HOME="$H" ORCHARD_WURZEL="$W" ORCHARD_PAUSE=0 XDG_CONFIG_HOME="" XDG_RUNTIME_DIR="$T" PATH="$S:$PATH" ORCHARD_TTY="${TTYDATEI:-/nichts}" bash "$ROOT/$s" "$@" 2>&1 </dev/null)" || RC=$?
}
hat() { case "$AUS" in *"$1"*) echo ja ;; *) echo nein ;; esac; }
dm() { basename "$(readlink "$W/etc/systemd/system/display-manager.service")"; }

# --- Leeres Arch ---
neu leer
lauf install.sh --dry-run
assert_eq "Probelauf geht" 0 "$RC"
assert_eq "Probelauf ändert nichts" "" "$(find "$H" -type f)"
lauf install.sh --ohne-bilder
assert_eq "ohne Terminal: Abbruch statt Überraschung" "1 nein" "$RC $(hat 'Sicherung')"
mkdir -p "$H/Pictures/Wallpapers/Orchard"
echo bild >"$H/Pictures/Wallpapers/Orchard/a.jpg"
lauf install.sh --ja --ohne-bilder
assert_eq "leeres Arch: fertig" 0 "$RC"
assert_eq "Login zeigt gleich das erste Bild" bild "$(cat "$W/var/lib/orchard-aussehen/orchard/bild" 2>/dev/null)"
assert_eq "sudo fragt einmal am Anfang" 1 "$(grep -c '^sudo -v' "$LOG" 2>/dev/null || true)"
[ "$RC" -eq 0 ] || printf '%s\n' "$AUS" | tail -20
assert_file "$H/.config/quickshell/orchard/shell.qml"
assert_file "$H/.config/hypr/hyprland.lua"
assert_file "$H/.config/hypr/belegung.lua"
assert_file "$H/.config/orchard/eigene.lua"
assert_file "$H/.local/bin/orchard-start"
assert_file "$H/.local/share/applications/orchard-dateien.desktop"
assert_file "$H/.local/share/icons/hicolor/scalable/apps/orchard-dateien.svg"
assert_file "$W/usr/share/orchard-login/shell/login.qml"
assert_file "$W/usr/share/orchard-login/belegung.lua"
assert_eq "Login ist greetd" greetd.service "$(dm)"
assert_eq "nichts zur Seite gelegt" "" "$(ls -d "$H"/.local/share/orchard-dots-backup/alt-* 2>/dev/null)"
assert_eq "Arch wird ganz aktualisiert" 1 "$(grep -c '^pacman -Syu ' "$LOG")"
assert_eq "Prüfung am Ende ist grün" "nein" "$(hat '✗')"

# --- Zweiter Lauf: eigene Anweisungen und Einstellungen bleiben ---
echo "-- meins" >"$H/.config/orchard/eigene.lua"
echo '{"leiste":{"an":false}}' >"$H/.config/orchard/einstellungen.json"
echo alt >"$H/.config/quickshell/orchard/verwaist.qml"
lauf install.sh --ja --ohne-bilder
assert_eq "zweiter Lauf: fertig" 0 "$RC"
# Systemprotokoll begrenzt (Speicher, Platte); ein zweiter Lauf startet journald nicht noch einmal neu.
assert_eq "journald begrenzt" "ja" "$(grep -qx 'SystemMaxUse=100M' "$W/etc/systemd/journald.conf.d/orchard.conf" 2>/dev/null && echo ja || echo nein)"
assert_eq "journald nur einmal neu gestartet" 1 "$(grep -c 'systemctl restart systemd-journald.service' "$LOG")"
assert_eq "eigene.lua bleibt" "-- meins" "$(cat "$H/.config/orchard/eigene.lua")"
assert_eq "Einstellungen bleiben" '{"leiste":{"an":false}}' "$(cat "$H/.config/orchard/einstellungen.json")"
assert_not_file "$H/.config/quickshell/orchard/verwaist.qml"
assert_eq "vorheriger Login bleibt gemerkt" keiner "$(cat "$W/etc/orchard-login/vorher")"
assert_file "$H/.config/systemd/user/orchard-waechter.timer"
# Die Start-Auswahl muss zurückgestellt werden, solange ihr Skript noch da ist.
mkdir -p "$W/etc/orchard-start" "$H/.local/share/orchard"
touch "$W/etc/orchard-start/aktiv" "$H/.local/share/orchard/geschaeft.db"
echo 'echo "startmenue $*" >>"$LOG"' >"$H/.local/bin/orchard-startmenue"
lauf uninstall.sh --ja
assert_eq "Start-Auswahl wird zurückgestellt" 1 "$(grep -c '^startmenue zurueck --ja' "$LOG")"
assert_eq "Dienste werden ausgeschaltet" 1 "$(grep -c 'systemctl --user disable --now orchard-waechter.timer' "$LOG")"
assert_eq "keine Dienstdateien übrig" "" "$(find "$H/.config/systemd" -name 'orchard-*')"
assert_file "$H/.local/share/orchard/geschaeft.db"
assert_eq "entfernen geht" 0 "$RC"
assert_not_file "$W/etc/systemd/journald.conf.d/orchard.conf"
assert_not_file "$H/.config/quickshell/orchard"
assert_not_file "$H/.local/bin/orchard-start"
assert_not_file "$W/etc/systemd/system/display-manager.service"

# --- Arch mit dem alten Desktop ---
neu umstieg
alt
lauf install.sh --dry-run
assert_eq "Plan nennt die alte Oberfläche und ihre Dateien" "ja ja" "$(hat 'ganz entfernt') $(hat '~/.config/caelestia')"
lauf install.sh --ja --ohne-bilder
assert_eq "Umstieg: fertig" 0 "$RC"
[ "$RC" -eq 0 ] || printf '%s\n' "$AUS" | tail -20
A="$(echo "$H"/.local/share/orchard-dots-backup/alt-*)"
assert_eq "alte Pakete weg, Programme da" "firefox foot" "$(grep -E '^(caelestia.*|quickshell-git|qtengine|ttf-material-symbols-variable-git|firefox|foot)$' "$DB" | tr '\n' ' ' | sed 's/ $//')"
assert_eq "Symbolschrift: erst geladen, dann getauscht" "0 1" "$(grep '^pacman -Syu' "$LOG" | grep -c ttf-material-symbols-variable) $(grep -cx ttf-material-symbols-variable "$DB")"
assert_eq "Entfernen ohne --noconfirm" "1 0" "$(grep -c '^pacman -Rns ' "$LOG") $(grep -c -- '-R.*--noconfirm' "$LOG")"
assert_eq "Schlüsselbund wird beim Anmelden entsperrt" "2 auth session" \
  "$(grep -c pam_gnome_keyring "$W/etc/pam.d/greetd") $(grep -A1 'orchard: schluesselbund' "$W/etc/pam.d/greetd" | grep -v '^--$' | grep -o '^-[a-z]*' | tr -d - | tr '\n' ' ' | sed 's/ $//')"
assert_eq "Login-Shell geschützt" 1 "$(grep -c 'pacman -D --asexplicit fish$' "$LOG")"
assert_eq "neues quickshell ist da" 1 "$(grep -cx quickshell "$DB")"
# Die alte Oberfläche ist gelöscht, nicht verschoben; ~/.config liegt komplett im Archiv.
for f in .config/caelestia .config/quickshell/caelestia .local/state/caelestia .config/foot/foot.ini .mozilla/firefox/x.default/user.js .config/gtk-3.0/gtk.css; do
  assert_not_file "$H/$f"
  assert_eq "$f ist gelöscht" nein "$([ -e "$A/$f" ] && echo ja || echo nein)"
done
assert_eq "Reste früher Orchard-Fassungen liegen in der Ablage" ja "$([ -e "$A/.local/bin/orchard-style" ] && echo ja || echo nein)"
assert_eq "Orchards Hyprland ist eingerichtet" 1 "$(grep -c '^-- Orchard – Hyprland-Einrichtung' "$H/.config/hypr/hyprland.lua")"
assert_eq "Archiv enthält die alte Einstellung" ja "$(tar -tzf "$H"/.local/share/orchard-dots-backup/config-*.tar.gz | grep -q '.config/caelestia/shell.json' && echo ja || echo nein)"
assert_file "$H/.config/foot/eigenes.ini"
assert_file "$H/.mozilla/firefox/x.default/logins.json"
assert_eq "fremder Pfad aus der Liste wird nie angefasst" "nein" "$(grep -q passwd "$H/.local/share/orchard-dots-backup/alte-oberflaeche-entfernt.txt" && echo ja || echo nein)"
assert_eq "sddm ist abgelöst und gemerkt" "greetd.service sddm.service" "$(dm) $(cat "$W/etc/orchard-login/vorher")"
assert_eq "Sicherung nur für den Nutzer lesbar" "drwx------" "$(ls -ld "$H/.local/share/orchard-dots-backup" | cut -c1-10)"
lauf bin/orchard-pruefen
assert_eq "orchard-pruefen: nach dem Umstieg nichts Altes mehr" nein "$(hat 'alten Oberfläche')"
ln -s "$H/.local/share/caelestia/btop" "$H/.config/btop"
lauf bin/orchard-pruefen
assert_eq "orchard-pruefen: meldet Reste mit dem Weg zum Entfernen" "1 ja" "$RC $(hat 'orchard-altlasten entferne')"
rm "$H/.config/btop"
echo eigen >"$H/.config/hypr/monitore.lua"
lauf install.sh --ja --ohne-bilder
assert_eq "Aktualisieren lässt eigene Dateien in hypr/" eigen "$(cat "$H/.config/hypr/monitore.lua" 2>/dev/null)"
# Als wäre das Verschieben mittendrin abgebrochen: Der Rest liegt in einer zweiten Ablage.
KAPUTT="sudo -v" lauf uninstall.sh --ja
assert_eq "Entfernen ohne Passwort ändert nichts" "1 eigen" "$RC $(cat "$H/.config/hypr/monitore.lua")"
assert_file "$H/.local/bin/orchard-start"
B="$H/.local/share/orchard-dots-backup/alt-99999999-000000"
mkdir -p "$B/.config/foot"
echo f >"$B/.config/foot/foot.ini"
echo .config/foot/foot.ini >"$B/liste.txt"
lauf uninstall.sh --ja
assert_eq "Rückweg: geht" 0 "$RC"
assert_eq "Rückweg: auch die zweite Ablage" f "$(cat "$H/.config/foot/foot.ini" 2>/dev/null)"
assert_eq "Rückweg: sagt, dass die alte Oberfläche ganz entfernt wurde" ja "$(hat "ganz entfernt")"
assert_eq "Rückweg: Schlüsselbund-Zeilen sind wieder heraus" "0 5" "$(grep -c 'pam_gnome_keyring\|orchard' "$W/etc/pam.d/greetd") $(wc -l <"$W/etc/pam.d/greetd" | tr -d ' ')"
assert_eq "Rückweg: Ablagen sind erledigt" 0 "$(find "$H/.local/share/orchard-dots-backup" -maxdepth 1 -name 'alt-*' | wc -l | tr -d ' ')"
assert_eq "Rückweg: eigene Datei in Orchards Hyprland-Ordner bleibt aufgehoben" eigen "$(cat "$H"/.local/share/orchard-dots-backup/entfernt-*/.config/hypr/monitore.lua 2>/dev/null)"
lauf uninstall.sh --ja
assert_eq "Rückweg: noch einmal starten geht" 0 "$RC"
assert_eq "Rückweg: sddm" sddm.service "$(dm)"
assert_eq "Rückweg: greetd-Einstellung" original "$(cat "$W/etc/greetd/config.toml")"

# --- Abbruch an jeder Stelle: Der alte Desktop bleibt, ein neuer Lauf macht weiter ---
n=0
for stelle in "pacman -Syu" "pacman -Sw" "pacman -Rns " "Hyprland"; do
  n=$((n + 1))
  neu "abbruch$n"
  alt
  if [ "$stelle" = Hyprland ]; then
    HYPR_OK=0 lauf install.sh --ja --ohne-bilder
  else
    KAPUTT="$stelle" lauf install.sh --ja --ohne-bilder
  fi
  assert_eq "Abbruch bei $stelle: Fehler gemeldet, Hinweis zum Weitermachen" "1 ja" "$RC $(hat 'einfach denselben Befehl noch einmal starten')"
  assert_eq "Abbruch bei $stelle: alter Desktop unverändert" "alt c sddm.service 1" \
    "$(cat "$H/.config/hypr/hyprland.lua" "$H/.config/caelestia/shell.json" | tr '\n' ' ')$(dm) $(grep -cx caelestia-shell "$DB")"
  if [ "$n" = 1 ]; then
    cp -R "$H" "$H.kopie"
    HOME_ALT="$H" H="$H.kopie"
    lauf uninstall.sh --ja
    assert_eq "Entfernen nach Abbruch lässt den alten Desktop" "0 alt" "$RC $(cat "$H/.config/hypr/hyprland.lua")"
    H="$HOME_ALT"
  fi
  lauf install.sh --ja --ohne-bilder
  assert_eq "nach Abbruch bei $stelle: zweiter Lauf wird fertig" "0 nein" "$RC $(hat '✗')"
done

# --- ly meldet sich nicht als display-manager ---
neu ly
mkdir -p "$W/etc/systemd/system/multi-user.target.wants"
ln -s /usr/lib/systemd/system/ly@.service "$W/etc/systemd/system/multi-user.target.wants/ly@tty1.service"
lauf install.sh --ja --ohne-bilder
assert_eq "ly wird abgelöst und gemerkt" "0 ly@tty1.service 1" "$RC $(cat "$W/etc/orchard-login/vorher") $(grep -c 'systemctl disable ly@tty1.service' "$LOG")"

# --- Ohne Netz bleibt die vorhandene Kopie ---
neu offline
mkdir -p "$H/.local/share/orchard-dots/.git"
echo da >"$H/.local/share/orchard-dots/zeichen"
mkdir -p "$T/einzeln"
cp "$ROOT/install.sh" "$T/einzeln/"
ORCHARD_REPO_URL="$T/gibtsnicht" ROOT="$T/einzeln" lauf install.sh --ja
assert_eq "ohne Netz: Fehler, Kopie noch da" "1 da" "$RC $(cat "$H/.local/share/orchard-dots/zeichen" 2>/dev/null)"

# --- Antwort Nein ---
neu nein
alt
echo n >"$T/antwort"
TTYDATEI="$T/antwort" lauf install.sh --ohne-bilder
assert_eq "Nein ändert nichts" "0 alt nein" "$RC $(cat "$H/.config/hypr/hyprland.lua") $([ -e "$H/.local/share/orchard-dots-backup" ] && echo ja || echo nein)"
finish
