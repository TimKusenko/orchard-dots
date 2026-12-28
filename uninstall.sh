#!/usr/bin/env bash
# Orchard rückgängig machen. Holt die Einstellungen zurück, die install.sh zur Seite gelegt hat,
# und den vorherigen Login-Manager. Orchards eigene Dateien werden entfernt, deine Einstellungen
# dazu (~/.config/orchard) kommen nach ~/.local/share/orchard-dots-backup/entfernt-<Zeitpunkt>/.
# Pakete, Programme und Bilder bleiben. Braucht keine anderen Dateien aus dem Repo.
# Eine frühere Oberfläche hat install.sh ganz entfernt; sie kommt nicht von selbst zurück
# (die Sicherung ~/.local/share/orchard-dots-backup/config-*.tar.gz enthält ihre Einstellungen).
set -euo pipefail
case "${ORCHARD_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in de*) L=de ;; *) L=en ;; esac
msg() { if [ "$L" = de ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }
fehler() {
  msg "Fehler: $1" "Error: $2" >&2
  exit 1
}
DRY=0 JA=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    --ja | --yes) JA=1 ;;
    -h | --help)
      msg "Aufruf: uninstall.sh [--dry-run] [--ja]" "Usage: uninstall.sh [--dry-run] [--yes]"
      exit 0
      ;;
    *)
      msg "Unbekannte Option: $arg" "Unknown option: $arg" >&2
      exit 64
      ;;
  esac
done
[ "$(id -u)" != 0 ] || fehler "Bitte nicht als root starten." "Please do not run this as root."
W="${ORCHARD_WURZEL:-}"
SICHER="$HOME/.local/share/orchard-dots-backup"
WEG="$SICHER/entfernt-$(date +%Y%m%d-%H%M%S)"
# Die älteste Ablage ist der Stand vor Orchard und geht vor. Wurde die Installation abgebrochen und
# wiederholt, liegt der Rest in der nächsten.
ALT=() PAKETE=""
for d in "$SICHER"/alt-*/; do
  if [ -f "$d/liste.txt" ]; then ALT+=("${d%/}"); fi
  if [ -f "$d/pakete.txt" ]; then PAKETE="$PAKETE $(tr '\n' ' ' <"$d/pakete.txt")"; fi
done
vorher="$(cat "$W/etc/orchard-login/vorher" 2>/dev/null || true)"
# Nur Orchards eigene Hyprland-Einrichtung wegräumen. Brach die Installation vorher ab oder ist die
# alte schon wieder da, gehört der Ordner dem Nutzer.
WEGRAEUMEN=(.config/orchard .config/quickshell/orchard)
hypr=""
if grep -qs '^-- Orchard – Hyprland-Einrichtung' "$HOME/.config/hypr/hyprland.lua"; then
  WEGRAEUMEN+=(.config/hypr)
  hypr=" ~/.config/hypr,"
fi
msg "Entfernt: ~/.config/quickshell/orchard,$hypr ~/.config/orchard, ~/.local/bin/orchard-*, Orchards Login" \
  "Removes: ~/.config/quickshell/orchard,$hypr ~/.config/orchard, ~/.local/bin/orchard-*, Orchard's login"
if [ "${#ALT[@]}" -gt 0 ]; then msg "Holt zurück: ${ALT[*]}" "Restores: ${ALT[*]}"; else msg "Vorherige Einstellungen gab es nicht." "There were no earlier settings."; fi
case "$vorher" in
  "") ;;
  keiner) msg "Login wieder in der Text-Konsole" "Login on the text console again" ;;
  *) msg "Login wieder über: $vorher" "Login through: $vorher" ;;
esac
if [ "$DRY" -eq 1 ]; then
  msg "Probelauf – nichts geändert." "Dry run – nothing changed."
  exit 0
fi
if [ "$JA" -eq 0 ]; then
  printf '%s' "$(msg "Fortfahren? [j/N] " "Continue? [y/N] ")"
  a=""
  { read -r a <"${ORCHARD_TTY:-/dev/tty}"; } 2>/dev/null || true
  case "$a" in
    j | J | ja | y | Y | yes) ;;
    *)
      msg "Abgebrochen – nichts geändert." "Cancelled – nothing changed."
      exit 0
      ;;
  esac
