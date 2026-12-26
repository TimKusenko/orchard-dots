# Orchard-Terminal: Vervollständigung, Vorschläge, Farben und Prompt für zsh.
# Nicht hier ändern: Die eigene ~/.zshrc wird zum Schluss geladen und hat das letzte Wort.

# Ab hier gilt wieder der eigene Ordner, auch für alles, was aus dem Terminal startet.
if [[ -n $_orchard_eigen ]]; then ZDOTDIR="$_orchard_eigen"; else unset ZDOTDIR; fi

typeset -g _orchard_terminal="${_orchard_zsh:h}"
typeset -g _orchard_lager="${XDG_CACHE_HOME:-$HOME/.cache}/orchard/terminal"
typeset -gA _orchard_wert
() {
  local k v
  while IFS='=' read -r k v; do [[ -n $k ]] && _orchard_wert[$k]=$v; done <"${XDG_CONFIG_HOME:-$HOME/.config}/orchard/terminal/werte"
} 2>/dev/null
[[ -d $_orchard_lager ]] || mkdir -p -m 700 "$_orchard_lager" 2>/dev/null

# Die Startdateien der Werkzeuge ändern sich nur mit dem Programm: einmal erzeugen, dann nur noch lesen.
zmodload -F zsh/stat b:zstat 2>/dev/null
_orchard_lade() { # _orchard_lade <programm> <argumente…>
  (( $+commands[$1] )) || return 1
  local -a m s
  zstat -A m +mtime -- "$commands[$1]" 2>/dev/null
  zstat -A s +size -- "$commands[$1]" 2>/dev/null
  local d="${_orchard_lager:?}/$1-${m[1]:-0}-${s[1]:-0}.zsh"
  if [[ ! -s $d ]]; then
    rm -f -- "${_orchard_lager:?}/$1"-*.zsh*(N)
    "$@" >|"$d.$$" 2>/dev/null && mv -f -- "$d.$$" "$d" || { rm -f -- "$d.$$"; return 1 }
    zcompile "$d" 2>/dev/null
  fi
  source "$d"
}

# Verlauf: gemeinsam für alle Fenster. Mit einem Leerzeichen am Anfang merkt er sich einen Befehl nicht.
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/orchard/zsh-verlauf"
[[ -d ${HISTFILE:h} ]] || mkdir -p -m 700 "${HISTFILE:h}" 2>/dev/null
HISTSIZE=50000
SAVEHIST=50000
setopt share_history extended_history hist_ignore_dups hist_ignore_space hist_reduce_blanks hist_verify
setopt auto_cd auto_pushd pushd_ignore_dups pushd_silent interactive_comments no_beep no_flow_control

source "$_orchard_terminal/gemeinsam.sh"

# Vervollständigung. Der Merkzettel gilt, bis ein Paket neue Regeln mitbringt.
autoload -Uz compinit
() {
  local d="$_orchard_lager/vervollstaendigung" neu=1 o
  [[ -s $d ]] && neu=0
  for o in $fpath; do [[ $o -nt $d ]] && neu=1; done
  if (( neu )); then compinit -i -d "$d"; touch "$d"; zcompile "$d" 2>/dev/null; else compinit -C -d "$d"; fi
}
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list '' 'm:{a-zäöü}={A-ZÄÖÜ}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}" 'ma=48;5;17;38;5;18;1'
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{8}%d%f'
zstyle ':completion:*:warnings' format '%F{8}–%f'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*' squeeze-slashes true
zstyle ':completion:*:*:kill:*:processes' command 'ps -u $EUID -o pid,%cpu,cmd'

# Tasten: Pfeil hoch sucht nach dem schon Getippten, Strg+Pfeil springt wortweise.
bindkey -e
WORDCHARS='*?_[]~&;!#$%^(){}<>'
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
() {
  local k
  for k in '^[[A' '^[OA'; do bindkey "$k" up-line-or-beginning-search; done
  for k in '^[[B' '^[OB'; do bindkey "$k" down-line-or-beginning-search; done
  for k in '^[[H' '^[OH'; do bindkey "$k" beginning-of-line; done
  for k in '^[[F' '^[OF'; do bindkey "$k" end-of-line; done
}
bindkey '^[[3~' delete-char '^[[1;5C' forward-word '^[[1;5D' backward-word '^[[3;5~' kill-word '^H' backward-kill-word '^[[Z' reverse-menu-complete

