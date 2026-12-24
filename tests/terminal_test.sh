#!/usr/bin/env bash
# Prüft die Einrichtung des Orchard-Terminals: Shell-Dateien, Prompts, Farben, Hilfe und Begrüßung.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
T="$ROOT/orchard/terminal"

for f in gemeinsam.sh begruessung.sh hilfe.sh bash/bashrc; do
  assert_eq "bash -n $f" "" "$(bash -n "$T/$f" 2>&1)"
done
if command -v zsh >/dev/null 2>&1; then
  for f in zsh/.zshenv zsh/.zshrc gemeinsam.sh; do
    assert_eq "zsh -n $f" "" "$(zsh -n "$T/$f" 2>&1)"
  done
fi
if command -v python3 >/dev/null 2>&1; then
  assert_eq "tab_bar.py lässt sich übersetzen" "" "$(python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$T/tab_bar.py" 2>&1)"
  for f in "$T"/prompt/*.toml; do
    assert_eq "$(basename "$f") ist gültiges TOML" "" "$(python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$f" 2>&1)"
  done
  # Kontrast ≥ 4,5 für alles, was als Text dient: Schrift, Farben 1–15 und die Prompt-Farben auf der ruhigen Fläche.
  assert_eq "Farbschemata gut lesbar" "" "$(python3 - "$T/farben.json" <<'E'
import json, sys
def licht(h):
    r = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    r = [v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4 for v in r]
    return .2126 * r[0] + .7152 * r[1] + .0722 * r[2]
def k(a, b):
    a, b = licht(a), licht(b)
    return (max(a, b) + .05) / (min(a, b) + .05)
def mische(a, b, t):
    return "#" + "".join("%02x" % round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t) for i in (1, 3, 5))
for s in json.load(open(sys.argv[1])):
    for seite in ("dunkel", "hell"):
        f = s.get(seite)
        if not f:
            continue
        g, t = f["grund"], f["text"]
        flaeche = mische(g, t, .12 if licht(g) < .2 else .08)
        if k(t, g) < 4.5:
            print(s["id"], seite, "Schrift")
        for i in range(1, 16):
            if k(f["farben"][i], g) < 4.5:
                print(s["id"], seite, "Farbe", i)
        for i in (1, 2, 3):
            if k(f["farben"][i], flaeche) < 4.5:
                print(s["id"], seite, "Farbe", i, "auf der Fläche")
E
)"
fi

# Ordner- und Zweignamen landen nur als Text im Prompt: kein eigener Befehl, keine eval-Zeile mit Namen.
assert_eq "keine custom-Module im Prompt" "" "$(grep -l '^\[custom' "$T"/prompt/*.toml || true)"
assert_eq "keine Aliasse für rm, sudo, cp, mv" "" "$(grep -hoE "alias (rm|sudo|cp|mv|chmod|chown)=" "$T"/gemeinsam.sh "$T"/bash/bashrc "$T"/zsh/.zshrc || true)"
# shellcheck disable=SC2016 # Muster, kein Ausdruck
assert_eq "eigene Startdateien werden zum Schluss geladen" "2" "$(grep -cE 'source "\$\{ZDOTDIR:-\$HOME\}/.zshrc"|\. ~/.bashrc' "$T"/zsh/.zshrc "$T"/bash/bashrc | awk -F: '{ s += $2 } END { print s }')"

hilfe="$(sh "$T/hilfe.sh" de 80)"
assert_eq "Hilfe auf Deutsch" "1" "$(printf %s "$hilfe" | grep -c 'Vorschlag übernehmen')"
assert_eq "Hilfe auf Englisch" "1" "$(sh "$T/hilfe.sh" en 80 | grep -c 'accept the suggestion')"
assert_eq "Hilfe passt auf eine Seite" "ja" "$([ "$(sh "$T/hilfe.sh" de 140 | wc -l)" -le 20 ] && echo ja || echo nein)"
gruss="$(sh "$T/begruessung.sh" klein de 100)"
assert_eq "Begrüßung nennt hilfe" "1" "$(printf %s "$gruss" | grep -c 'zeigt Tasten')"
assert_eq "Begrüßung schmal ohne Zeichen" "0" "$(sh "$T/begruessung.sh" klein en 30 | grep -c '█')"
assert_eq "Begrüßung ohne Pixelbaum" "0" "$(sh "$T/begruessung.sh" klein de 100 | grep -c '█')"
assert_eq "ll ohne englische Zeitangaben" "" "$(grep -n 'time-style=relative' "$T/gemeinsam.sh" || true)"
assert_eq "Zeitformat folgt der Sprache" "2" "$(grep -c "export TIME_STYLE=" "$T/gemeinsam.sh")"
assert_eq "Ordnerfarbe ist der Akzent" "1" "$(grep -c "LS_COLORS='di=1;38;5;17" "$T/gemeinsam.sh")"
finish
