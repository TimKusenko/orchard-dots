#!/usr/bin/env bash
# Prüft die Einrichtung des Orchard-Terminals: Shell-Dateien, Prompts, Farben, Hilfe und Begrüßung.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
T="$ROOT/orchard/terminal"

for f in gemeinsam.sh begruessung.sh hilfe.sh palette.sh bearbeite.sh fertig.sh bash/bashrc; do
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

# Befehlspalette: jede Zeile vollständig, nur bekannte Arten, Aktionen mit Wert.
assert_eq "palette.tsv vollständig" "" "$(awk -F '\t' '!/^#/ && NF { if (NF < 6 || NF > 7) print NR ": Spalten"; else if ($6 !~ /^(aktion|titel|hilfe|schnell|bearbeiten)$/) print NR ": Art " $6; else if ($6 == "aktion" && $7 == "") print NR ": ohne Aktion" }' "$T/palette.tsv")"
assert_eq "schnellbefehle.tsv vollständig" "" "$(awk -F '\t' '!/^#/ && NF && (NF != 3 || $3 == "") { print NR }' "$T/schnellbefehle.tsv")"
H="$(mktemp -d)"
mkdir -p "$H/orchard/terminal"
eintraege=$(($(grep -cv '^#' "$T/palette.tsv") + $(grep -cv '^#' "$T/schnellbefehle.tsv")))
assert_eq "Palette zeigt alles" "$eintraege" "$(XDG_CONFIG_HOME="$H" sh "$T/palette.sh" 1 liste | wc -l | tr -d ' ')"
printf 'sprache=en\n' >"$H/orchard/terminal/werte"
assert_eq "Palette auf Englisch" "1" "$(XDG_CONFIG_HOME="$H" sh "$T/palette.sh" 1 liste | grep -c 'New tab.*Ctrl+Shift+T')"
printf '# Kommentar\nProbe: echo "a: b" | wc -c\nohne Trenner\n' >"$H/orchard/terminal/schnellbefehle"
assert_eq "eigene Schnellbefehle ersetzen die Vorgaben" "text	echo \"a: b\" | wc -c" "$(XDG_CONFIG_HOME="$H" sh "$T/palette.sh" 1 liste | grep '^text' | cut -f 1,2)"
assert_eq "Palette nur mit Fensternummer" "64" "$(sh "$T/palette.sh" 'x;y' liste >/dev/null 2>&1; echo $?)"
# Nur die Überlagerung der Palette darf kitty steuern, nie das ganze Terminal.
assert_eq "keine Fernsteuerung für alle" "" "$(grep -n 'allow_remote_control\|listen_on' "$ROOT/orchard/module/terminal/Vorgaben.qml" || true)"
assert_eq "Fernsteuerung nur für die Palette" "1" "$(grep -c 'allow-remote-control' "$ROOT/orchard/module/terminal/Vorgaben.qml")"

# Mitteilung bei langen Befehlen: eigene Worte, Steuerzeichen fallen weg.
mkdir -p "$H/bin"
printf '#!/bin/sh\nprintf "%%s|" "$@" >"%s/meldung"\n' "$H" >"$H/bin/notify-send"
chmod +x "$H/bin/notify-send"
printf 'sprache=de\n' >"$H/orchard/terminal/werte"
XDG_CONFIG_HOME="$H" PATH="$H/bin:$PATH" sh "$T/fertig.sh" 2 make "$(printf 'x\033]0;y')"
assert_eq "Meldung nennt den Fehler" "1" "$(grep -c 'Befehl fehlgeschlagen (Code 2)|make x\]0;y|$' "$H/meldung")"
XDG_CONFIG_HOME="$H" PATH="$H/bin:$PATH" sh "$T/fertig.sh" 0 sleep 30
assert_eq "Meldung bei Erfolg" "1" "$(grep -c '|Befehl fertig|sleep 30|$' "$H/meldung")"
assert_eq "ohne notify-send still" "0" "$(XDG_CONFIG_HOME="$H" PATH=/nonexistent /bin/sh "$T/fertig.sh" 0 ls 2>/dev/null; echo $?)"
rm -rf "$H"

assert_eq "bash -n orchard-terminal" "" "$(bash -n "$ROOT/bin/orchard-terminal" 2>&1)"
assert_eq "Links nur am Bildschirm" "1" "$(grep -c '^\[ .* && _orchard_link=--hyperlink=auto$' "$T/gemeinsam.sh")"
assert_eq "Hinweis beim Einfügen" "1" "$(grep -c 'zle -N bracketed-paste _orchard_einfuegen' "$T/zsh/.zshrc")"
# Profile (Welle 6): eigene kitty-Datei je Profil, Starter in Programmen/Suche, Startbefehl in zsh und bash
M="$ROOT/orchard/module/terminal"
assert_file "$M/Profile.qml"
assert_eq "Profile in den Einstellungen" "1" "$(grep -c 'w: "terminal.profile", art: "bau", datei: "../terminal/Profile"' "$ROOT/orchard/module/einstellungen/Seiten.qml")"
assert_eq "Vorgabe terminal.profile" "[]" "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["terminal"]["profile"])' "$ROOT/orchard/standard.json")"
assert_eq "Profildatei baut auf kitty.conf auf" "1" "$(grep -c '"include kitty.conf"' "$M/Terminal.qml")"
assert_eq "Starter je Profil" "1" "$(grep -c 'orchard-terminal-profil-' "$M/Terminal.qml" | tr -d ' ' | sed 's/[2-9]/1/')"
assert_eq "Startbefehl in zsh" "1" "$(grep -c 'ORCHARD_PROFIL_BEFEHL' "$T/zsh/.zshrc" | sed 's/[2-9]/1/')"
assert_eq "Startbefehl in bash" "1" "$(grep -c 'ORCHARD_PROFIL_BEFEHL' "$T/bash/bashrc" | sed 's/[2-9]/1/')"
assert_eq "Steuerzeichen raus aus Profilwerten" "1" "$(grep -cF 'replace(/[\x00-\x1f\x7f]/g' "$M/Terminal.qml")"
H="$(mktemp -d)"
mkdir -p "$H/bin" "$H/.config/orchard/kitty"
printf '#!/bin/sh\nprintf "%%s\\n" "$@"\n' >"$H/bin/kitty"
chmod +x "$H/bin/kitty"
printf 'include kitty.conf\n# ordner=%s\n' "$H" >"$H/.config/orchard/kitty/profil-2.conf"
aus="$(HOME="$H" XDG_CONFIG_HOME="$H/.config" PATH="$H/bin:$PATH" sh "$ROOT/bin/orchard-terminal" profil 2 | tr '\n' ' ')"
assert_eq "orchard-terminal profil 2 startet kitty mit Profil und Ordner" "--single-instance --instance-group orchard-profil-2 --config $H/.config/orchard/kitty/profil-2.conf --directory $H " "$aus"
assert_eq "falsche Profilnummer" "64" "$(HOME="$H" PATH="$H/bin:$PATH" sh "$ROOT/bin/orchard-terminal" profil 'x;y' >/dev/null 2>&1; echo $?)"
rm -rf "$H"
finish
