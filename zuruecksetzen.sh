#!/usr/bin/env bash
# Orchard – Notausgang: ~/.config komplett auf einen gesicherten Stand zurück.
#   zuruecksetzen.sh [--dry-run] [--ja] [--neueste | DATEI]   (--ja: auch --yes)
#
# Ohne Angabe gilt der Ursprung: komplett-ursprung-*.tar.gz, der Stand vor der ersten
# Orchard-Installation. --neueste (oder --latest) nimmt die neueste normale
# Vollsicherung komplett-*.tar.gz, DATEI eine bestimmte. Alle liegen in
# ~/.local/share/orchard-dots-backup/ (install.sh legt sie vor jeder Änderung an und
# kopiert auch dieses Skript dorthin). Das Skript braucht keine Repo-Dateien und geht
# auch in der Text-Konsole (Strg+Alt+F3).
#
# Betroffen sind nur ~/.config und ~/.bashrc, ~/.bash_profile, ~/.profile, ~/.zshrc.
# Pakete, ~/.local/share und die Login-Shell bleiben. Einzige Ausnahme: War ein
# Orchard-Stil aktiv, kommen auch die Farben von davor zurück
# (~/.local/state/caelestia/scheme.json; die jetzige wird umbenannt).
#
# Nichts wird gelöscht: Der jetzige Stand wird umbenannt (~/.config →
# ~/.config.vor-zuruecksetzen-<Zeitpunkt>, ebenso die rc-Dateien, soweit sie in der
# Sicherung stehen), dann wird die Sicherung nach ~ entpackt. Scheitert das Entpacken,
# wird das Halbfertige zur Seite gelegt (*.entpacken-fehlgeschlagen-<Zeitpunkt>) und der
# vorherige Stand zurückbenannt. Browserprofile (auch Firefox in ~/.config/mozilla) sind
# nicht in der Sicherung (siehe install.sh) und werden vom jetzigen Stand übernommen.
# Enthält eine ältere Sicherung doch eines, kommt es zurück; das jetzige Profil bleibt dann
# in ~/.config.vor-zuruecksetzen-<Zeitpunkt>, mit Hinweis.
#
# Umgebung (vor allem für Tests):
#   ORCHARD_LANG        de oder en; sonst entscheidet LC_ALL, LC_MESSAGES, LANG
#   ORCHARD_TEST_ROOT   Ersatz für $HOME
#   ORCHARD_TTY         Woher die Antwort gelesen wird, Standard /dev/tty
set -euo pipefail

# Sprache: ORCHARD_LANG (de|en), sonst LC_ALL, LC_MESSAGES, LANG. msg "deutsch" "english"
case "${ORCHARD_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in de*) L=de ;; *) L=en ;; esac
msg() { if [ "$L" = de ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }

DRY=0
JA=0
NEUESTE=0
DATEI=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    --ja | --yes) JA=1 ;;
    --neueste | --latest) NEUESTE=1 ;;
    -h | --help)
      msg "Aufruf: zuruecksetzen.sh [--dry-run] [--ja] [--neueste | DATEI]

  --dry-run   nur anzeigen, nichts ändern
  --ja        nicht nachfragen (auch --yes)
  --neueste   den Stand vor der letzten Installation nehmen (auch --latest)
  DATEI       diese Sicherung nehmen" \
        "Usage: zuruecksetzen.sh [--dry-run] [--yes] [--latest | FILE]

  --dry-run   only show, change nothing
  --yes       do not ask for confirmation (also --ja)
  --latest    use the state before the last installation (also --neueste)
  FILE        use this backup"
      exit 0
      ;;
    -*)
      msg "Unbekannte Option: $arg" "Unknown option: $arg" >&2
      exit 64
      ;;
    *)
      if [ -n "$DATEI" ]; then
        msg "Bitte nur eine Sicherung angeben." "Please give only one backup." >&2
        exit 64
      fi
      DATEI="$arg"
      ;;
  esac
done
if [ -n "$DATEI" ] && [ "$NEUESTE" -eq 1 ]; then
  msg "Bitte entweder --neueste oder eine Datei angeben, nicht beides." "Please give either --latest or a file, not both." >&2
  exit 64
fi

fehler() { # fehler "deutsch" "english"
  msg "Fehler: $1" "Error: $2" >&2
  exit 1
}

