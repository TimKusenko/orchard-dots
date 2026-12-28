#!/usr/bin/env bash
# Prüft die App „Alltag“: Helfer bin/orchard-alltag (Attrappen statt echter Dienste, kein Netz) und den Einbau.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
O="$ROOT/orchard"
assert_eq "orchard-alltag ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-alltag" ] && echo ja)"
aus="$(python3 "$ROOT/tests/alltag_test.py" 2>&1)"
code=$?
assert_eq "alltag_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
aus="$(python3 "$ROOT/tests/alltag_strava_test.py" 2>&1)"
code=$?
assert_eq "alltag_strava_test.py (Attrappe auf 127.0.0.1)" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
aus="$(python3 "$ROOT/tests/alltag_sport_test.py" 2>&1)"
code=$?
assert_eq "alltag_sport_test.py (Pläne, Ziele, GPX, Strecken)" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
aus="$(python3 "$ROOT/tests/alltag_healthbridge_test.py" 2>&1)"
code=$?
assert_eq "alltag_healthbridge_test.py (Empfänger auf 127.0.0.1, TLS, Token)" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
aus="$(python3 "$ROOT/tests/alltag_gesundheit_test.py" 2>&1)"
code=$?
assert_eq "alltag_gesundheit_test.py (Importe mit erfundenen Exporten)" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
if command -v node >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  { sed '/^\.pragma/d' "$O/apps/alltag/plan.js"; cat "$ROOT/tests/alltag_plan_test.js"; } >"$TMP/p.js"
  assert_eq "Tagesplan: Minuten, Uhrzeiten, Spalten, freie Lücken" "gut" "$(node "$TMP/p.js" 2>&1)"
  { sed '/^\.pragma/d' "$O/apps/alltag/gesundheit.js"; cat "$ROOT/tests/alltag_gesundheit_test.js"; } >"$TMP/g.js"
  assert_eq "Gesundheit: Säulen, Mittel, Ziele, Serien, Wochen" "gut" "$(node "$TMP/g.js" 2>&1)"
  { sed '/^\.pragma/d' "$O/apps/alltag/sport.js"; cat "$ROOT/tests/alltag_sport_test.js"; } >"$TMP/s.js"
  assert_eq "Sport: Wochen, Tage, Ziel-Anteil" "gut" "$(node "$TMP/s.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – plan.js übersprungen"
fi
# Aufgaben sind Erinnerungen der Kalender-App, Blöcke Termine im Kalender: nichts doppelt gespeichert.
assert_eq "Aufgaben über orchard-kalender" "ja" "$(grep -q '"kalender", "aufgabe"' "$O/apps/alltag/AufgabenSeite.qml" && echo ja || echo nein)"
assert_eq "Blöcke über orchard-kalender speichere" "ja" "$(grep -q '_kal("speichere"' "$ROOT/bin/orchard-alltag" && echo ja || echo nein)"
assert_eq "Jetzt-Linie nur bei sichtbarer Seite" "1" "$(grep -c 'running: wurzel.visible' "$O/apps/alltag/PlanSeite.qml")"
# Strava: Secret nur über stdin, Tokens nur in orchard-geheim, nur https (oder 127.0.0.1 in Tests)
assert_eq "Strava-Secret über stdin" "1" "$(grep -c 'stravaRuf.rufe(\["orchard-alltag", "strava_verbinde", "-"\], JSON.stringify' "$O/apps/alltag/QuellenSeite.qml")"
assert_eq "Strava nur https oder 127.0.0.1" "1" "$(grep -c 'u.scheme == "https" or (u.scheme == "http" and u.hostname == "127.0.0.1")' "$ROOT/bin/orchard-alltag")"
# Eigene Eigenschaften dürfen keine festen (FINAL) Namen von Item überdecken – sonst lädt die Seite gar nicht.
assert_eq "keine überdeckten Item-Eigenschaften" "" "$(grep -nE 'property [a-z]+ (x|y|z|width|height|visible|opacity|parent|data|state|enabled|scale|rotation|clip)\b *:' "$O"/apps/alltag/*.qml || true)"
# Einbau
for f in alltag.qml apps/alltag/Alltag.qml apps/alltag/HeuteSeite.qml apps/alltag/Seite.qml apps/alltag/Kachel.qml apps/alltag/Eintrag.qml apps/alltag/AufgabenSeite.qml apps/alltag/ProjekteSeite.qml apps/alltag/PlanSeite.qml apps/alltag/Blatt.qml apps/alltag/Feld.qml apps/alltag/plan.js apps/alltag/gesundheit.js apps/alltag/GesundheitSeite.qml apps/alltag/TrainingSeite.qml apps/alltag/QuellenSeite.qml apps/alltag/Balken.qml apps/alltag/Verlauf.qml apps/alltag/Kennzahl.qml apps/alltag/sport.js apps/alltag/Strecke.qml apps/alltag/EinheitZeile.qml apps/alltag/PlanBlatt.qml apps/alltag/ZielBlatt.qml apps/alltag/TrainingBlatt.qml apps/alltag/HealthBridgeBlatt.qml; do
  assert_file "$O/$f"
