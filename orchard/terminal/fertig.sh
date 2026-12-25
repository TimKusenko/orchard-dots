#!/bin/sh
# fertig.sh <rückgabewert> <befehl> – Mitteilung, wenn ein langer Befehl fertig ist und das Terminal nicht vorne war.
# kitty ruft das über notify_on_cmd_finish auf. Ein Klick auf „Zeigen“ holt das Terminal-Fenster nach vorne.
status="$1"
shift
befehl="$(printf %s "$*" | tr -d '\000-\037\177' | cut -c 1-160)"
kitty_pid="$PPID"
sprache=de
werte="${XDG_CONFIG_HOME:-$HOME/.config}/orchard/terminal/werte"
if [ -r "$werte" ]; then
  while IFS='=' read -r k v; do [ "$k" = sprache ] && sprache="$v"; done <"$werte"
fi
t() { if [ "$sprache" = en ]; then printf %s "$2"; else printf %s "$1"; fi; }
command -v notify-send >/dev/null 2>&1 || exit 0
case "$status" in
  0 | '') titel="$(t 'Befehl fertig' 'Command finished')" ;;
  130) titel="$(t 'Befehl abgebrochen' 'Command cancelled')" ;;
  *) titel="$(t "Befehl fehlgeschlagen (Code $status)" "Command failed (code $status)")" ;;
esac
# Wartet auf einen Klick, höchstens eine Viertelstunde, damit nichts liegen bleibt.
warte=
command -v timeout >/dev/null 2>&1 && warte="timeout 900"
# shellcheck disable=SC2086 # leer oder zwei Wörter
wahl="$($warte notify-send -a "$(t Terminal Terminal)" -i orchard-terminal -A "zeigen=$(t Zeigen Show)" -- "$titel" "$befehl" 2>/dev/null)"
if [ "$wahl" = zeigen ] && command -v hyprctl >/dev/null 2>&1; then
  # Hyprland mit Lua-Einrichtung, sonst die alte Schreibweise.
  hyprctl dispatch "hl.dsp.focus({ window = \"pid:$kitty_pid\" })" >/dev/null 2>&1 ||
    hyprctl dispatch focuswindow "pid:$kitty_pid" >/dev/null 2>&1
fi
exit 0
