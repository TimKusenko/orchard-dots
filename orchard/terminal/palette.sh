#!/bin/sh
# palette.sh <fenster> [alles|schnell|titel|editor|liste] – Befehlspalette des Orchard-Terminals.
# kitty startet sie als Überlagerung über <fenster> (Strg+Umschalt+P, …S, …Alt+T). Nur diese Überlagerung darf
# kitty steuern; jede Aktion läuft erst, wenn sie zu ist, und zwar auf dem Fenster darunter.
# Liste (palette.tsv, schnellbefehle.tsv oder die eigene Datei) zeigen fzf oder ersatzweise eine Nummernliste.
set -f
ziel="$1" modus="${2:-alles}"
case "$ziel" in '' | *[!0-9]*) exit 64 ;; esac
hier="$(cd "$(dirname "$0")" && pwd)"
konf="${XDG_CONFIG_HOME:-$HOME/.config}/orchard/terminal"
eigen="$konf/schnellbefehle"
tab="$(printf '\t')"
sprache=de
if [ -r "$konf/werte" ]; then
  while IFS='=' read -r k v; do [ "$k" = sprache ] && sprache="$v"; done <"$konf/werte"
fi
t() { if [ "$sprache" = en ]; then printf %s "$2"; else printf %s "$1"; fi; }

# Eine kitty-Aktion auf dem Fenster darunter, kurz nachdem die Palette verschwunden ist.
fuehre() { kitten @ action --no-response --match "id:$ziel" combine : sleep 0.12 : "$@" >/dev/null 2>&1; }

# Schnellbefehle als Name<TAB>Befehl: die eigene Datei („Name: Befehl“ je Zeile) oder die Vorgaben.
schnellbefehle() {
  if [ -r "$eigen" ]; then
    awk '!/^[ \t]*(#|$)/ && (i = index($0, ": ")) > 1 { n = substr($0, 1, i - 1); sub(/^[ \t]+/, "", n); print n "\t" substr($0, i + 2) }' "$eigen"
  else
    awk -F '\t' -v en="$([ "$sprache" = en ] && echo 1)" '!/^#/ && NF >= 3 { print (en ? $2 : $1) "\t" $3 }' "$hier/schnellbefehle.tsv"
  fi
}

# Zeilen für die Auswahl: Art<TAB>Wert<TAB>Gruppe und Name<TAB>Taste oder Befehl. Gesucht wird nur in Gruppe und Name.
zeilen() {
  {
    [ "$1" = alles ] && awk -F '\t' '!/^#/ && NF >= 6 { print "p\t" $0 }' "$hier/palette.tsv"
    schnellbefehle | awk -F '\t' '{ print "s\t" $0 }'
  } | awk -F '\t' -v en="$([ "$sprache" = en ] && echo 1)" -v sg="$(t Schnell Quick)" '
    function breite(s) { return length(s) }
    $1 == "p" {
      taste = $6
      if (en) { gsub(/Strg/, "Ctrl", taste); gsub(/Umschalt/, "Shift", taste) }
      zeige($7, $8, en ? $3 : $2, en ? $5 : $4, taste); next
    }
    { zeige("text", $3, sg, $2, $3) }
    function zeige(art, wert, gruppe, name, rechts,   p) {
      p = 34 - breite(name); if (p < 2) p = 2
      if (breite(rechts) > 44) rechts = substr(rechts, 1, 43) "…"
      printf "%s\t%s\t\033[38;5;17m%-9s\033[0m %s%*s\t\033[90m%s\033[0m\n", art, wert, gruppe, name, p, "", rechts
    }'
}

waehle() { # waehle <kopf> <beschriftung> – gibt „Taste<NL>Zeile“ aus
  if command -v fzf >/dev/null 2>&1; then
    # Neuere fzf können Platzhaltertext und eine leere Randspalte; ältere bekommen die schlichte Form.
    kopf="$1" beschriftung="$2"
    set --
    fzf --help 2>/dev/null | grep -q -- '--ghost' && set -- "$@" --ghost="$(t 'Suchen …' 'Search …')" --gutter=' '
    FZF_DEFAULT_OPTS='' fzf --ansi --delimiter="$tab" --with-nth=3,4 --nth=1 --expect=alt-enter --tiebreak=index \
      --layout=reverse --border=rounded --border-label=" $beschriftung " --margin=1,3 --padding=0,1 --info=inline-right \
      --prompt='› ' --pointer='▌' --scrollbar='│' --header="$kopf" --no-separator "$@" \
      --color=fg:-1,bg:-1,hl:17:bold,fg+:-1:bold,bg+:19,hl+:17:bold,gutter:-1,info:8,border:8,label:17:bold,prompt:17,pointer:17,header:8,scrollbar:19,ghost:8
    return
  fi
  # Ohne fzf: nummerierte Liste.
  liste="$(cat)"
  printf '\n  \033[1;38;5;17m%s\033[0m\n\n' "$2"
  printf '%s\n' "$liste" | awk -F '\t' '{ printf "  \033[90m%3d\033[0m  %s  %s\n", NR, $3, $4 }'
  printf '\n  %s ' "$(t 'Nummer, Enter (leer: abbrechen):' 'Number, Enter (empty: cancel):')"
  read -r n || return 1
  case "$n" in '' | *[!0-9]*) return 1 ;; esac
  printf '\n%s\n' "$(printf '%s\n' "$liste" | sed -n "${n}p")"
}