done
assert_file "$ROOT/menue/orchard-alltag.desktop"
assert_file "$ROOT/menue/symbole/orchard-alltag.svg"
assert_file "$O/bilder/einstellungen/alltag.svg"
assert_eq "orchard-app kennt Alltag" "1" "$(grep -c '| alltag[ )|]' "$ROOT/bin/orchard-app")"
assert_eq "Menüleiste kennt Alltag" "1" "$(grep -c '"alltag"' "$O/module/leiste/teile/TeilAppmenue.qml")"
assert_eq "Alltag nutzt AppFenster" "ja" "$(grep -q 'AppFenster {' "$O/alltag.qml" && echo ja || echo nein)"
std() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d[sys.argv[2]][sys.argv[3]])' "$O/standard.json" "$@"; }
for w in start blockMinuten blockErinnerung tagBeginn planName zielSchritte zielSchlaf zielTraining zielGewicht stravaAuto stravaPort sportUhrzeit hbPort; do
  assert_eq "Vorgabe alltag.$w da" "ja" "$(std alltag "$w" >/dev/null 2>&1 && echo ja || echo nein)"
  assert_eq "Einstellung alltag.$w hat eine Zeile" "ja" "$(grep -q "w: \"alltag.$w\"" "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
done
# Sport: Strecke ohne Kartendienst (keine Kacheln/Adressen aus dem Netz), Hinweis „kein ärztlicher Rat“ beim Plan
assert_eq "Strecke ohne Kartendienst" "" "$(grep -lE 'https?://|tile|Map ?\{' "$O/apps/alltag/Strecke.qml" "$O/apps/alltag/TrainingBlatt.qml" || true)"
assert_eq "Plan-Vorschau zeigt den Hinweis" "1" "$(grep -c 'wurzel.vorschau.hinweis' "$O/apps/alltag/PlanBlatt.qml")"
# Die QML-Engine der Shell kennt Array.flatMap nicht (TypeError zur Laufzeit, in der VM gefunden)
assert_eq "kein flatMap in Alltag" "" "$(grep -rln 'flatMap(' "$O/apps/alltag" || true)"
# Health Bridge: aus per Vorgabe, Socket-Aktivierung (kein Dauerprozess), Leerlauf-Ende, nur Heimnetz, Token, Paket da
assert_file "$ROOT/systemd/orchard-healthbridge.socket"
assert_file "$ROOT/systemd/orchard-healthbridge.service"
assert_eq "Health Bridge: Dienst nur über den Socket" "1" "$(grep -c '^Requires=orchard-healthbridge.socket' "$ROOT/systemd/orchard-healthbridge.service")"
assert_eq "Health Bridge: Socket nicht vom Installer eingeschaltet" "" "$(grep -n 'orchard-healthbridge' "$ROOT/install.sh" || true)"
assert_eq "Health Bridge: prüft Heimnetz beim Annehmen" "1" "$(grep -c 'if not hb_heimnetz(adr\[0\]):' "$ROOT/bin/orchard-alltag")"
assert_eq "Health Bridge: Token zeitkonstant verglichen" "1" "$(grep -c 'secrets.compare_digest(self.headers.get("X-Ingest-Token", ""), tok)' "$ROOT/bin/orchard-alltag")"
assert_eq "Health Bridge: qrencode in der Paketliste" "1" "$(grep -c '^qrencode ' "$ROOT/packages/pacman.txt")"
assert_eq "Health Bridge: Status-Abfrage nur bei offenem Blatt" "1" "$(grep -c 'running: wurzel.offen && wurzel.startZuletzt' "$O/apps/alltag/HealthBridgeBlatt.qml")"
# Wetter wird nur angefordert, solange „Heute“ zu sehen ist, und wieder abgemeldet.
assert_eq "Wetter nur bei Bedarf" "1" "$(grep -c 'Wetter.gebraucht += an ? 1 : -1' "$O/apps/alltag/HeuteSeite.qml")"
assert_eq "Wetter beim Schließen abmelden" "1" "$(grep -c 'Component.onDestruction: _wetter(false)' "$O/apps/alltag/HeuteSeite.qml")"
assert_eq "UI-Texte zweisprachig" "" "$(grep -rhoE 'text: \"[A-ZÄÖÜ][a-zäöüß]+' "$O/apps/alltag" "$O/alltag.qml" | head -3)"
# Anbieter dürfen beim Importieren/Verbinden als Text genannt werden, aber nicht in Bezeichnern.
assert_eq "keine fremden Marken in Bezeichnern" "" "$(grep -rhoiE '(id:|property [a-z]+|function) +[a-z]*(apple|iphone|ios|macos|siri)[a-z]*' "$O/apps/alltag" "$O/alltag.qml" | head -3)"
finish