[ "$(id -u)" != "0" ] || fehler "Bitte nicht als root oder mit sudo starten, sondern als normaler Benutzer." \
  "Please do not run this as root or with sudo, but as a normal user."

HOME_DIR="${ORCHARD_TEST_ROOT:-$HOME}"
TTY="${ORCHARD_TTY:-/dev/tty}"
BACKUP_ROOT="$HOME_DIR/.local/share/orchard-dots-backup"
STAMP="$(date +%Y%m%d-%H%M%S)"
# Was eine Vollsicherung enthalten darf (wie in install.sh) …
ERLAUBT=".config .bashrc .bash_profile .profile .zshrc"
# … und was install.sh bewusst auslässt, aber nicht verloren gehen soll.
BROWSER="chromium google-chrome BraveSoftware mozilla"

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
# datum_von <name>: „TT.MM.JJJJ HH:MM:SS Uhr“ (englisch „JJJJ-MM-TT HH:MM:SS“) aus dem
# Dateinamen, sonst „unbekannt“.
datum_von() {
  local d form
  form="$(msg '\4.\3.\2 \5:\6:\7 Uhr' '\2-\3-\4 \5:\6:\7')"
  d="$(printf '%s' "$1" | sed -n 's/^komplett-\(ursprung-\)\{0,1\}\([0-9]\{4\}\)\([0-9]\{2\}\)\([0-9]\{2\}\)-\([0-9]\{2\}\)\([0-9]\{2\}\)\([0-9]\{2\}\).*/'"$form"'/p')"
  if [ -n "$d" ]; then printf '%s\n' "$d"; else msg "unbekannt" "unknown"; fi
}

# --- 1. Sicherung wählen und prüfen ------------------------------------------------
URSPRUNG="$(komplett_liste komplett-ursprung- | tail -n1)"
NORMAL_NEUESTE="$(komplett_liste komplett- | tail -n1)"
HINWEIS=""
HINWEIS_EN=""
if [ -n "$DATEI" ]; then
  [ -f "$DATEI" ] || fehler "Die Sicherung $DATEI gibt es nicht." "The backup $DATEI does not exist."
  ORDNER="$(cd "$(dirname "$DATEI")" && pwd)" || fehler "Der Ordner von $DATEI ist nicht erreichbar – nichts geändert." \
    "The folder of $DATEI is not accessible – nothing changed."
  ARCHIV="$ORDNER/$(basename "$DATEI")"
elif [ "$NEUESTE" -eq 1 ]; then
  [ -n "$NORMAL_NEUESTE" ] || fehler "Keine normale Vollsicherung gefunden (gesucht: $BACKUP_ROOT/komplett-*.tar.gz). Nichts geändert.
Ohne --neueste wird der Ursprung genommen, falls vorhanden." \
    "No regular full backup found (looked for: $BACKUP_ROOT/komplett-*.tar.gz). Nothing changed.
Without --latest the original backup is used, if there is one."
  ARCHIV="$BACKUP_ROOT/$NORMAL_NEUESTE"
elif [ -n "$URSPRUNG" ]; then
  ARCHIV="$BACKUP_ROOT/$URSPRUNG"
elif [ -n "$NORMAL_NEUESTE" ]; then
  # Ältere Installationen kannten noch keinen Ursprung.
  ARCHIV="$BACKUP_ROOT/$NORMAL_NEUESTE"
  HINWEIS="Kein Ursprung (komplett-ursprung-*) gefunden – nehme die neueste Vollsicherung."
  HINWEIS_EN="No original backup (komplett-ursprung-*) found – using the latest full backup."
else
  fehler "Keine Vollsicherung gefunden (gesucht: $BACKUP_ROOT/komplett-*.tar.gz).
Sie entsteht bei jeder Installation mit install.sh. Nichts geändert." \
    "No full backup found (looked for: $BACKUP_ROOT/komplett-*.tar.gz).
install.sh creates one with every installation. Nothing changed."
fi

liste="$(tar -tzf "$ARCHIV" 2>/dev/null)" ||
  fehler "Die Sicherung $ARCHIV ist beschädigt (tar kann sie nicht lesen) – nichts geändert.
Andere Sicherung wählen: zuruecksetzen.sh --dry-run zeigt alle, dann zuruecksetzen.sh <DATEI>" \
    "The backup $ARCHIV is damaged (tar cannot read it) – nothing changed.
