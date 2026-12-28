#!/usr/bin/env bash
# Prüft bin/orchard-mail gegen Fake-IMAP/SMTP auf 127.0.0.1 (nie echte Konten) und die Einbindung der App.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-mail ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-mail" ] && echo ja)"
aus="$(python3 -W ignore "$ROOT/tests/mail_test.py" 2>&1)"
code=$?
assert_eq "mail_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
if command -v node >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  { sed '/^\.pragma/d' "$ROOT/orchard/apps/mail/Zeit.js"; cat "$ROOT/tests/mail_zeit_test.js"; } >"$TMP/z.js"
  assert_eq "Zeit.js: kurze Zeiten, Initialen, Größen" "gut" "$(node "$TMP/z.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – Zeit.js übersprungen"
fi
for f in orchard/mail.qml orchard/apps/mail/Mail.qml menue/orchard-mail.desktop menue/symbole/orchard-mail.svg systemd/orchard-mail.timer systemd/orchard-mail.service; do
  assert_file "$ROOT/$f"
done
assert_eq "orchard-app kennt mail" "ja" "$(grep -q '| mail[ )|]' "$ROOT/bin/orchard-app" && echo ja)"
assert_eq "Menüleiste kennt mail" "ja" "$(grep -q '"mail"' "$ROOT/orchard/module/leiste/teile/TeilAppmenue.qml" && echo ja)"
assert_eq "Vorgaben in standard.json" "ja" "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1]))["mail"]; print("ja" if d["abruf"]==10 and d["bilder"] is False else "nein")' "$ROOT/orchard/standard.json")"
assert_eq "Einstellungen-Zeilen" "ja" "$(grep -q 'w: "mail.abruf"' "$ROOT/orchard/module/einstellungen/Seiten.qml" && echo ja)"
# Welle 10: neue Einstellungen mit Vorgabe und Zeile in den Einstellungen
for w in gruppen listenBild filterLeiste schnellAktionen rueckgaengig schnellantwort einzelTasten; do
  assert_eq "Vorgabe mail.$w" "True" "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["mail"].get(sys.argv[2]))' "$ROOT/orchard/standard.json" "$w")"
  assert_eq "Einstellungszeile mail.$w" "ja" "$(grep -q "w: \"mail.$w\"" "$ROOT/orchard/module/einstellungen/Seiten.qml" && echo ja)"
  assert_eq "App liest mail.$w" "ja" "$(grep -rq "\"mail.$w\"" "$ROOT/orchard/apps/mail" && echo ja)"
done
# Listenzeilen bleiben billig: kein Timer, keine Effekte je Zeile; Schnellaktionen nur per Loader in der überfahrenen Zeile
assert_eq "Zeile ohne Timer/Effekte" "" "$(grep -nE 'Timer|MultiEffect|layer\.enabled|DropShadow' "$ROOT/orchard/apps/mail/Zeile.qml")"
assert_eq "Schnellaktionen per Loader" "ja" "$(grep -q 'active: wurzel.schnell && maus.containsMouse' "$ROOT/orchard/apps/mail/Zeile.qml" && echo ja)"
# Rückgängig: Verschieben wartet eine Frist, beim Schließen geht es trotzdem an den Server
assert_eq "Rückgängig mit Frist" "ja" "$(grep -q 'id: rueckFrist' "$ROOT/orchard/apps/mail/Mail.qml" && grep -q 'orchard-mail verschiebe -' "$ROOT/orchard/apps/mail/Mail.qml" && echo ja)"
# Typo-Skala: Titel und Kleingedrucktes über stufe statt eigener Größen
assert_eq "Typo-Skala in Liste/Lesen/Postfächern" "3" "$(grep -l 'stufe: "titel"' "$ROOT"/orchard/apps/mail/{Liste,Lesen,Postfaecher}.qml | wc -l | tr -d ' ')"
assert_file "$ROOT/orchard/apps/mail/Kuerzel.qml"
# Texte in der App zweisprachig: kein deutscher Text außerhalb von Sprache.t(…) in text:-Zuweisungen
assert_eq "keine fremden Markennamen" "" "$(grep -rniE 'apple|macos|\bios\b|siri' "$ROOT/orchard/apps/mail" "$ROOT/orchard/mail.qml" | head -3)"
finish