bearbeiten() {
  if [ ! -e "$eigen" ]; then
    mkdir -p "$konf"
    {
      t '# Schnellbefehle fürs Terminal (Strg+Umschalt+S): je Zeile „Name: Befehl“.' '# Quick commands for the terminal (Ctrl+Shift+S): one “Name: command” per line.'
      echo
      t '# Enter setzt den Befehl in die Zeile, Alt+Enter führt ihn gleich aus. Zeilen mit # zählen nicht.' '# Enter puts the command on the line, Alt+Enter runs it right away. Lines with # are ignored.'
      echo
      awk -F '\t' -v en="$([ "$sprache" = en ] && echo 1)" '!/^#/ && NF >= 3 { print (en ? $2 : $1) ": " $3 }' "$hier/schnellbefehle.tsv"
    } >"$eigen"
  fi
  exec sh "$hier/bearbeite.sh" "$eigen"
}

case "$modus" in
  editor) bearbeiten; exit ;;
  liste) zeilen alles; exit ;; # zum Nachsehen und für die Tests
  titel)
    printf '\n  \033[1;38;5;17m%s\033[0m\n  \033[90m%s\033[0m\n\n  › ' "$(t 'Reiter umbenennen' 'Rename tab')" "$(t 'Leer lassen: Name wieder automatisch. Strg+C bricht ab.' 'Leave empty for the automatic name. Ctrl+C cancels.')"
    IFS= read -r name || exit 0
    kitten @ set-tab-title --match "window_id:$ziel" -- "$(printf %s "$name" | tr -d '\000-\037\177')" >/dev/null 2>&1
    exit 0
    ;;
  schnell) kopf="$(t 'Enter setzt ein · Alt+Enter führt gleich aus · Esc schließt' 'Enter inserts · Alt+Enter runs right away · Esc closes')" name="$(t Schnellbefehle 'Quick commands')" ;;
  *) kopf="$(t 'Enter führt aus · Esc schließt' 'Enter runs · Esc closes')" name="$(t Befehle Commands)" ;;
esac

wahl="$(zeilen "$modus" | waehle "$kopf" "$name")" || exit 0
taste="$(printf '%s\n' "$wahl" | sed -n 1p)"
zeile="$(printf '%s\n' "$wahl" | sed -n 2p)"
[ -n "$zeile" ] || exit 0
art="${zeile%%"$tab"*}" rest="${zeile#*"$tab"}"
wert="${rest%%"$tab"*}"

case "$art" in
  aktion)
    # shellcheck disable=SC2086 # gewollt: die Aktion mit ihren Wörtern, aus palette.tsv
    fuehre $wert
    ;;
  text)
    # Als Einfügen, nicht als Tippen: nichts startet von selbst, Steuerzeichen bleiben Text.
    printf %s "$wert" | kitten @ send-text --match "id:$ziel" --stdin --bracketed-paste=auto >/dev/null 2>&1
    [ "$taste" = alt-enter ] && kitten @ send-text --match "id:$ziel" '\r' >/dev/null 2>&1
    ;;
  schnell) fuehre launch --type=overlay --allow-remote-control --cwd=current sh "$hier/palette.sh" "$ziel" schnell ;;
  titel) fuehre launch --type=overlay --allow-remote-control --cwd=current sh "$hier/palette.sh" "$ziel" titel ;;
  bearbeiten) fuehre launch --type=overlay --cwd=current sh "$hier/palette.sh" "$ziel" editor ;;
  hilfe)
    # shellcheck disable=SC2046 # gewollt: Zeilen und Spalten
    set -- $(stty size 2>/dev/null </dev/tty)
    text="$(sh "$hier/hilfe.sh" "$sprache" "${2:-80}")"
    if [ "$(printf '%s\n' "$text" | wc -l)" -lt "${1:-24}" ]; then
      printf '%s\n  \033[90m%s\033[0m' "$text" "$(t 'Eine Taste schließt.' 'Press a key to close.')"
      stty -icanon -echo 2>/dev/null; dd bs=1 count=1 >/dev/null 2>&1; stty icanon echo 2>/dev/null
    else
      printf '%s\n' "$text" | less -R -K --prompt="$(t 'Pfeile blättern, q schließt' 'Arrows scroll, q closes')"
    fi
    ;;
esac
exit 0
