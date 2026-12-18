#!/usr/bin/env bash
# Orchard – Notausgang: ~/.config komplett auf einen gesicherten Stand zurück.
#   zuruecksetzen.sh [--dry-run] [--ja] [--neueste | DATEI]
#
# Ohne Angabe gilt der Ursprung: komplett-ursprung-*.tar.gz, der Stand vor der ersten
# Orchard-Installation. --neueste (oder --latest) nimmt die neueste normale
# Vollsicherung komplett-*.tar.gz, DATEI eine bestimmte. Alle liegen in
# ~/.local/share/orchard-dots-backup/ (install.sh legt sie vor jeder Änderung an und
# kopiert auch dieses Skript dorthin). Das Skript braucht keine Repo-Dateien und geht
# auch in der Text-Konsole (Strg+Alt+F3).
#
# Betroffen sind nur ~/.config und ~/.bashrc, ~/.bash_profile, ~/.profile, ~/.zshrc.
# Pakete, ~/.local/share und die Login-Shell bleiben.
#
# Nichts wird gelöscht: Der jetzige Stand wird umbenannt (~/.config →
# ~/.config.vor-zuruecksetzen-<Zeitpunkt>, ebenso die rc-Dateien, soweit sie in der
# Sicherung stehen), dann wird die Sicherung nach ~ entpackt. Scheitert das Entpacken,
# wird das Halbfertige zur Seite gelegt (*.entpacken-fehlgeschlagen-<Zeitpunkt>) und der
# vorherige Stand zurückbenannt. Browserprofile sind nicht in der Sicherung (siehe
# install.sh) und werden vom jetzigen Stand übernommen.
#
# Umgebung (vor allem für Tests):
#   ORCHARD_TEST_ROOT   Ersatz für $HOME
#   ORCHARD_TTY         Woher die Antwort gelesen wird, Standard /dev/tty
set -euo pipefail

DRY=0
JA=0
NEUESTE=0
DATEI=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    --ja) JA=1 ;;
    --neueste | --latest) NEUESTE=1 ;;
    -h | --help)
      echo "Aufruf: zuruecksetzen.sh [--dry-run] [--ja] [--neueste | DATEI]"
      exit 0
      ;;
    -*)
      echo "Unbekannte Option: $arg" >&2
      exit 64
      ;;
    *)
      if [ -n "$DATEI" ]; then
        echo "Bitte nur eine Sicherung angeben." >&2
        exit 64
      fi
      DATEI="$arg"
      ;;
  esac
done
if [ -n "$DATEI" ] && [ "$NEUESTE" -eq 1 ]; then
  echo "Bitte entweder --neueste oder eine Datei angeben, nicht beides." >&2
  exit 64
fi

fehler() {
  echo "Fehler: $*" >&2
  exit 1
}

[ "$(id -u)" != "0" ] || fehler "Bitte nicht als root oder mit sudo starten, sondern als normaler Benutzer."

HOME_DIR="${ORCHARD_TEST_ROOT:-$HOME}"
TTY="${ORCHARD_TTY:-/dev/tty}"
BACKUP_ROOT="$HOME_DIR/.local/share/orchard-dots-backup"
STAMP="$(date +%Y%m%d-%H%M%S)"
# Was eine Vollsicherung enthalten darf (wie in install.sh) …
ERLAUBT=".config .bashrc .bash_profile .profile .zshrc"
# … und was install.sh bewusst auslässt, aber nicht verloren gehen soll.
BROWSER="chromium google-chrome BraveSoftware"

# Vollsicherungen (gleiche Regeln wie in install.sh): Es zählen nur reguläre Dateien
# direkt in $BACKUP_ROOT mit genau dem Namen <art>JJJJMMTT-HHMMSS[-N].tar.gz, art ist
# „komplett-ursprung-“ oder „komplett-“. Alles andere wird übersprungen.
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
# datum_von <name>: „TT.MM.JJJJ HH:MM:SS Uhr“ aus dem Dateinamen, sonst „unbekannt“.
datum_von() {
  local d
  d="$(printf '%s' "$1" | sed -n 's/^komplett-\(ursprung-\)\{0,1\}\([0-9]\{4\}\)\([0-9]\{2\}\)\([0-9]\{2\}\)-\([0-9]\{2\}\)\([0-9]\{2\}\)\([0-9]\{2\}\).*/\4.\3.\2 \5:\6:\7 Uhr/p')"
  echo "${d:-unbekannt}"
}

# --- 1. Sicherung wählen und prüfen ------------------------------------------------
URSPRUNG="$(komplett_liste komplett-ursprung- | tail -n1)"
NORMAL_NEUESTE="$(komplett_liste komplett- | tail -n1)"
HINWEIS=""
if [ -n "$DATEI" ]; then
  [ -f "$DATEI" ] || fehler "Die Sicherung $DATEI gibt es nicht."
  ORDNER="$(cd "$(dirname "$DATEI")" && pwd)" || fehler "Der Ordner von $DATEI ist nicht erreichbar – nichts geändert."
  ARCHIV="$ORDNER/$(basename "$DATEI")"
