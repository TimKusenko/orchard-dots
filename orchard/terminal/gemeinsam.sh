# shellcheck shell=bash disable=SC2154,SC2086,SC2139 # _orchard_terminal und _orchard_wert setzen .zshrc und bashrc; $_orchard_link ist leer oder ein Wort und gilt fest ab dem Start
# Für zsh und bash: Farben, Abkürzungen, Hilfe. Alle Farben sind Nummern der kitty-Palette,
# darum folgen sie einem neuen Farbschema sofort. 17 Akzent, 18 Schrift darauf, 19 ruhige Fläche.

# shellcheck disable=SC2034 # benutzt von .zshrc und bashrc
_orchard_starship="${XDG_CONFIG_HOME:-$HOME/.config}/orchard/terminal/starship.toml"

export LS_COLORS='di=1;38;5;17:ln=36:or=31:mi=31:ex=1;32:pi=33:so=35:bd=33:cd=33:su=1;31:sg=1;31:tw=1;38;5;17:ow=1;38;5;17:st=1;38;5;17:*.zip=31:*.tar=31:*.gz=31:*.xz=31:*.zst=31:*.7z=31:*.rar=31:*.png=35:*.jpg=35:*.jpeg=35:*.webp=35:*.svg=35:*.gif=35:*.mp4=35:*.mkv=35:*.webm=35:*.mp3=36:*.flac=36:*.ogg=36:*.opus=36:*.wav=36:*.pdf=33:*.md=33:*.txt=0'
# eza: Rechte, Größe, Besitzer und Datum leise, der Name ist die Hauptsache.
export EZA_COLORS='reset:ur=90:uw=90:ux=90:ue=90:gr=90:gw=90:gx=90:tr=90:tw=90:tx=90:xx=90:sn=37:sb=90:uu=90:un=33:gu=90:gn=33:da=90:hd=4;90:lp=36:ga=32:gm=33:gd=31:gv=34:gt=34'
# Zeitangaben in der eigenen Sprache statt „2 minutes“ (gilt für eza und ls).
if [ "${_orchard_wert[sprache]:-de}" = en ]; then
  export TIME_STYLE='+%Y-%m-%d %H:%M'
else
  export TIME_STYLE='+%d.%m.%y %H:%M'
fi
export BAT_THEME="${BAT_THEME:-ansi}"
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:---height=50% --layout=reverse --border=rounded --info=inline-right --prompt='❯ ' --pointer='▌' --marker='● ' --scrollbar='│' --color=fg:-1,bg:-1,hl:17:bold,fg+:-1:bold,bg+:19,hl+:17:bold,gutter:-1,info:8,border:8,prompt:17,pointer:17,marker:2,spinner:17,header:8,scrollbar:8}"
export FZF_CTRL_R_OPTS="${FZF_CTRL_R_OPTS:---no-preview}"
export LESS="${LESS:--R -i -F -X}"

if command -v bat >/dev/null 2>&1; then
  # fzf setzt den Dateinamen selbst in Anführungszeichen.
  export FZF_CTRL_T_OPTS="${FZF_CTRL_T_OPTS:---preview 'bat --color=always --style=plain --line-range=:200 -- {} 2>/dev/null || ls -A -- {}' --preview-window=right,55%,border-left}"
  export MANPAGER="${MANPAGER:-sh -c 'col -bx | bat -l man -p'}" MANROFFOPT='-c'
fi

# Dateinamen in der Liste sind Links: ein Klick öffnet Ordner als Reiter, Text im Editor (kitty/open-actions.conf).
# „auto“ heißt nur am Bildschirm; in Pipes und Dateien bleibt die Ausgabe sauber.
_orchard_link=
[ "${_orchard_wert[links]:-1}" = 1 ] && _orchard_link=--hyperlink=auto
if command -v eza >/dev/null 2>&1; then
  # Nur am Bildschirm und ohne Schalter eza; sonst das echte ls, damit „ls -ltr“ und Skripte gleich bleiben.
  unalias ls ll la lt 2>/dev/null
  ls() {
    local a
    if [ ! -t 1 ]; then command ls "$@"; return; fi
    for a in "$@"; do
      case "$a" in -*) command ls --color=auto $_orchard_link "$@"; return ;; esac
    done
    eza --icons=auto --group-directories-first $_orchard_link "$@"
  }
  alias ll="eza -l --icons=auto --group-directories-first --git --no-user $_orchard_link"
  alias la="eza -la --icons=auto --group-directories-first --git --no-user $_orchard_link"
  alias lt="eza --tree --level=2 --icons=auto --group-directories-first $_orchard_link"
else
  alias ls="ls --color=auto $_orchard_link" ll="ls -lh --color=auto $_orchard_link" la="ls -lAh --color=auto $_orchard_link"
fi
alias grep='grep --color=auto' diff='diff --color=auto' ip='ip --color=auto'
alias ..='cd ..' ...='cd ../..'
# Fremde Rechner kennen xterm-kitty meist nicht; ohne das gehen dort Rücktaste und Farben nicht.
alias ssh='TERM=xterm-256color ssh'

hilfe() { sh "$_orchard_terminal/hilfe.sh" "${_orchard_wert[sprache]:-de}" "${COLUMNS:-80}"; }
# In bash ist „help“ schon vergeben.
[ -n "${ZSH_VERSION:-}" ] && alias help=hilfe

# Nur im ersten Fenster, nicht in jedem Reiter, jeder Teilung oder Shell in der Shell.
_orchard_begruesse() {
  [ "${KITTY_WINDOW_ID:-1}" = 1 ] && [ -z "${ORCHARD_BEGRUESST:-}" ] || return 0
  export ORCHARD_BEGRUESST=1
  case "${_orchard_wert[gruss]:-klein}" in
    klein | info) sh "$_orchard_terminal/begruessung.sh" "${_orchard_wert[gruss]:-klein}" "${_orchard_wert[sprache]:-de}" "${COLUMNS:-80}" ;;
  esac
}
