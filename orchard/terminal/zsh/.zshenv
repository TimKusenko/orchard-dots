# Orchard-Terminal: zsh startet mit diesem Ordner als ZDOTDIR. Eigene Dateien bleiben unberührt und gelten weiter.
typeset -g _orchard_zsh="${${(%):-%x}:A:h}"
# Die eigene .zshenv soll ihren gewohnten Ordner vorfinden und darf selbst einen setzen.
unset ZDOTDIR
[[ -r ~/.zshenv ]] && source ~/.zshenv
if [[ -o interactive && -r $_orchard_zsh/.zshrc ]]; then
  typeset -g _orchard_eigen="${ZDOTDIR-}"
  ZDOTDIR="$_orchard_zsh"
fi
