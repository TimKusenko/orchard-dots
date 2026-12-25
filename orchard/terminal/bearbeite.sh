#!/bin/sh
# bearbeite.sh <datei> – öffnet eine Datei im Editor im Terminal: $VISUAL, $EDITOR, sonst micro, nano, nvim, vim, vi;
# ganz ohne Editor zum Lesen in less. Für angeklickte Dateien (open-actions.conf) und die Schnellbefehle.
[ -n "$1" ] || exit 64
for e in "${VISUAL:-}" "${EDITOR:-}" micro nano nvim vim vi; do
  # Der Editor darf Schalter mitbringen („code -w“); die Datei bleibt immer ein eigenes Wort.
  [ -n "$e" ] && command -v "${e%% *}" >/dev/null 2>&1 && exec sh -c "$e \"\$1\"" editor "$1"
done
exec less -- "$1"