To choose another backup: zuruecksetzen.sh --dry-run lists them all, then zuruecksetzen.sh <FILE>"
[ -n "$liste" ] || fehler "Die Sicherung $ARCHIV ist leer – nichts geändert." "The backup $ARCHIV is empty – nothing changed."

# Jeder Eintrag muss relativ sein, darf kein „..“ enthalten und muss unter einem der
# erlaubten Namen liegen – sonst könnte das Entpacken außerhalb von ~/.config schreiben.
OBEN=""
while IFS= read -r e; do
  e="${e#./}"
  case "$e" in
    /* | .. | ../* | */.. | */../*)
      fehler "Die Sicherung enthält einen unsicheren Eintrag ($e) – abgebrochen, nichts geändert." \
        "The backup contains an unsafe entry ($e) – cancelled, nothing changed."
      ;;
  esac
  top="${e%%/*}"
  case " $ERLAUBT " in
    *" $top "*) ;;
    *)
      fehler "Die Sicherung enthält einen unsicheren Eintrag ($e) – abgebrochen, nichts geändert." \
        "The backup contains an unsafe entry ($e) – cancelled, nothing changed."
      ;;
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
msg "Orchard – Zurücksetzen auf eine Vollsicherung" "Orchard – reset to a full backup"
echo
msg "Vorhandene Vollsicherungen in $BACKUP_ROOT:" "Full backups in $BACKUP_ROOT:"
gefunden=0
while IFS= read -r name; do
  [ -n "$name" ] || continue
  gefunden=1
  art="$(msg "normal" "regular")"
  case "$name" in komplett-ursprung-*) art="$(msg "Ursprung, Stand vor Orchard" "original, state before Orchard")" ;; esac
  marke=""
  [ "$BACKUP_ROOT/$name" = "$ARCHIV" ] && marke="   <-- $(msg "wird verwendet" "will be used")"
  echo "  $name  ($art, $(msg "vom" "from") $(datum_von "$name"), $(du -h "$BACKUP_ROOT/$name" | cut -f1))$marke"
done <<<"$(komplett_liste komplett-ursprung-; komplett_liste komplett-)"
[ "$gefunden" -eq 1 ] || msg "  (keine)" "  (none)"
case "$ARCHIV" in
  "$BACKUP_ROOT"/komplett-*) ;;
  *) echo "$(msg "Verwendet wird:" "Will be used:") $ARCHIV ($(du -h "$ARCHIV" | cut -f1))" ;;
esac
[ -z "$HINWEIS" ] || msg "Hinweis: $HINWEIS" "Note: $HINWEIS_EN"
echo
msg "Das passiert:" "What will happen:"
for top in $OBEN; do
  if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ]; then
    msg "  ~/$top wird umbenannt in ~/$top$NACH (nichts wird gelöscht)" "  ~/$top is renamed to ~/$top$NACH (nothing is deleted)"
  fi
done
msg "  Die Sicherung wird nach ~ entpackt ($OBEN)." "  The backup is unpacked to ~ ($OBEN)."
case " $OBEN " in
  *" .config "*)
    ohne=""
    for b in $BROWSER; do
      if grep -qE "^(\./)?\.config/$b(/|\$)" <<<"$liste"; then
        msg "  $b steht in dieser Sicherung und kommt von dort; ein jetziges Profil bleibt in ~/.config$NACH/$b." \
          "  $b is in this backup and comes from there; a current profile stays in ~/.config$NACH/$b."
      else
        ohne="${ohne:+$ohne }$b"
      fi
    done
    [ -z "$ohne" ] || msg "  Browserprofile ($ohne) sind nicht in der Sicherung; sie werden vom jetzigen Stand übernommen." \
      "  Browser profiles ($ohne) are not in the backup; they are kept from the current state."
    ;;
  *) msg "  ~/.config ist nicht in dieser Sicherung und bleibt, wie es ist." "  ~/.config is not in this backup and stays as it is." ;;
esac
# Farben: liegen außerhalb von ~/.config, siehe Schritt 6b (dort gilt dieselbe Bedingung).
MERK="caelestia/.orchard-stil"
ALT="$HOME_DIR/.config/$MERK/vorher/scheme.json"
case " $OBEN " in
  *" .config "*)
    if { [ -e "$ALT" ] || [ -e "$ALT.fehlte" ]; } && ! grep -qF ".config/$MERK/" <<<"$liste"; then
      msg "  Farben wie vor dem Orchard-Stil: ~/.local/state/caelestia/scheme.json und sequences.txt (Terminalfarben) werden umbenannt in …$NACH; das alte scheme.json kommt zurück, falls es eines gab." \
        "  Colours as before the Orchard style: ~/.local/state/caelestia/scheme.json and sequences.txt (terminal colours) are renamed to …$NACH; the old scheme.json comes back if there was one."
    fi
    ;;
esac
msg "  Pakete, ~/.local/share und die Login-Shell bleiben, wie sie sind." "  Packages, ~/.local/share and the login shell stay as they are."
echo

if [ "$DRY" -eq 1 ]; then
  msg "Probelauf – nichts geändert" "Dry run – nothing changed"
  exit 0
fi

# --- 3. Rückfrage --------------------------------------------------------------------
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
      msg "Achtung: ~/$top ließ sich nicht zurückbenennen. Dein vorheriger Stand liegt sicher in ~/$top$NACH." \
        "Warning: ~/$top could not be renamed back. Your previous state is safe in ~/$top$NACH." >&2
      msg "  Von Hand zurückholen (wenn ~/$top nicht mehr da ist): mv ~/$top$NACH ~/$top" \
        "  To get it back by hand (once ~/$top is gone): mv ~/$top$NACH ~/$top" >&2
    fi
  done
}
for top in $OBEN; do
  if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ]; then
    if ! mv "$HOME_DIR/$top" "$HOME_DIR/$top$NACH"; then
      zurueckbenennen
      fehler "Umbenennen von ~/$top fehlgeschlagen – nichts geändert." "Renaming ~/$top failed – nothing changed."
    fi
    VERSCHOBEN="${VERSCHOBEN:+$VERSCHOBEN }$top"
  fi
done

# --- 5. Entpacken (bei Fehler: Rollback) ----------------------------------------------
msg "Entpacke die Sicherung …" "Unpacking the backup …"
if ! tar -xzf "$ARCHIV" -C "$HOME_DIR"; then
  # Nichts löschen: Das halb Entpackte wird beschreibbar gemacht (falls darin
  # schreibgeschützte Ordner sind) und zur Seite gelegt, dann kommt der alte Stand zurück.
  for top in $OBEN; do
    if [ -e "$HOME_DIR/$top" ] || [ -L "$HOME_DIR/$top" ]; then
      chmod -R u+w "$HOME_DIR/$top" 2>/dev/null || true
      if mv "$HOME_DIR/$top" "$HOME_DIR/$top$HALB" 2>/dev/null; then
        msg "Halb Entpacktes zur Seite gelegt: ~/$top$HALB (kann gelöscht werden)" \
          "Partly unpacked files moved aside: ~/$top$HALB (can be deleted)" >&2
      else
        msg "Achtung: Das halb Entpackte ~/$top ließ sich nicht zur Seite legen." \
          "Warning: The partly unpacked ~/$top could not be moved aside." >&2
      fi
    fi
  done
  zurueckbenennen
  if [ "$ZURUECK_OK" -eq 1 ]; then
    fehler "Entpacken fehlgeschlagen. Der vorherige Stand ist zurückgeholt." "Unpacking failed. The previous state has been restored."
  fi
  fehler "Entpacken fehlgeschlagen. Der vorherige Stand ist nicht verloren, aber noch nicht zurück – bitte die mv-Befehle oben ausführen." \
    "Unpacking failed. The previous state is not lost, but not back yet either – please run the mv commands above."
fi

# --- 6. Browserprofile vom jetzigen Stand übernehmen ------------------------------------
case " $VERSCHOBEN " in
  *" .config "*)
    for b in $BROWSER; do
      alt="$HOME_DIR/.config$NACH/$b"
      if [ ! -e "$alt" ] && [ ! -L "$alt" ]; then continue; fi
      if [ -e "$HOME_DIR/.config/$b" ] || [ -L "$HOME_DIR/.config/$b" ]; then
        msg "Hinweis: ~/.config/$b kam aus der Sicherung. Dein jetziges Profil ist in ~/.config$NACH/$b geblieben." \
          "Note: ~/.config/$b came from the backup. Your current profile stayed in ~/.config$NACH/$b."
      elif mv "$alt" "$HOME_DIR/.config/$b"; then
        msg "Browserprofil übernommen: ~/.config/$b" "Browser profile kept: ~/.config/$b"
      else
        msg "Hinweis: ~/.config/$b ließ sich nicht übernehmen; es liegt weiter in ~/.config$NACH/$b." \
          "Note: ~/.config/$b could not be moved over; it is still in ~/.config$NACH/$b."
      fi
    done
    ;;
esac

# --- 6b. Farben vor dem Orchard-Stil -----------------------------------------------------
# orchard-style merkt sie sich in ~/.config/caelestia/.orchard-stil/vorher. War der Stil im
# zurückgeholten Stand noch nicht aktiv, gehören die alten Farben dazu. Scheitert das,
# bleiben nur die Farben – nie abbrechen.
FARBEN="$HOME_DIR/.local/state/caelestia/scheme.json"
ALT="$HOME_DIR/.config$NACH/$MERK/vorher/scheme.json"
if [ ! -e "$HOME_DIR/.config/$MERK" ] && { [ -e "$ALT" ] || [ -e "$ALT.fehlte" ]; }; then
  if { [ ! -e "$FARBEN" ] || mv "$FARBEN" "$FARBEN$NACH"; } &&
    { [ ! -e "$ALT" ] || cp -p "$ALT" "$FARBEN"; }; then
    msg "Farben zurückgeholt; die bisherigen liegen in ~/.local/state/caelestia/scheme.json$NACH." \
      "Colours restored; the previous ones are in ~/.local/state/caelestia/scheme.json$NACH."
    # sequences.txt färbt jedes neue Terminal und gehört noch zum Stil. Neu schreiben kann sie
    # nur die CLI im laufenden Desktop; bis dahin gelten die Farben des Terminals selbst.
    SEQ="$HOME_DIR/.local/state/caelestia/sequences.txt"
    if [ -e "$SEQ" ] && ! mv "$SEQ" "$SEQ$NACH"; then
      msg "Hinweis: ~/.local/state/caelestia/sequences.txt ließ sich nicht umbenennen; neue Terminals behalten die Farben des Stils." \
        "Note: ~/.local/state/caelestia/sequences.txt could not be renamed; new terminals keep the colours of the style."
    fi
    if [ -e "$ALT" ]; then
      case "$(grep -oE '"mode"[[:space:]]*:[[:space:]]*"[a-z]+"' "$ALT" || true)" in *light*) m=light ;; *) m=dark ;; esac
      msg "Die alten Terminalfarben kommen mit diesem Befehl zurück, nach dem Anmelden im Desktop: caelestia scheme set -m $m" \
        "This command brings back the old terminal colours, inside the desktop after logging in: caelestia scheme set -m $m"
    fi
  else
    msg "Hinweis: Die Farben von vor dem Stil ließen sich nicht zurückholen. Andere wählen: caelestia scheme set -n caelestia" \
      "Note: The colours from before the style could not be restored. To choose others: caelestia scheme set -n caelestia"
  fi
fi

# --- 7. Ende ----------------------------------------------------------------------------
echo
case " $VERSCHOBEN " in
  *" .config "*)
    msg "Fertig. Abmelden und neu anmelden (oder neu starten). Der Stand vor dem Zurücksetzen liegt in ~/.config$NACH." \
      "Done. Log out and back in (or reboot). The state before the reset is in ~/.config$NACH."
    ;;
  *) msg "Fertig. Abmelden und neu anmelden (oder neu starten)." "Done. Log out and back in (or reboot)." ;;
esac
for top in $VERSCHOBEN; do
  [ "$top" = ".config" ] || msg "Die alte ~/$top liegt in ~/$top$NACH." "The old ~/$top is in ~/$top$NACH."
done
msg "Zurückgesetzt ist nur, was in der Sicherung stand ($OBEN). Pakete, ~/.local/share und die Login-Shell bleiben; die Login-Shell zurück auf bash: chsh -s /bin/bash" \
  "Only what was in the backup has been reset ($OBEN). Packages, ~/.local/share and the login shell stay; to set the login shell back to bash: chsh -s /bin/bash"
