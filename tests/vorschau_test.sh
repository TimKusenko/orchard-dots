#!/usr/bin/env bash
# Prüft bin/orchard-vorschau (Python-Tests in Temp-Ordnern, Attrappen statt echter Aufnahme/Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-vorschau ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-vorschau" ] && echo ja)"
aus="$(python3 "$ROOT/tests/vorschau_test.py" 2>&1)"
code=$?
assert_eq "vorschau_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep -E '^(Ran |OK)'; else printf '%s\n' "$aus" | tail -60; fi
# Einbau: App, Starter, Symbol, Standard für PDF, Einstellungen
O="$ROOT/orchard"
for a in vorschau aufnahme; do
  assert_file "$O/$a.qml"
  assert_eq "$a nutzt AppFenster" "ja" "$(grep -q 'AppFenster {' "$O/$a.qml" && echo ja || echo nein)"
  assert_eq "orchard-app kennt $a" "1" "$(grep -c "| $a" "$ROOT/bin/orchard-app" | sed 's/^[1-9][0-9]*$/1/')"
  assert_file "$ROOT/menue/orchard-$a.desktop"
  assert_file "$ROOT/menue/symbole/orchard-$a.svg"
  assert_eq "Menüleiste kennt $a" "1" "$(grep -c "\"$a\"" "$O/module/leiste/teile/TeilAppmenue.qml" | sed 's/^[1-9][0-9]*$/1/')"
  assert_eq "Einstellungsseite $a" "1" "$(grep -c "{ id: \"$a\", symbol:" "$O/module/einstellungen/Seiten.qml")"
done
assert_eq "Vorschau öffnet PDFs" "1" "$(grep -c '^MimeType=application/pdf;' "$ROOT/menue/orchard-vorschau.desktop")"
assert_eq "Installation macht Vorschau zum PDF-Standard" "1" "$(grep -c 'orchard-vorschau.desktop application/pdf' "$ROOT/install.sh")"
for p in poppler python-pypdf; do assert_eq "Paket $p" "1" "$(grep -cE "^$p( |$)" "$ROOT/packages/pacman.txt")"; done
assert_eq "Tasten nutzen orchard-aufnahme" "0" "$(grep -c '"orchard-foto ' "$O/tasten.json")"
assert_eq "kein Aufruf von orchard-foto mehr in der Oberfläche" "" "$(grep -rln '"orchard-foto"' "$O" || true)"
finish
