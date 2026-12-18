#!/usr/bin/env bash
# Orchard – Notausgang: ~/.config komplett auf den Stand vor der Installation zurück.
#   zuruecksetzen.sh [--dry-run] [--ja] [DATEI]
#
# DATEI ist eine bestimmte Vollsicherung; ohne Angabe gilt die neueste
# ~/.local/share/orchard-dots-backup/komplett-*.tar.gz (die legt install.sh vor jeder
# Änderung an). Geht auch in der Text-Konsole (Strg+Alt+F3).
#
# Nichts wird gelöscht: Der jetzige Stand wird umbenannt (~/.config →
# ~/.config.vor-zuruecksetzen-<Zeitpunkt>, ebenso ~/.bashrc usw., soweit sie in der
# Sicherung stehen), dann wird die Sicherung nach ~ entpackt. Scheitert das Entpacken,
# wird der umbenannte Stand zurückgeholt. Browserprofile sind nicht in der Sicherung
# (siehe install.sh) und werden vom jetzigen Stand übernommen.
#
# Umgebung (vor allem für Tests):
#   ORCHARD_TEST_ROOT   Ersatz für $HOME
#   ORCHARD_TTY         Woher die Antwort gelesen wird, Standard /dev/tty
set -euo pipefail

DRY=0
JA=0
DATEI=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    --ja) JA=1 ;;
    -h | --help)
      echo "Aufruf: zuruecksetzen.sh [--dry-run] [--ja] [DATEI]"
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

# --- 1. Sicherung wählen und prüfen ------------------------------------------------
if [ -n "$DATEI" ]; then
  [ -f "$DATEI" ] || fehler "Die Sicherung $DATEI gibt es nicht."
  ARCHIV="$(cd "$(dirname "$DATEI")" && pwd)/$(basename "$DATEI")"
else
  # Sortiert ohne „.tar.gz“, damit komplett-<STAMP>-1 (gleiche Sekunde, später) nach
  # komplett-<STAMP> kommt – genauso wie beim Aufräumen in install.sh.
  neueste="$(
    for f in "$BACKUP_ROOT"/komplett-*.tar.gz; do
      if [ -f "$f" ]; then echo "${f%.tar.gz}"; fi
    done | sort | tail -n1
  )"
  [ -n "$neueste" ] || fehler "Keine Vollsicherung gefunden (gesucht: $BACKUP_ROOT/komplett-*.tar.gz).
Sie entsteht bei jeder Installation mit install.sh. Nichts geändert."
  ARCHIV="$neueste.tar.gz"
fi

liste="$(tar -tzf "$ARCHIV" 2>/dev/null)" ||
  fehler "Die Sicherung $ARCHIV ist beschädigt (tar kann sie nicht lesen) – nichts geändert.
Ältere Sicherungen: ls $BACKUP_ROOT/  (dann: zuruecksetzen.sh <DATEI>)"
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

# Endung für den jetzigen Stand; bei Namensgleichheit (gleiche Sekunde) hochzählen.
NACH=".vor-zuruecksetzen-$STAMP"
n=1
while :; do
  frei=1
  for top in $OBEN; do
    if [ -e "$HOME_DIR/$top$NACH" ] || [ -L "$HOME_DIR/$top$NACH" ]; then frei=0; fi
  done
  [ "$frei" -eq 0 ] || break
  NACH=".vor-zuruecksetzen-$STAMP-$n"
  n=$((n + 1))
done

# --- 2. Plan -------------------------------------------------------------------------
name="$(basename "$ARCHIV")"
datum="$(echo "$name" | sed -n 's/^komplett-\([0-9]\{4\}\)\([0-9]\{2\}\)\([0-9]\{2\}\)-\([0-9]\{2\}\)\([0-9]\{2\}\)\([0-9]\{2\}\).*/\3.\2.\1 \4:\5:\6 Uhr/p')"
[ -n "$datum" ] || datum="unbekannt"
echo "Orchard – Zurücksetzen auf eine Vollsicherung"
echo
echo "Sicherung: $ARCHIV"
echo "  vom $datum, $(du -h "$ARCHIV" | cut -f1)"
echo
echo "Das passiert:"
for top in $OBEN; do
  if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ]; then
    echo "  ~/$top wird umbenannt in ~/$top$NACH (nichts wird gelöscht)"
  fi
done
echo "  Die Sicherung wird nach ~ entpackt ($OBEN)."
echo "  Browserprofile ($BROWSER) sind nicht in der Sicherung; sie werden vom jetzigen Stand übernommen."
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
zurueckbenennen() {
  local top ok=1
  for top in $VERSCHOBEN; do
    mv "$HOME_DIR/$top$NACH" "$HOME_DIR/$top" || ok=0
  done
  [ "$ok" -eq 1 ] || echo "Achtung: Nicht alles ließ sich zurückbenennen. Der vorherige Stand liegt in ~/*$NACH." >&2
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
  # Alles unter diesen Namen stammt jetzt aus dem (teilweisen) Entpacken: Der vorherige
  # Stand ist umbenannt, und die Sicherung selbst bleibt unverändert liegen.
  for top in $OBEN; do rm -rf "${HOME_DIR:?}/$top"; done
  zurueckbenennen
  fehler "Entpacken fehlgeschlagen. Der vorherige Stand ist zurückgeholt – nichts geändert."
fi

# --- 6. Browserprofile vom jetzigen Stand übernehmen ------------------------------------
case " $VERSCHOBEN " in
  *" .config "*)
    for b in $BROWSER; do
      alt="$HOME_DIR/.config$NACH/$b"
      if { [ -e "$alt" ] || [ -L "$alt" ]; } && [ ! -e "$HOME_DIR/.config/$b" ]; then
        mkdir -p "$HOME_DIR/.config"
        if mv "$alt" "$HOME_DIR/.config/$b"; then
          echo "Browserprofil übernommen: ~/.config/$b"
        else
          echo "Hinweis: ~/.config/$b ließ sich nicht übernehmen; es liegt weiter in ~/.config$NACH/$b."
        fi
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
