#!/bin/sh
# hilfe.sh de|en [spalten] – die wichtigsten Tasten und Abkürzungen auf einer Seite, bei Platz zweispaltig.
sprache="$1" spalten="${2:-80}"
t() { if [ "$sprache" = en ]; then printf %s "$2"; else printf %s "$1"; fi; }
kopf() { printf '\n  \033[1;38;5;17m%s\033[0m\n' "$1"; }
# Auffüllen nach sichtbaren Zeichen, nicht nach Bytes (ä zählt sonst doppelt).
z() {
  b="$(printf %s "$1" | wc -m)"
  printf '  %s%*s\033[90m%s\033[0m\n' "$1" $((24 - b)) '' "$2"
}
s="$(t Strg Ctrl)"
u="$s+$(t Umschalt Shift)"
links="$(
kopf "$(t Fenster Window)"
z "$u+P" "$(t 'alle Befehle, zum Suchen' 'all commands, searchable')"
z "$u+T" "$(t 'neuer Reiter, wechseln mit Alt+1 … 9' 'new tab, switch with Alt+1 … 9')"
z "$u+$(t Eingabe Enter)" "$(t 'teilen, wo Platz ist' 'split where there is room')"
z "$u+D / B" "$(t 'daneben / darunter teilen' 'split to the side / below')"
z "$u+$(t Pfeile Arrows)" "$(t 'zum Nachbarn' 'go to the neighbour')"
z "$u+M" "$(t 'Teil groß machen und zurück' 'enlarge one part and back')"
z "$u+W" "$(t 'Teil schließen' 'close one part')"
kopf "$(t Ausgabe Output)"
z "$u+F" "$(t 'im Verlauf suchen' 'search the scrollback')"
z "$u+G" "$(t 'letzte Ausgabe ansehen' 'view the last output')"
z "$u+Z / X" "$(t 'zum vorigen / nächsten Befehl' 'previous / next command')"
z "$u+E / O" "$(t 'Link / Datei mit der Tastatur öffnen' 'open a link / file by keyboard')"
z "$u+C / V" "$(t 'kopieren / einfügen' 'copy / paste')"
z "$s + / - / 0" "$(t 'Schrift größer / kleiner / normal' 'larger / smaller / normal text')"
)"
rechts="$(
kopf "$(t 'Beim Tippen' 'While typing')"
z "→" "$(t 'Vorschlag übernehmen (zsh)' 'accept the suggestion (zsh)')"
z "Tab" "$(t 'vervollständigen, Auswahl mit Pfeilen' 'complete, choose with the arrows')"
z "$s+R" "$(t 'alte Befehle suchen' 'search old commands')"
z "$s+T" "$(t 'Datei suchen und einsetzen' 'find a file and insert it')"
z "Alt+C" "$(t 'in einen Ordner springen' 'jump into a folder')"
z "$u+S" "$(t 'Schnellbefehle einsetzen' 'insert a quick command')"
kopf "$(t Abkürzungen Shortcuts)"
z "ls  ll  la  lt" "$(t 'Liste, ausführlich, alles, Baum' 'list, details, everything, tree')"
z "z $(t name name)" "$(t 'zu einem schon besuchten Ordner' 'to a folder you have visited')"
z ".." "$(t 'einen Ordner hoch' 'one folder up')"
z "bat $(t datei file)" "$(t 'Datei farbig ansehen' 'view a file in colour')"
z "$(t Klick Click)" "$(t 'auf Datei oder Ordner öffnet sie' 'on a file or folder opens it')"
)"
if [ "$spalten" -lt 124 ]; then
  printf '%s\n%s\n\n' "$links" "$rechts"
  exit 0
fi
printf '%s\n\036\n%s\n' "$links" "$rechts" | awk '
  function breite(s) { gsub(/\033\[[0-9;]*m/, "", s); return length(s) }
  $0 == "\036" { r = 1; next }
  !r { l[++x] = $0; next }
  { q[++y] = $0 }
  END { m = x > y ? x : y; for (i = 1; i <= m; i++) printf "%s%*s%s\n", l[i], 62 - breite(l[i]), "", q[i]; print "" }'
