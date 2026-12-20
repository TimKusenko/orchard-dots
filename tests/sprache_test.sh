#!/usr/bin/env bash
# Prüft die Sprachwahl (ORCHARD_LANG, LC_ALL, LC_MESSAGES, LANG) in allen Skripten.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
unset ORCHARD_LANG LC_ALL LC_MESSAGES LANG

sprache() { # sprache <skript> [VAR=wert…]
  local s="$1"
  shift
  case "$(env "$@" bash "$ROOT/$s" --help 2>&1 </dev/null | sed -n 1p)" in
    Aufruf:*) echo de ;;
    Usage:*) echo en ;;
    *) echo unklar ;;
  esac
}
for s in install.sh uninstall.sh bin/orchard-bilder bin/orchard-programme bin/orchard-pruefen bin/orchard-startmenue bin/orchard-cyber; do
  assert_eq "$s: LANG=de_DE.UTF-8" "de" "$(sprache "$s" LANG=de_DE.UTF-8)"
  assert_eq "$s: nichts gesetzt" "en" "$(sprache "$s" A=b)"
  assert_eq "$s: ORCHARD_LANG vor LC_ALL" "en" "$(sprache "$s" ORCHARD_LANG=en LC_ALL=de_DE.UTF-8)"
  assert_eq "$s: LC_ALL vor LC_MESSAGES" "en" "$(sprache "$s" LC_ALL=C LC_MESSAGES=de_DE.UTF-8 LANG=de_DE.UTF-8)"
  assert_eq "$s: LC_MESSAGES vor LANG" "de" "$(sprache "$s" LC_MESSAGES=de_DE.UTF-8 LANG=en_US.UTF-8)"
done

# Jeder Text in der Oberfläche hat beide Sprachen, jede Einstellung eine Vorgabe.
assert_eq "kein Sprache.t mit nur einem Text" "" "$(grep -rnE 'Sprache\.t\("[^"]*"\)' "$ROOT/orchard" || true)"
if command -v jq >/dev/null 2>&1; then
  while IFS= read -r p; do
    assert_eq "Vorgabe für $p" "ja" "$(jq -r --arg p "$p" 'if getpath($p | split(".")) == null then "nein" else "ja" end' "$ROOT/orchard/standard.json")"
  done < <(grep -oE 'w: "[^"]+"' "$ROOT/orchard/module/einstellungen/Seiten.qml" | cut -d'"' -f2)
fi
finish
