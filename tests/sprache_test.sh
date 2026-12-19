#!/usr/bin/env bash
# Prüft die Sprachwahl (ORCHARD_LANG, LC_ALL, LC_MESSAGES, LANG) in allen Skripten.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
unset ORCHARD_LANG LC_ALL LC_MESSAGES LANG

# hilfe <skript> [VAR=wert…]: erste Zeile der Hilfe. upstream-update.sh zeigt sie ohne Argument.
hilfe() {
  local s="$1"
  shift
  case "$s" in
    dev/upstream-update.sh) env "$@" bash "$ROOT/$s" 2>&1 </dev/null | sed -n 1p ;;
    *) env "$@" bash "$ROOT/$s" --help 2>&1 </dev/null | sed -n 1p ;;
  esac
}
sprache() { case "$(hilfe "$@")" in Aufruf:*) echo de ;; Usage:*) echo en ;; *) echo unklar ;; esac; }

for s in install.sh uninstall.sh zuruecksetzen.sh dev/sync.sh dev/upstream-update.sh \
  home/.local/bin/orchard-wallpapers home/.local/bin/orchard-apps home/.local/bin/orchard-style home/.local/bin/orchard-shell; do
  assert_eq "$s: ORCHARD_LANG=en" "en" "$(sprache "$s" ORCHARD_LANG=en)"
  assert_eq "$s: ORCHARD_LANG=de" "de" "$(sprache "$s" ORCHARD_LANG=de)"
  assert_eq "$s: LANG=de_DE.UTF-8" "de" "$(sprache "$s" LANG=de_DE.UTF-8)"
  assert_eq "$s: LANG=en_US.UTF-8" "en" "$(sprache "$s" LANG=en_US.UTF-8)"
  assert_eq "$s: nichts gesetzt" "en" "$(sprache "$s" A=b)"
  assert_eq "$s: ORCHARD_LANG vor LC_ALL" "en" "$(sprache "$s" ORCHARD_LANG=en LC_ALL=de_DE.UTF-8)"
  assert_eq "$s: LC_ALL vor LC_MESSAGES" "en" "$(sprache "$s" LC_ALL=C LC_MESSAGES=de_DE.UTF-8 LANG=de_DE.UTF-8)"
  assert_eq "$s: LC_MESSAGES vor LANG" "de" "$(sprache "$s" LC_MESSAGES=de_DE.UTF-8 LANG=en_US.UTF-8)"
done

# --- Jeder Aufruf von msg, fehler und falsch hat beide Sprachen -------------------------
# Sonst zeigt „set -u“ statt der Meldung nur „$2: unbound variable“.
pruefe() { LC_ALL=C awk -f "$ROOT/tests/zwei-argumente.awk" "$1"; }
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cat >"$TMP/probe.sh" <<'PROBE'
msg() { printf '%s' "$1"; } # msg "nur Kommentar"
msg "a" "b" >&2
x || fehler "eins $(readlink "$y") \"zitat\" ${z:-"w"}"
echo "$(msg "innen")" 2>/dev/null
msg "mehrere
Zeilen" \
  "lines"; falsch "a" 2>&1
PROBE
assert_eq "Prüfer findet fehlende Argumente" "3: fehler (1)|4: msg (1)|7: falsch (1)|geprüft: 5|" "$(pruefe "$TMP/probe.sh" | tr '\n' '|')"
for s in install.sh uninstall.sh zuruecksetzen.sh dev/sync.sh dev/upstream-update.sh \
  home/.local/bin/orchard-wallpapers home/.local/bin/orchard-apps home/.local/bin/orchard-style home/.local/bin/orchard-shell; do
  aus="$(pruefe "$ROOT/$s")"
  assert_eq "$s: alle Meldungen zweisprachig" "" "$(printf '%s\n' "$aus" | grep -v '^geprüft')"
  # Gegenprobe: Der Prüfer sieht so viele Aufrufe, wie Zeilen mit einem Aufruf da sind.
  zeilen="$(grep -v -e '^ *#' -e '^fehler() ' "$ROOT/$s" | grep -cE '(^|[ (])(msg|fehler|falsch) ["'"']")"
  assert_eq "$s: Prüfer sieht alle Aufrufe" "ja" "$([ "${aus##*: }" -ge "$zeilen" ] && [ "$zeilen" -gt 0 ] && echo ja || echo "nein (${aus##*: } von $zeilen)")"
done

finish