_orchard_lade fzf --zsh
_orchard_lade zoxide init zsh

# Eingefügtes läuft nie von selbst los. Bei mehreren Zeilen sagt ein Hinweis, was jetzt in der Zeile steht.
if [[ ${_orchard_wert[einfuegen]:-1} = 1 ]]; then
  _orchard_einfuegen() {
    setopt local_options extended_glob
    local text
    zle .bracketed-paste text || return
    LBUFFER+=$text
    local -a z=("${(@f)${text%$'\n'}}")
    (( ${#z} > 1 )) || return 0
    local en=0 h
    [[ ${_orchard_wert[sprache]} = en ]] && en=1
    if (( en )); then h="${#z} lines pasted – nothing runs until you press Enter. Ctrl+C discards them."
    else h="${#z} Zeilen eingefügt – nichts läuft, bevor du Enter drückst. Strg+C verwirft sie."; fi
    if [[ $text == (#i)*(sudo |su -|rm -r|rm -f|mkfs|dd if=|'| sh'|'|sh'|'| bash'|'|bash'|curl *'|'|wget *'|')* ]]; then
      (( en )) && h+=$'\n'"Careful: contains sudo, rm, a download or a pipe into a shell." ||
        h+=$'\n'"Vorsicht: enthält sudo, rm, einen Download oder eine Weitergabe an eine Shell."
    fi
    zle -M "$h"
  }
  zle -N bracketed-paste _orchard_einfuegen
fi

if [[ ${_orchard_wert[hilfen]:-1} = 1 ]]; then
  ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
  ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=60
  ZSH_AUTOSUGGEST_MANUAL_REBIND=1
  typeset -gA ZSH_HIGHLIGHT_STYLES
  ZSH_HIGHLIGHT_STYLES=(
    unknown-token 'fg=1' reserved-word 'fg=5' precommand 'fg=2,italic' suffix-alias 'fg=2' autodirectory 'fg=4'
    path 'underline' globbing 'fg=6' history-expansion 'fg=5' comment 'fg=8' redirection 'fg=5' commandseparator 'fg=5'
    single-hyphen-option 'fg=6' double-hyphen-option 'fg=6' arg0 'fg=2'
    single-quoted-argument 'fg=3' double-quoted-argument 'fg=3' dollar-quoted-argument 'fg=3'
    dollar-double-quoted-argument 'fg=5' back-quoted-argument 'fg=5'
  )
  for _orchard_d in autosuggestions syntax-highlighting; do
    _orchard_d="/usr/share/zsh/plugins/zsh-$_orchard_d/zsh-$_orchard_d.zsh"
    [[ -r $_orchard_d ]] && source "$_orchard_d"
  done
  unset _orchard_d
fi

if [[ ${_orchard_wert[prompt]:-pillen} != eigen ]]; then
  # Ohne starship ein schlichter eigener Prompt. Zeichen aus Ordnernamen werden dabei nie ausgeführt.
  PROMPT='%B%F{17}%1~%f%b %(?.%F{2}.%F{1})❯%f '
  if [[ -r $_orchard_starship ]]; then
    export STARSHIP_CONFIG="$_orchard_starship"
    _orchard_lade starship init zsh --print-full-init
  fi
fi

[[ -r ${ZDOTDIR:-$HOME}/.zshrc ]] && source "${ZDOTDIR:-$HOME}/.zshrc"

_orchard_begruesse
unfunction _orchard_lade _orchard_begruesse 2>/dev/null
unset _orchard_eigen _orchard_lager _orchard_starship
# Startbefehl eines Terminal-Profils (Einstellungen → Terminal → Profile): einmal je Reiter, die Shell bleibt danach offen.
if [ -n "${ORCHARD_PROFIL_BEFEHL:-}" ]; then
  _orchard_b=$ORCHARD_PROFIL_BEFEHL
  unset ORCHARD_PROFIL_BEFEHL
  print -s -- "$_orchard_b"
  eval "$_orchard_b"
  unset _orchard_b
fi
true