elif [ "$NEUESTE" -eq 1 ]; then
  [ -n "$NORMAL_NEUESTE" ] || fehler "Keine normale Vollsicherung gefunden (gesucht: $BACKUP_ROOT/komplett-*.tar.gz). Nichts geändert.
Ohne --neueste wird der Ursprung genommen, falls vorhanden."
  ARCHIV="$BACKUP_ROOT/$NORMAL_NEUESTE"
elif [ -n "$URSPRUNG" ]; then
  ARCHIV="$BACKUP_ROOT/$URSPRUNG"
elif [ -n "$NORMAL_NEUESTE" ]; then
  # Ältere Installationen kannten noch keinen Ursprung.
  ARCHIV="$BACKUP_ROOT/$NORMAL_NEUESTE"
  HINWEIS="Kein Ursprung (komplett-ursprung-*) gefunden – nehme die neueste Vollsicherung."
else
  fehler "Keine Vollsicherung gefunden (gesucht: $BACKUP_ROOT/komplett-*.tar.gz).
Sie entsteht bei jeder Installation mit install.sh. Nichts geändert."
fi

liste="$(tar -tzf "$ARCHIV" 2>/dev/null)" ||
  fehler "Die Sicherung $ARCHIV ist beschädigt (tar kann sie nicht lesen) – nichts geändert.
Andere Sicherung wählen: zuruecksetzen.sh --dry-run zeigt alle, dann zuruecksetzen.sh <DATEI>"
[ -n "$liste" ] || fehler "Die Sicherung $ARCHIV ist leer – nichts geändert."

