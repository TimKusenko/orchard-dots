#!/bin/sh
# begruessung.sh klein|info de|en [spalten] – kurzer Gruß neben dem Zeichen, ganz ohne langsame Programme.
art="$1" sprache="$2" spalten="${3:-80}"
hier="$(dirname "$0")"
t() { if [ "$sprache" = en ]; then printf %s "$2"; else printf %s "$1"; fi; }
a="$(printf '\033[38;5;17m')" l="$(printf '\033[90m')" f="$(printf '\033[1m')" n="$(printf '\033[0m')"

# shellcheck disable=SC2046 # gewollt: fünf Zahlen
set -- $(date '+%H %u %d %m')
h="${1#0}" tag="${3#0}" monat="${4#0}"
if [ "$h" -lt 5 ] || [ "$h" -ge 22 ]; then gruss="$(t 'Gute Nacht' 'Good night')"
elif [ "$h" -lt 11 ]; then gruss="$(t 'Guten Morgen' 'Good morning')"
elif [ "$h" -lt 18 ]; then gruss="$(t 'Guten Tag' 'Good afternoon')"
else gruss="$(t 'Guten Abend' 'Good evening')"; fi
nimm() { shift "$1"; printf %s "$1"; }
# shellcheck disable=SC2046
wochentag="$(nimm "$2" $(t 'Montag Dienstag Mittwoch Donnerstag Freitag Samstag Sonntag' 'Monday Tuesday Wednesday Thursday Friday Saturday Sunday'))"
# shellcheck disable=SC2046
monat="$(nimm "$monat" $(t 'Januar Februar März April Mai Juni Juli August September Oktober November Dezember' 'January February March April May June July August September October November December'))"
datum="$(t "$wochentag, $tag. $monat" "$wochentag, $tag $monat")"

zeile() { printf '%s%-10s%s%s\n' "$l" "$1" "$n" "$2"; }
infos() {
  kern="$(uname -r)"
  read -r sek _ </proc/uptime
  min=$((${sek%.*} / 60))
  if [ "$min" -ge 1440 ]; then lauf="$((min / 1440)) $(t T d) $((min / 60 % 24)) h"
  elif [ "$min" -ge 60 ]; then lauf="$((min / 60)) h $((min % 60)) min"
  else lauf="$min min"; fi
  gesamt=0 frei=0
  while read -r k v _; do
    case "$k" in MemTotal:) gesamt=$v ;; MemAvailable:) frei=$v; break ;; esac
  done </proc/meminfo
  gb() { x=$(($1 * 10 / 1048576)); printf '%s%s%s' $((x / 10)) "$(t , .)" $((x % 10)); }
  # shellcheck disable=SC2046
  set -- $(df -Pk / | tail -n 1)
  zeile Kernel "$kern"
  zeile "$(t Laufzeit Uptime)" "$lauf"
  zeile "$(t Speicher Memory)" "$(gb $((gesamt - frei))) $(t von of) $(gb "$gesamt") GB"
  zeile "$(t Platz Disk)" "$(gb "${4:-0}") GB $(t frei free)"
  set -- /var/lib/pacman/local/*/
  [ -d "$1" ] && zeile "$(t Pakete Packages)" "$#"
  for b in /sys/class/power_supply/BAT*; do
    [ -r "$b/capacity" ] && read -r p <"$b/capacity" && zeile "$(t Akku Battery)" "$p %" && break
  done
}
text="$(
  printf '%s%s%s\n' "$f" "$gruss" "$n"
  printf '%s%s%s\n' "$l" "$datum" "$n"
  if [ "$art" = info ]; then echo; infos; fi
  printf '%shilfe%s %s%s%s\n' "$a" "$n" "$l" "$(t 'zeigt Tasten und Abkürzungen' 'shows keys and shortcuts')" "$n"
)"

# Ein eigenes Zeichen nur aus logo.txt, sonst ruhig ohne. Steuerzeichen fallen weg.
logo="$(head -n 14 "$hier/logo.txt" 2>/dev/null | tr -d '\000-\010\013-\037\177')"
if [ -z "$logo" ]; then
  printf '\n%s\n\n' "$text" | sed 's/^./  &/'
  exit 0
fi
printf '%s\n\036\n%s\n' "$logo" "$text" | awk -v a="$a" -v n="$n" -v platz="$spalten" '
  function breite(s) { gsub(/\033\[[0-9;]*m/, "", s); return length(s) }
  $0 == "\036" { rechts = 1; next }
  !rechts { l[++x] = $0; if (breite($0) > b) b = breite($0); next }
  { r[++y] = $0 }
  END {
    if (b + 44 > platz) { x = 0; b = -4 }
    m = x > y ? x : y
    ob = int((m - y) / 2); ol = int((m - x) / 2)
    print ""
    for (i = 1; i <= m; i++) {
      s = i - ol >= 1 && i - ol <= x ? l[i - ol] : ""
      printf "  %s%s%s%*s%s\n", a, s, n, b - breite(s) + 4, "", r[i - ob]
    }
    print ""
  }'
