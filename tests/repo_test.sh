#!/usr/bin/env bash
# Prüft das Repo: Pflichtdateien, keine fremden Namen in der Oberfläche, nichts Persönliches.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
cd "$ROOT" || exit 1

for f in LICENSE README.md README.de.md CREDITS.md CONTRIBUTING.md packages/pacman.txt packages/apps.txt orchard/shell.qml orchard/login.qml hypr/hyprland.lua hypr/belegung.lua login/orchard-login; do
  assert_file "$ROOT/$f"
done
assert_eq "LICENSE ist AGPL" "1" "$(grep -c "GNU AFFERO GENERAL PUBLIC LICENSE" LICENSE | sed 's/^[1-9][0-9]*$/1/')"
assert_eq "keine Duplikate in pacman.txt" "" "$(sed -e 's/#.*//' -e '/^$/d' packages/pacman.txt | sort | uniq -d)"
assert_eq "keine Vorbildnamen in der Oberfläche" "" "$(grep -rniE 'caelestia|serpantinum|\bapple\b|macos' orchard hypr login --include='*.qml' --include='*.js' --include='*.lua' --include='*.json' || true)"
# 192.168.0.0/16 ist der genormte Bereich für private Netze, keine Adresse von jemandem.
assert_eq "keine Pfade oder Adressen von jemandem" "" "$(git grep -nIE '/Users/[a-z]|/home/([a-tv-z]|u[^s])|@gmail|192\.168\.[0-9]|10\.0\.[0-9]+\.[0-9]' -- . ':!tests/repo_test.sh' ':!dev/vm' | grep -v '"192\.168\.0\.0/16"' || true)"
assert_eq "beide README haben gleich viele Abschnitte" "$(grep -cE '^#{2,3} ' README.md)" "$(grep -cE '^#{2,3} ' README.de.md)"
# Links auf Dateien in den Texten zeigen auf etwas, das es gibt.
for r in README.md README.de.md CREDITS.md CONTRIBUTING.md docs/*.md; do
  while IFS= read -r z; do
    if [ -e "$(dirname "$r")/$z" ]; then PASSES=$((PASSES + 1)); else assert_eq "$r verlinkt $z" "vorhanden" "fehlt"; fi
  done < <(grep -oE '\]\([^)#:]+\)' "$r" | sed 's/^](//; s/)$//')
done
# Jeder Menüeintrag hat sein Symbol, jede Karte ihre Datei.
for d in menue/*.desktop; do assert_file "$ROOT/menue/symbole/$(sed -n 's/^Icon=//p' "$d").svg"; done
while IFS= read -r z; do
  assert_file "$ROOT/orchard/module/karten/Karte$(printf %s "$z" | cut -c1 | tr '[:lower:]' '[:upper:]')$(printf %s "$z" | cut -c2-).qml"
done < <(grep -oE '\{ id: "[a-z]+"' orchard/module/karten/Karten.qml | cut -d'"' -f2)
# Jede Taste ruft etwas auf, das es gibt.
while IFS= read -r z; do assert_file "$ROOT/bin/$z"; done < <(grep -oE '"ziel": "orchard-[a-z]+' orchard/tasten.json | cut -d'"' -f4 | sort -u)
# Jede Datei holt die eigenen Bausteine und Dienste, die sie benutzt.
for art in bausteine dienste; do
  for d in orchard/"$art"/*.qml; do
    n="$(basename "$d" .qml)"
    if [ "$art" = bausteine ]; then m="(^|[^A-Za-z.])$n \\{"; else m="(^|[^A-Za-z.\"])$n\\.[a-z_]"; fi
    while IFS= read -r f; do
      case "$f" in orchard/"$art"/*) continue ;; esac
      grep -q "^import qs.$art" "$f" || assert_eq "$f benutzt $n" "import qs.$art" "fehlt"
    done < <(grep -rlE "$m" orchard --include='*.qml')
  done
done
# Die Sperre setzt den Merker selbst zurück: über ein Binding kam das Entsperren nie an, und
# Ränder, Leiste und Dienste blieben danach im Sperrzustand.
assert_eq "Sperre setzt den Merker beim Entsperren zurück" "1" "$(grep -c 'Flaechen.gesperrt = false' orchard/module/sperre/Sperre.qml)"
assert_eq "kein Binding auf den Sperr-Merker" "" "$(grep -rn -A2 'Binding {' orchard --include='*.qml' | grep 'property: "gesperrt"' || true)"
finish