fi

# Das Passwort zuerst: Scheitert es, ist noch nichts verändert.
if [ -d "$W/usr/share/orchard-login" ] || [ -f "$W/etc/orchard-start/aktiv" ]; then
  sudo -v || fehler "Ohne sudo geht es nicht – nichts geändert." "This needs sudo – nothing changed."
fi
# Dienste der Infrastruktur anhalten, solange der Helfer noch da ist: Er hängt Netzordner sauber aus.
EINHEITEN="$HOME/.config/systemd/user"
if command -v systemctl >/dev/null 2>&1; then
  for e in orchard-waechter.timer orchard-fernzugriff.service orchard-agent.socket orchard-healthbridge.socket orchard-weckwort.service "$EINHEITEN"/default.target.wants/orchard-netzordner@*.service; do
    systemctl --user disable --now "${e##*/}" >/dev/null 2>&1 || true
  done
fi
rm -f "$EINHEITEN"/orchard-*.service "$EINHEITEN"/orchard-*.timer "$EINHEITEN"/orchard-*.socket "$EINHEITEN"/*.wants/orchard-*
rm -rf "$EINHEITEN/orchard-waechter.timer.d" "$EINHEITEN/orchard-healthbridge.socket.d"
if command -v systemctl >/dev/null 2>&1; then systemctl --user daemon-reload >/dev/null 2>&1 || true; fi
(umask 077 && mkdir -p "$WEG/.config/quickshell")
for f in "${WEGRAEUMEN[@]}"; do
  if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then mv "$HOME/$f" "$WEG/$f"; fi
done
# Zuerst die Start-Auswahl: Danach fehlt das Skript, das den Rückweg kennt.
if [ -f "$W/etc/orchard-start/aktiv" ]; then
  bash "$HOME/.local/bin/orchard-startmenue" zurueck --ja ||
    msg "Hinweis: Die Start-Auswahl ließ sich nicht zurückstellen. Siehe docs/startmenue.md." "Note: the boot menu could not be restored. See docs/startmenue.md."
fi
rm -rf "$HOME/.cache/orchard/geschaeft" "$HOME/.cache/orchard/terminal" "$HOME/.local/share/orchard/agent" "$HOME/.local/share/orchard/motoren" "$HOME/.local/share/orchard/weckwort"
if [ -d "$HOME/.local/share/orchard/gespraeche" ]; then
  msg "Gespräche mit dem Assistenten bleiben in ~/.local/share/orchard/gespraeche." "Conversations with the assistant stay in ~/.local/share/orchard/gespraeche."
fi
if [ -e "$HOME/.local/share/orchard/geschaeft.db" ]; then
  msg "Deine Geschäftsdaten bleiben in ~/.local/share/orchard (geschaeft.db und geschaeft/). Rechnungen musst du jahrelang aufbewahren." "Your business data stays in ~/.local/share/orchard (geschaeft.db and geschaeft/). Invoices must be kept for years."
fi
if [ -e "$HOME/.local/share/orchard/cyber" ]; then
  msg "Der Cyber-Container bleibt. Löschen mit: distrobox rm orchard-cyber" "The security lab container stays. To delete it: distrobox rm orchard-cyber"
fi
# Laufende Dienste zuerst beenden: Equalizer (PipeWire-Filter) und Musikdienst.
systemctl --user stop orchard-klang.service >/dev/null 2>&1 || true
if command -v orchard-musik >/dev/null 2>&1; then orchard-musik stopp >/dev/null 2>&1 || true; fi
for f in "$HOME"/.local/share/applications/*.desktop; do
  if [ -f "$f" ] && grep -qx 'X-Orchard=true' "$f"; then rm -f "$f"; fi
done
rm -f "$HOME"/.local/bin/orchard-* "$HOME"/.local/share/applications/orchard-*.desktop "$HOME"/.local/share/icons/hicolor/scalable/apps/orchard-*.svg
for alt in ${ALT[@]+"${ALT[@]}"}; do
  while IFS= read -r f; do
    [ -e "$alt/$f" ] || [ -L "$alt/$f" ] || continue
    if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then
      msg "Hinweis: ~/$f gibt es inzwischen neu; die alte Fassung bleibt in $SICHER." "Note: ~/$f exists again; the old version stays in $SICHER."
      continue
    fi
    mkdir -p "$(dirname "$HOME/$f")"
    cp -PpR "$alt/$f" "$HOME/$f"
  done <"$alt/liste.txt"
done
if [ -d "$W/usr/share/orchard-login" ]; then
  msg "Login zurückstellen (sudo) …" "Restoring the login (sudo) …"
  if [ -n "$vorher" ]; then
    sudo systemctl disable greetd.service
    if [ "$vorher" != keiner ]; then sudo systemctl enable "$vorher" || sudo systemctl enable greetd.service; fi
  fi
  if [ -f "$W/etc/greetd/config.toml.vor-orchard" ]; then sudo mv "$W/etc/greetd/config.toml.vor-orchard" "$W/etc/greetd/config.toml"; fi
  # Die Schlüsselbund-Zeilen im greetd-Login (jeweils hinter Orchards Marke) wieder heraus.
  pam="$W/etc/pam.d/greetd"
  if grep -qs '^# orchard: schluesselbund$' "$pam"; then
    neu="$(awk '$0 == "# orchard: schluesselbund" { weg = 1; next } weg { weg = 0; next } { print }' "$pam")"
    printf '%s\n' "$neu" | sudo tee "$pam" >/dev/null || msg "Hinweis: $pam ließ sich nicht zurückstellen." "Note: $pam could not be restored."
  fi
  sudo rm -rf "$W/usr/share/orchard-login" "$W/var/lib/orchard-login" "$W/var/lib/orchard-aussehen" "$W/etc/orchard-login"
fi
# Die Begrenzung des Systemprotokolls (install.sh) wieder heraus.
if [ -f "$W/etc/systemd/journald.conf.d/orchard.conf" ]; then
  if ! { sudo rm -f "$W/etc/systemd/journald.conf.d/orchard.conf" && sudo systemctl restart systemd-journald.service; }; then
    msg "Hinweis: Die Begrenzung des Systemprotokolls ließ sich nicht entfernen." "Note: the system journal limit could not be removed."
  fi
fi
# Erledigt: Ein späteres Installieren und Entfernen soll nicht wieder bei diesem Stand landen.
for d in "$SICHER"/alt-*/; do
  if [ -d "$d" ]; then mv "$d" "$SICHER/zurueckgeholt-$(basename "$d")"; fi
