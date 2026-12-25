#!/usr/bin/env bash
# Misst den Speicher von Orchard: Leerlauf, nach dem Öffnen aller Flächen, nach dem Schließen.
# Zeigt, ob Speicher nach dem Schließen wieder frei wird. Läuft im angemeldeten Orchard (Hyprland).
#
#   dev/speicher.sh                 # alle Phasen
#   dev/speicher.sh jetzt           # nur eine Momentaufnahme
#   ORCHARD_QS="qs -p ~/probe/x/orchard" dev/speicher.sh   # andere Shell-Instanz (Test-VM)
#   ORCHARD_MUSIK=~/Musik/lied.mp3 dev/speicher.sh          # „höchstens“: dazu spielt Musik (mpv)
#
# Gemessen wird „benutzt“ aus free -m und je Prozess PSS/RSS aus /proc/<pid>/smaps_rollup
# (PSS teilt gemeinsam genutzte Bibliotheken fair auf; die Summe der PSS ist ehrlicher als die Summe der RSS).
set -uo pipefail

QS=${ORCHARD_QS:-qs -c orchard}
WARTE_AUF=${ORCHARD_WARTE_AUF:-2}   # Sekunden je geöffneter Fläche
WARTE_ZU=${ORCHARD_WARTE_ZU:-45}    # Sekunden nach dem Schließen (Flächen werden nach 30 s freigegeben)
FLAECHEN="suche schnellzugriff bilder ausschalten uebersicht programme randlinks randrechts assistent mitteilungen einstellungen"

# Pfad der Shell-Konfiguration aus dem Aufruf (für die Suche nach dem richtigen qs-Prozess).
shell_pid() {
  local muster
  case "$QS" in
    *" -p "*) muster="qs -p ${QS##* -p }";;
    *) muster="qs -c ${QS##* -c }";;
  esac
  # Nur die Shell selbst, nicht Apps mit eigener .qml-Datei.
  pgrep -xf "$muster" | head -1
}

# kB aus smaps_rollup: $1 = pid, $2 = Rss|Pss
kb() { awk -v f="$2:" '$1 == f { print $2; exit }' "/proc/$1/smaps_rollup" 2>/dev/null || echo 0; }

# Alle Nachfahren eines Prozesses (Helfer, die die Shell gestartet hat).
nachfahren() {
  local k
  # shellcheck disable=SC2013 # children enthält nur Zahlen, durch Leerzeichen getrennt
  for k in $(cat "/proc/$1/task/"*/children 2>/dev/null); do
    echo "$k"
    nachfahren "$k"
  done
}

zeile() { printf '  %-34s %7s %7s\n' "$1" "$2" "$3"; }

aufnahme() {
  local titel=$1 qs p summe=0 n name rss pss
  echo "== $titel"
  free -m | awk 'NR == 2 { printf "  free -m benutzt: %s MB (gesamt %s, verfügbar %s)\n", $3, $2, $7 }'
  zeile "Prozess" "PSS MB" "RSS MB"
  qs=$(shell_pid)
  if [ -n "$qs" ]; then
    pss=$(kb "$qs" Pss); rss=$(kb "$qs" Rss)
    zeile "Orchard-Shell (qs $qs)" $((pss / 1024)) $((rss / 1024))
    n=0; summe=0
    for p in $(nachfahren "$qs"); do
      pss=$(kb "$p" Pss); summe=$((summe + pss)); n=$((n + 1))
      zeile "  └ $(tr '\0' ' ' <"/proc/$p/cmdline" 2>/dev/null | cut -c1-30)" $((pss / 1024)) $(($(kb "$p" Rss) / 1024))
    done
    [ "$n" -gt 0 ] && zeile "  Helfer der Shell ($n)" $((summe / 1024)) ""
  else
    echo "  (keine Orchard-Shell gefunden)"
  fi
  # Die übrigen großen Verbraucher des Systems (eigene Prozesse und Systemdienste, ab 8 MB PSS).
  for p in /proc/[0-9]*; do
    p=${p#/proc/}
    [ "$p" = "$qs" ] && continue
    pss=$(kb "$p" Pss)
    [ "${pss:-0}" -ge 8192 ] || continue
    name=$(tr '\0' ' ' <"/proc/$p/cmdline" 2>/dev/null | cut -c1-34)
    [ -n "$name" ] || name=$(cat "/proc/$p/comm" 2>/dev/null)
    printf '%s\t%s\t%s\n' "$pss" "$name" "$(kb "$p" Rss)"
  done | sort -rn | head -12 | while IFS=$'\t' read -r pss name rss; do zeile "$name" $((pss / 1024)) $((rss / 1024)); done
  echo
}

ipc() { $QS ipc call "$@" >/dev/null 2>&1; }

if [ "${1:-}" = jetzt ]; then
  aufnahme "Momentaufnahme"
  exit 0
fi

aufnahme "Leerlauf"
for f in $FLAECHEN; do
  ipc flaeche oeffne "$f"
  sleep "$WARTE_AUF"
done
aufnahme "Alle Flächen einmal geöffnet (zuletzt: einstellungen)"
ipc flaeche oeffne uebersicht
sleep "$WARTE_AUF"
aufnahme "Dashboard offen"
# Höchstens: alle Flächen waren offen, Dashboard offen, Musik spielt (mpv meldet sich über MPRIS).
if [ -n "${ORCHARD_MUSIK:-}" ] && command -v mpv >/dev/null 2>&1; then
  mpv --no-video --really-quiet --loop "$ORCHARD_MUSIK" >/dev/null 2>&1 &
  musik=$!
  sleep 6
  aufnahme "Höchstens: alle Flächen geöffnet, Dashboard offen, Musik spielt"
  kill "$musik" 2>/dev/null
  wait "$musik" 2>/dev/null
fi
ipc flaeche schliesse
sleep "$WARTE_ZU"
aufnahme "Nach dem Schließen (+${WARTE_ZU} s)"