# Jeder Eintrag muss relativ sein, darf kein „..“ enthalten und muss unter einem der
# erlaubten Namen liegen – sonst könnte das Entpacken außerhalb von ~/.config schreiben.
OBEN=""
while IFS= read -r e; do
  e="${e#./}"
  case "$e" in
    /* | .. | ../* | */.. | */../*)
      fehler "Die Sicherung enthält einen unsicheren Eintrag ($e) – abgebrochen, nichts geändert."
      ;;
  esac
  top="${e%%/*}"
  case " $ERLAUBT " in
    *" $top "*) ;;
    *) fehler "Die Sicherung enthält einen unsicheren Eintrag ($e) – abgebrochen, nichts geändert." ;;
  esac
  case " $OBEN " in
    *" $top "*) ;;
    *) OBEN="${OBEN:+$OBEN }$top" ;;
  esac
done <<<"$liste"

# Endungen für den jetzigen Stand und für ein halbfertiges Entpacken; bei
# Namensgleichheit (gleiche Sekunde) hochzählen.
ENDE="-$STAMP"
n=1
while :; do
  frei=1
  for top in $OBEN; do
    for x in ".vor-zuruecksetzen$ENDE" ".entpacken-fehlgeschlagen$ENDE"; do
      if [ -e "$HOME_DIR/$top$x" ] || [ -L "$HOME_DIR/$top$x" ]; then frei=0; fi
    done
  done
  [ "$frei" -eq 0 ] || break
  ENDE="-$STAMP-$n"
  n=$((n + 1))
done
NACH=".vor-zuruecksetzen$ENDE"
HALB=".entpacken-fehlgeschlagen$ENDE"

# --- 2. Plan -------------------------------------------------------------------------
echo "Orchard – Zurücksetzen auf eine Vollsicherung"
echo
echo "Vorhandene Vollsicherungen in $BACKUP_ROOT:"
gefunden=0
while IFS= read -r name; do
  [ -n "$name" ] || continue
  gefunden=1
  art="normal"
  case "$name" in komplett-ursprung-*) art="Ursprung, Stand vor Orchard" ;; esac
  marke=""
  [ "$BACKUP_ROOT/$name" = "$ARCHIV" ] && marke="   <-- wird verwendet"
  echo "  $name  ($art, vom $(datum_von "$name"), $(du -h "$BACKUP_ROOT/$name" | cut -f1))$marke"
done <<<"$(komplett_liste komplett-ursprung-; komplett_liste komplett-)"
[ "$gefunden" -eq 1 ] || echo "  (keine)"
case "$ARCHIV" in
  "$BACKUP_ROOT"/komplett-*) ;;
  *) echo "Verwendet wird: $ARCHIV ($(du -h "$ARCHIV" | cut -f1))" ;;
esac
[ -z "$HINWEIS" ] || echo "Hinweis: $HINWEIS"
echo
echo "Das passiert:"
for top in $OBEN; do
  if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ]; then
    echo "  ~/$top wird umbenannt in ~/$top$NACH (nichts wird gelöscht)"
  fi
done
echo "  Die Sicherung wird nach ~ entpackt ($OBEN)."
case " $OBEN " in
  *" .config "*) echo "  Browserprofile ($BROWSER) sind nicht in der Sicherung; sie werden vom jetzigen Stand übernommen." ;;
  *) echo "  ~/.config ist nicht in dieser Sicherung und bleibt, wie es ist." ;;
esac
echo "  Pakete, ~/.local/share und die Login-Shell bleiben, wie sie sind."
echo

if [ "$DRY" -eq 1 ]; then
  echo "Probelauf – nichts geändert"
  exit 0
fi

# --- 3. Rückfrage --------------------------------------------------------------------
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

# --- 4. Jetzigen Stand umbenennen ------------------------------------------------------
VERSCHOBEN=""
# Benennt den umbenannten Stand zurück, aber nur, wo der Platz frei ist. Sonst steht der
# nötige Befehl da. Darf nie abbrechen (set -e): alle Fehler werden hier behandelt.
ZURUECK_OK=1
zurueckbenennen() {
  local top
  for top in $VERSCHOBEN; do
    if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ] ||
      ! mv "$HOME_DIR/$top$NACH" "$HOME_DIR/$top" 2>/dev/null; then
      ZURUECK_OK=0
      echo "Achtung: ~/$top ließ sich nicht zurückbenennen. Dein vorheriger Stand liegt sicher in ~/$top$NACH." >&2
      echo "  Von Hand zurückholen (wenn ~/$top nicht mehr da ist): mv ~/$top$NACH ~/$top" >&2
    fi
  done
}
for top in $OBEN; do
  if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ]; then
    if ! mv "$HOME_DIR/$top" "$HOME_DIR/$top$NACH"; then
      zurueckbenennen
      fehler "Umbenennen von ~/$top fehlgeschlagen – nichts geändert."
    fi
    VERSCHOBEN="${VERSCHOBEN:+$VERSCHOBEN }$top"
  fi
done

# --- 5. Entpacken (bei Fehler: Rollback) ----------------------------------------------
echo "Entpacke die Sicherung …"
if ! tar -xzf "$ARCHIV" -C "$HOME_DIR"; then
  # Nichts löschen: Das halb Entpackte wird beschreibbar gemacht (falls darin
  # schreibgeschützte Ordner sind) und zur Seite gelegt, dann kommt der alte Stand zurück.
  for top in $OBEN; do
    if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ]; then
      chmod -R u+w "$HOME_DIR/$top" 2>/dev/null || true
      if mv "$HOME_DIR/$top" "$HOME_DIR/$top$HALB" 2>/dev/null; then
        echo "Halb Entpacktes zur Seite gelegt: ~/$top$HALB (kann gelöscht werden)" >&2
      else
        echo "Achtung: Das halb Entpackte ~/$top ließ sich nicht zur Seite legen." >&2
      fi
    fi
  done
  zurueckbenennen
  if [ "$ZURUECK_OK" -eq 1 ]; then
    fehler "Entpacken fehlgeschlagen. Der vorherige Stand ist zurückgeholt."
  fi
  fehler "Entpacken fehlgeschlagen. Der vorherige Stand ist nicht verloren, aber noch nicht zurück – bitte die mv-Befehle oben ausführen."
fi

# --- 6. Browserprofile vom jetzigen Stand übernehmen ------------------------------------
case " $VERSCHOBEN " in
  *" .config "*)
    for b in $BROWSER; do
      alt="$HOME_DIR/.config$NACH/$b"
      if [ ! -e "$alt" ] && [ ! -L "$alt" ]; then continue; fi
      if [ -e "$HOME_DIR/.config/$b" ] || [ -L "$HOME_DIR/.config/$b" ]; then
        echo "Hinweis: ~/.config/$b kam aus der Sicherung. Dein jetziges Profil ist in ~/.config$NACH/$b geblieben."
      elif mv "$alt" "$HOME_DIR/.config/$b"; then
        echo "Browserprofil übernommen: ~/.config/$b"
      else
        echo "Hinweis: ~/.config/$b ließ sich nicht übernehmen; es liegt weiter in ~/.config$NACH/$b."
      fi
    done
    ;;
esac

# --- 7. Ende ----------------------------------------------------------------------------
echo
case " $VERSCHOBEN " in
  *" .config "*)
    echo "Fertig. Abmelden und neu anmelden (oder neu starten). Der Stand vor dem Zurücksetzen liegt in ~/.config$NACH."
    ;;
  *) echo "Fertig. Abmelden und neu anmelden (oder neu starten)." ;;
esac
for top in $VERSCHOBEN; do
  [ "$top" = ".config" ] || echo "Die alte ~/$top liegt in ~/$top$NACH."
done
echo "Zurückgesetzt ist nur, was in der Sicherung stand ($OBEN). Pakete, ~/.local/share und die Login-Shell bleiben; die Login-Shell zurück auf bash: chsh -s /bin/bash"