done
msg "Fertig. Deine Orchard-Einstellungen liegen in $WEG. Bitte neu starten." "Done. Your Orchard settings are in $WEG. Please restart."
helfer=yay
if ! command -v yay >/dev/null 2>&1 && command -v paru >/dev/null 2>&1; then helfer=paru; fi
# Das Meta-Paket der alten Oberfläche gibt es nicht mehr; nennen bringt nichts.
PAKETE="$(tr ' ' '\n' <<<"$PAKETE" | sed -e '/^caelestia-meta$/d' -e '/^$/d' | tr '\n' ' ' | sed 's/ *$//')"
if [ -n "${PAKETE// /}" ]; then
  msg "Diese Pakete hatte Orchard entfernt; für den alten Desktop brauchst du sie wieder:
  $helfer -S --needed $PAKETE" "Orchard had removed these packages; the old desktop needs them again:
  $helfer -S --needed $PAKETE"
fi
if [ -f "$SICHER/alte-oberflaeche-entfernt.txt" ]; then
  msg "Die frühere Oberfläche hatte Orchard ganz entfernt (Liste: $SICHER/alte-oberflaeche-entfernt.txt).
Zurück zu ihr: nach ihrer eigenen Anleitung neu installieren; deine alte ~/.config liegt in $SICHER/config-*.tar.gz." \
    "Orchard had removed the earlier desktop completely (list: $SICHER/alte-oberflaeche-entfernt.txt).
To go back: reinstall it by its own guide; your old ~/.config is in $SICHER/config-*.tar.gz."
fi
