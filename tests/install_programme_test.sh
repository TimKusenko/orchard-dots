#!/usr/bin/env bash
# Prüft install.sh: Programme, Sprache und Stil. Aufgeteilt, damit die Teile gleichzeitig laufen können.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/install-aufbau.sh
. "$ROOT/tests/install-aufbau.sh"

# --- Programme: --apps, --ja ohne --apps, --keine-apps, Menü ------------------------
unset RUN_SCRIPT # oben für den curl-Start gesetzt
# Alle Stub-Aufrufe, die eines der auswählbaren Programme installieren.
app_installs() { log_count "$1" '^\(sudo pacman\|yay\) -S.* \(firefox\|google-chrome\|chromium\)'; }
H="$TMP/h-apps"
make_home "$H"
run_install "$H" --ja --ohne-bilder --apps firefox,chrome
assert_eq "--apps: Exit 0" "0" "$RC"
assert_eq "--apps: firefox per sudo pacman (ohne Rückfrage wegen --ja)" "1" "$(log_count "$H" "^sudo pacman -S --needed --noconfirm firefox$")"
assert_eq "--apps: google-chrome per yay" "1" "$(log_count "$H" "^yay -S --needed --noconfirm google-chrome$")"
assert_eq "--apps: Reihenfolge Sicherung → Pakete → Programme" "tar -czf,sudo pacman,sudo pacman," \
  "$(grep -E '^(tar -c|sudo pacman)' "$H.log" | cut -d' ' -f1-2 | tr '\n' ',')"
assert_eq "--apps: Programme nach den Basis-Paketen" "firefox" "$(grep '^sudo pacman' "$H.log" | tail -n1 | sed 's/.* //')"
assert_eq "--apps: orchard-apps verteilt und ausführbar" "ja" "$([ -x "$H/.local/bin/orchard-apps" ] && echo ja || echo nein)"
assert_eq "--apps: orchard-apps steht in .orchard-ziele" "1" "$(cat "$H"/.local/share/orchard-dots-backup/*/.orchard-ziele | grep -cx '.local/bin/orchard-apps')"
run_uninstall "$H"
assert_eq "--apps: uninstall Exit 0" "0" "$RC"
assert_not_file "$H/.local/bin/orchard-apps"

H="$TMP/h-apps-ja"
make_home "$H"
run_install "$H" --ja --ohne-bilder
assert_eq "--ja ohne --apps: Exit 0" "0" "$RC"
assert_eq "--ja ohne --apps: keine Programme" "0" "$(app_installs "$H")"
assert_eq "--ja ohne --apps: Hinweis auf orchard-apps" "ja" "$(has "$OUT" "/.local/bin/orchard-apps")"

# Fake-TTY: install.sh liest die erste Zeile (j). Das Menü öffnet die Datei neu, liest
# also erst „j“ (ungültig → fragt noch einmal), dann „1“ (Firefox) und „j“.
printf 'j\n1\nj\n' >"$TMP/antwort-menue"
H="$TMP/h-apps-menue"
make_home "$H"
RUN_TTY="$TMP/antwort-menue" run_install "$H" --ohne-bilder
assert_eq "Menü im Installer: Exit 0" "0" "$RC"
assert_eq "Menü im Installer: firefox installiert" "1" "$(log_count "$H" "^sudo pacman -S --needed firefox$")"
for opt in --keine-apps --no-apps; do
  H="$TMP/h-apps$opt"
  make_home "$H"
  RUN_TTY="$TMP/antwort-menue" run_install "$H" --ohne-bilder "$opt"
  assert_eq "$opt: Exit 0" "0" "$RC"
  assert_eq "$opt: keine Programme" "0" "$(app_installs "$H")"
  assert_eq "$opt: kein Menü" "nein" "$(has "$OUT" "Firefox")"
done

# Scheitern oder Ablehnen der Programme bricht die Installation nie ab.
printf 'j\n1\nn\n' >"$TMP/antwort-menue-nein"
H="$TMP/h-apps-nein"
make_home "$H"
RUN_TTY="$TMP/antwort-menue-nein" run_install "$H"
assert_eq "Programme abgelehnt: Exit 0" "0" "$RC"
assert_eq "Programme abgelehnt: nichts installiert" "0" "$(app_installs "$H")"
assert_eq "Programme abgelehnt: Bilder kommen trotzdem dran" "ja" "$([ "$(log_count "$H" "^curl")" -gt 0 ] && echo ja || echo nein)"
assert_eq "Programme abgelehnt: Schlusstext" "ja" "$(has "$OUT" "Fertig!")"
# Unbekannte id: Abbruch beim Plan, vor jeder Änderung (auch im Probelauf), mit Hinweis zur Liste.
H="$TMP/h-apps-unbekannt"
make_home "$H"
vorher="$(snapshot "$H")"
for liste in gibtsnicht firefox,gibtsnicht ","; do
  for opt in --ja --dry-run; do
    run_install "$H" "$opt" --apps "$liste"
    assert_eq "unbekanntes Programm [$liste $opt]: Exit 2" "2" "$RC"
    assert_eq "unbekanntes Programm [$liste $opt]: Hinweis zur Liste" "ja" "$(has "$OUT" "orchard-apps --liste")"
    assert_eq "unbekanntes Programm [$liste $opt]: kein Plan" "nein" "$(has "$OUT" "Orchard-Installation")"
  done
done
run_install "$H" --ja --apps firefox,gibtsnicht
assert_eq "unbekanntes Programm: wird genannt" "ja" "$(has "$OUT" "Unbekanntes Programm: gibtsnicht")"
ORCHARD_LANG=en run_install "$H" --yes --apps gibtsnicht
assert_eq "unbekanntes Programm: englisch" "ja ja" "$(has "$OUT" "Unknown app: gibtsnicht") $(has "$OUT" "orchard-apps --list")"
assert_eq "unbekanntes Programm: Dateibaum unverändert" "$vorher" "$(snapshot "$H")"
assert_eq "unbekanntes Programm: nichts installiert" "0" "$(log_count "$H" "^sudo")"
# Scheitert die Installation eines Programms später, läuft der Rest weiter.
H="$TMP/h-apps-scheitert"
make_home "$H"
STUB_SUDO_FAIL=firefox run_install "$H" --ja --apps firefox
assert_eq "Programm scheitert: Exit 0" "0" "$RC"
assert_eq "Programm scheitert: Hinweis" "ja" "$(has "$OUT" "Nicht alle Programme wurden installiert")"
assert_eq "Programm scheitert: Bilder kommen trotzdem dran" "ja" "$([ "$(log_count "$H" "^curl")" -gt 0 ] && echo ja || echo nein)"
assert_eq "Programm scheitert: Schlusstext" "ja" "$(has "$OUT" "Fertig!")"
# yay fehlt (Caelestia ist schon da): Installation läuft durch, Hinweis zum AUR.
H="$TMP/h-apps-noyay"
make_home "$H"
RUN_PATH="$NOYAY" run_install "$H" --ja --ohne-bilder --apps chrome,firefox
assert_eq "Programme ohne yay: Exit 0" "0" "$RC"
assert_eq "Programme ohne yay: kein Werkzeug fehlt im Test-PATH" "" "$(printf '%s\n' "$OUT" | grep -iE 'command not found|No such file')"
assert_eq "Programme ohne yay: Hinweis" "ja" "$(has "$OUT" "Nicht alle Programme wurden installiert")"
assert_eq "Programme ohne yay: firefox installiert" "1" "$(log_count "$H" "^sudo pacman -S --needed --noconfirm firefox$")"
assert_eq "Programme ohne yay: Schlusstext" "ja" "$(has "$OUT" "Fertig!")"

# --dry-run nennt die Programme nur; die Option überlebt den Neustart aus dem Klon.
H="$TMP/h-apps-dry"
make_home "$H"
vorher="$(snapshot "$H")"
run_install "$H" --dry-run --apps firefox
assert_eq "--dry-run --apps: Exit 0" "0" "$RC"
assert_eq "--dry-run --apps: nennt das Programm" "ja" "$(has "$OUT" "firefox")"
assert_eq "--dry-run --apps: nichts installiert" "0" "$(log_count "$H" "-S")"
assert_eq "--dry-run --apps: Dateibaum unverändert" "$vorher" "$(snapshot "$H")"
run_install "$H" --dry-run
assert_eq "--dry-run: kündigt die Auswahl an" "ja" "$(has "$OUT" "Auswahlmenü")"
run_install "$H" --dry-run --keine-apps
assert_eq "--dry-run --keine-apps: keine Auswahl" "nein" "$(has "$OUT" "Auswahlmenü")"
OUT="$(cd "$TMP" && PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" ORCHARD_ARCH_RELEASE="$ARCH" ORCHARD_TTY="$TMP/kein-tty" \
  STUB_LOG="$H.log" STUB_INSTALLED="$H.pakete" STUB_GIT_SRC="$REPO" \
  bash -c "$(cat "$REPO/install.sh")" install.sh --dry-run --apps firefox 2>&1 </dev/null)"
assert_eq "curl + --apps: Wert kommt im Klon an" "ja" "$(has "$OUT" "firefox")"

# Falscher Aufruf: Abbruch vor jeder Änderung.
H="$TMP/h-apps-falsch"
make_home "$H"
vorher="$(snapshot "$H")"
for falsch in "--apps" "--apps --ja" "--apps firefox --keine-apps"; do
  # shellcheck disable=SC2086 # in einzelne Optionen zerlegen ist gewollt
  run_install "$H" $falsch
  assert_eq "falscher Aufruf '$falsch': Exit 64" "64" "$RC"
done
assert_eq "falscher Aufruf: Dateibaum unverändert" "$vorher" "$(snapshot "$H")"

# --- Englisch: ganzer Ablauf ohne deutsche Reste --------------------------------------
deutsche_reste() { printf '%s\n' "$1" | grep -E 'ä|ö|ü|ß|Ä|Ö|Ü|„|Hinweis|Fehler|Sicherung|Pakete'; }
H="$TMP/h-en"
mkdir -p "$H"
echo y >"$TMP/antwort-y"
export ORCHARD_LANG=en
run_install "$H" --dry-run
assert_eq "en: --dry-run Meldung" "ja" "$(has "$OUT" "Dry run – nothing changed")"
assert_eq "en: --dry-run ohne deutsche Reste" "" "$(deutsche_reste "$OUT")"
RUN_TTY="$TMP/antwort-y" run_install "$H"
assert_eq "en: Exit 0" "0" "$RC"
assert_eq "en: Frage" "ja" "$(has "$OUT" "Continue? [y/N]")"
assert_eq "en: Schlusstext" "ja" "$(has "$OUT" "Done!")"
assert_eq "en: install ohne deutsche Reste" "" "$(deutsche_reste "$OUT")"
run_uninstall "$H"
assert_eq "en: uninstall Meldung" "ja" "$(has "$OUT" "Orchard has been removed.")"
assert_eq "en: uninstall ohne deutsche Reste" "" "$(deutsche_reste "$OUT")"
RUN_UID=0 run_install "$H" --ja
assert_eq "en: root Exit 1" "1" "$RC"
assert_eq "en: root Meldung" "ja" "$(has "$OUT" "Error: Please do not run this as root")"
export ORCHARD_LANG=de

# --- Sicherung einer vorhandenen Zieldatei scheitert: Meldung in beiden Sprachen ----------
for sp in de en; do
  H="$TMP/h-ziel-unlesbar-$sp"
  make_home "$H"
  mkdir -p "$H/.local/bin"
  echo meins >"$H/.local/bin/orchard-wallpapers"
  chmod 000 "$H/.local/bin/orchard-wallpapers"
  ORCHARD_LANG=$sp run_install "$H" --ja --ohne-bilder
  chmod 644 "$H/.local/bin/orchard-wallpapers"
  if [ "$sp" = de ]; then
    soll="Fehler: Sicherung von ~/.local/bin/orchard-wallpapers fehlgeschlagen – es wurden keine Orchard-Dateien verteilt."
  else
    soll="Error: Backing up ~/.local/bin/orchard-wallpapers failed – no Orchard files were copied."
  fi
  assert_eq "Ziel unlesbar ($sp): Exit 1" "1" "$RC"
  assert_eq "Ziel unlesbar ($sp): Meldung" "ja" "$(has "$OUT" "$soll")"
  assert_eq "Ziel unlesbar ($sp): Datei unverändert" "meins" "$(cat "$H/.local/bin/orchard-wallpapers")"
  assert_not_file "$H/.config/quickshell/caelestia"
  assert_eq "Ziel unlesbar ($sp): hypr-vars.lua unverändert" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua")"
done

# --- Hinweis „später mit orchard-apps“ funktioniert wörtlich, egal wo der Checkout liegt ----
befehl_aus() { printf '%s\n' "$OUT" | sed -n 's/^.*auswählen mit: //p; s/^.*erneut versuchen mit: \(.*orchard-apps\)$/\1/p' | head -n1; }
H="$TMP/h-hinweis"
make_home "$H"
WOANDERS="$TMP/mein 'repo' \$x"
cp -R "$REPO" "$WOANDERS"
for args in "" "--apps firefox"; do
  # shellcheck disable=SC2086 # in einzelne Optionen zerlegen ist gewollt
  STUB_SUDO_FAIL=firefox RUN_SCRIPT="$WOANDERS/install.sh" run_install "$H" --ja --ohne-bilder $args
  befehl="$(befehl_aus)"
  assert_eq "Checkout woanders [$args]: Hinweis nennt ORCHARD_REPO" "ja" "$(has "$befehl" "ORCHARD_REPO=")"
  aus="$(PATH="$STUBS:$PATH" HOME="$H" STUB_LOG="$H.log" bash -c "$befehl --liste" 2>&1 </dev/null)"
  assert_eq "Checkout woanders [$args]: Befehl aus dem Hinweis läuft" "0 ja" "$? $(has "$aus" "Firefox")"
done
H="$TMP/h-hinweis-standard"
make_home "$H"
mkdir -p "$H/.local/share"
cp -R "$REPO" "$H/.local/share/orchard-dots"
RUN_SCRIPT="$H/.local/share/orchard-dots/install.sh" run_install "$H" --ja --ohne-bilder
assert_eq "Standardort: Hinweis kurz" "$(printf '%s' '~')/.local/bin/orchard-apps" "$(befehl_aus)"
run_uninstall "$H"
assert_eq "uninstall: Programme bleiben" "ja" "$(has "$OUT" "Mit orchard-apps installierte Programme bleiben ebenfalls.")"
ORCHARD_LANG=en run_install "$H" --ja --ohne-bilder
ORCHARD_LANG=en run_uninstall "$H"
assert_eq "en: uninstall: Programme bleiben" "ja" "$(has "$OUT" "Apps installed with orchard-apps stay as well.")"

# --- Apple-Stil: nach dem Verteilen angewendet, uninstall gibt alles genau zurück -------
# Alles im Home außer den Sicherungen und leeren Ordnern.
stand() {
  (cd "$1" && find . -path ./.local/share/orchard-dots-backup -prune -o \( -type f -o -type l \) -exec cksum {} + | LC_ALL=C sort)
}
stil_von() { jq -r '.appearance.font.clock // "keiner"' "$1/.config/caelestia/shell.json" 2>/dev/null; }
H="$TMP/h-stil"
make_home "$H"
echo "return {}" >"$H/.config/caelestia/hypr-vars.lua"
mkdir -p "$H/.local/state/caelestia"
echo '{"name":"gruvbox","flavour":"hard","mode":"dark","variant":"tonalspot","colours":{}}' >"$H/.local/state/caelestia/scheme.json"
vorher="$(stand "$H")"
run_install "$H" --dry-run
assert_eq "Stil: Probelauf nennt ihn" "ja" "$(has "$OUT" "Stil: apple")"
assert_eq "Stil: Probelauf ändert nichts" "$vorher" "$(stand "$H")"
run_install "$H" --ja --ohne-bilder
assert_eq "Stil: Exit 0" "0" "$RC"
assert_eq "Stil: angewendet, Eigenes bleibt" "Inter 1" "$(stil_von "$H") $(jq .meins "$H/.config/caelestia/shell.json")"
assert_eq "Stil: Meldung" "ja" "$(has "$OUT" "Stil apple ist aktiv")"
assert_eq "Stil: Farben gesetzt" "$H/.local/share/orchard-style/schemes/apple" "$(jq -r .name "$H/.local/state/caelestia/scheme.json")"
assert_eq "Stil: hypr-vars.lua eingesetzt" "1" "$(grep -c '^local leistung' "$H/.config/caelestia/hypr-vars.lua")"
assert_file "$H/.local/bin/orchard-style"
# Später von Hand geändert: weder Sync noch erneute Installation überschreiben das.
jq '.appearance.font.clock = "Meine"' "$H/.config/caelestia/shell.json" >"$H/x" && mv "$H/x" "$H/.config/caelestia/shell.json"
echo "-- von mir" >>"$H/.config/caelestia/hypr-vars.lua"
ORCHARD_REPO="$REPO" ORCHARD_TARGET="$H" bash "$REPO/dev/sync.sh" >/dev/null 2>&1
assert_eq "Stil: Sync lässt ihn stehen" "Meine -- von mir" "$(stil_von "$H") $(tail -n1 "$H/.config/caelestia/hypr-vars.lua")"
sleep 1
run_install "$H" --ja --ohne-bilder
assert_eq "Stil: erneute Installation überschreibt nichts" "0 Meine -- von mir" "$RC $(stil_von "$H") $(tail -n1 "$H/.config/caelestia/hypr-vars.lua")"
run_install "$H" --ja --ohne-bilder --style apple
assert_eq "Stil: --style apple setzt ihn ausdrücklich neu" "0 Inter" "$RC $(stil_von "$H")"
run_uninstall "$H" --dry-run
assert_eq "Stil: uninstall --dry-run ändert nichts" "0 Inter" "$RC $(stil_von "$H")"
run_uninstall "$H"
assert_eq "Stil: uninstall Exit 0" "0" "$RC"
assert_eq "Stil: uninstall stellt den Stand davor genau her" "$vorher" "$(stand "$H")"
assert_eq "Stil: eigene hypr-vars.lua liegt in der Ablage" "-- von mir" "$(tail -n1 "$H"/.local/share/orchard-dots-backup/stil-*/hypr-vars.lua 2>/dev/null)"

# --- Stil auf leerem Home: uninstall räumt alles weg ---
H="$TMP/h-stil-leer"
mkdir -p "$H"
run_install "$H" --ja --ohne-bilder
assert_eq "Stil leer: angewendet" "0 Inter" "$RC $(stil_von "$H")"
run_uninstall "$H"
assert_eq "Stil leer: nur Caelestias hypr/ bleibt" "0 ./.config/hypr/hyprland.lua" "$RC $(stand "$H" | awk '{print $3}')"

# --- --kein-stil, abgewählter Stil ---
for opt in --kein-stil --no-style; do
  H="$TMP/h$opt"
  make_home "$H"
  run_install "$H" --ja --ohne-bilder "$opt"
  assert_eq "$opt: kein Stil" "0 keiner nein" "$RC $(stil_von "$H") $([ -e "$H/.config/caelestia/.orchard-stil" ] && echo ja || echo nein)"
done
run_install "$H" --ja --ohne-bilder
assert_eq "nach --no-style: spätere Installation wendet ihn nicht an" "0 keiner" "$RC $(stil_von "$H")"
run_install "$H" --ja --ohne-bilder --stil apple
assert_eq "nach --no-style: --stil apple schon" "0 Inter" "$RC $(stil_von "$H")"
HOME="$H" PATH="$STUBS:$PATH" STUB_LOG="$H.log" bash "$H/.local/bin/orchard-style" standard >/dev/null 2>&1
run_install "$H" --ja --ohne-bilder
assert_eq "abgewählt mit standard: bleibt abgewählt" "0 keiner" "$RC $(stil_von "$H")"
run_uninstall "$H"
assert_not_file "$H/.local/share/orchard-style"

# --- falsche Angaben ---
H="$TMP/h-stil-falsch"
make_home "$H"
vorher="$(stand "$H")"
for opts in "--stil" "--stil --ja" "--stil gibtsnicht --ja" "--stil ../x --ja" "--stil apple --kein-stil --ja"; do
  # shellcheck disable=SC2086 # absichtlich in Wörter geteilt
  run_install "$H" $opts
  assert_eq "install.sh $opts: Exit 64, nichts geändert" "64 $vorher" "$RC $(stand "$H")"
done

# --- Stil scheitert: Installation läuft weiter ---
H="$TMP/h-stil-kaputt"
make_home "$H"
echo '{"kaputt":' >"$H/.config/caelestia/shell.json"
run_install "$H" --ja --ohne-bilder
assert_eq "Stil scheitert: Installation fertig, mit Hinweis" "0 ja ja" "$RC $(has "$OUT" "Fertig!") $(has "$OUT" "Hinweis: Der Stil apple")"
assert_eq "Stil scheitert: shell.json unverändert" '{"kaputt":' "$(cat "$H/.config/caelestia/shell.json")"

# --- uninstall ohne orchard-style: abbrechen, statt die Sicherung des Stils zu löschen ---
H="$TMP/h-stil-ohne"
make_home "$H"
run_install "$H" --ja --ohne-bilder
mv "$REPO/home/.local/bin/orchard-style" "$TMP/weg"
rm -f "$H/.local/bin/orchard-style"
run_uninstall "$H"
assert_eq "uninstall ohne orchard-style: Exit 1" "1" "$RC"
assert_file "$H/.config/caelestia/.orchard-stil/vorher/shell.json"
mv "$TMP/weg" "$REPO/home/.local/bin/orchard-style"
run_uninstall "$H"
assert_eq "uninstall danach: Stand davor" '0 {"meins":1}' "$RC $(cat "$H/.config/caelestia/shell.json")"

# --- Sync und Stil schon vor der ersten Installation ---
H="$TMP/h-stil-sync"
mkdir -p "$H/.config/hypr"
echo 'require("hypr-vars") -- /.config/caelestia/' >"$H/.config/hypr/hyprland.lua"
ORCHARD_REPO="$REPO" ORCHARD_TARGET="$H" bash "$REPO/dev/sync.sh" >/dev/null 2>&1
HOME="$H" ORCHARD_REPO="$REPO" PATH="$STUBS:$PATH" STUB_LOG="$H.log" bash "$H/.local/bin/orchard-style" apple >/dev/null 2>&1
assert_eq "Sync+Stil vorher: aktiv" "Inter" "$(stil_von "$H")"
run_install "$H" --ja --ohne-bilder
run_uninstall "$H"
assert_eq "Sync+Stil vorher: uninstall räumt die Einstellungen weg" "0 " "$RC $(stand "$H" | awk '{print $3}' | grep -E 'shell\.json|tokens|hypr-vars|scheme|orchard-stil|share/orchard-style')"

# --- eigene Änderung, Stil erneut gesetzt, dann uninstall: Änderung liegt in der Ablage ---
H="$TMP/h-stil-zweimal"
make_home "$H"
run_install "$H" --ja --ohne-bilder
jq '.danach = 1' "$H/.config/caelestia/shell.json" >"$H.x" && mv "$H.x" "$H/.config/caelestia/shell.json"
run_install "$H" --ja --ohne-bilder --stil apple
run_uninstall "$H"
assert_eq "uninstall nach zweimal Stil: Exit 0, altes shell.json" '0 {"meins":1}' "$RC $(cat "$H/.config/caelestia/shell.json")"
assert_eq "uninstall nach zweimal Stil: Änderung in der Ablage, genannt" "1 ja" \
  "$(jq .danach "$H"/.local/share/orchard-dots-backup/stil-*/shell.json 2>/dev/null) $(has "$OUT" "orchard-dots-backup/stil-")"

# --- Stil beim ersten Mal unterbrochen: die nächste Installation vollendet ihn ---
H="$TMP/h-stil-unterbrochen"
make_home "$H"
mkdir -p "$H/.local/state/caelestia"
chmod 555 "$H/.local/state/caelestia"
run_install "$H" --ja --ohne-bilder
chmod 755 "$H/.local/state/caelestia"
assert_eq "Stil unterbrochen: Installation läuft weiter" "0 ja" "$RC $(has "$OUT" "nicht vollständig angewendet")"
run_install "$H" --ja --ohne-bilder
assert_eq "Stil unterbrochen: nächste Installation vollendet ihn" "0 apple ja" \
  "$RC $(cat "$H/.config/caelestia/.orchard-stil/stil" 2>/dev/null) $([ -f "$H/.local/state/caelestia/scheme.json" ] && echo ja || echo nein)"
assert_eq "Stil unterbrochen: Sicherung ist das Original" '{"meins":1}' "$(cat "$H/.config/caelestia/.orchard-stil/vorher/shell.json")"

# --- zuruecksetzen.sh holt auch die Farben zurück (sie liegen nicht in ~/.config) ---
H="$TMP/h-stil-reset"
make_home "$H"
Z="$H/.local/state/caelestia"
mkdir -p "$Z"
echo '{"name":"nord","mode":"dark"}' >"$Z/scheme.json"
run_install "$H" --ja --ohne-bilder
echo apple-farben >"$Z/sequences.txt"
reset() {
  OUT="$(PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" STUB_LOG="$H.log" bash "$REPO/zuruecksetzen.sh" "$@" 2>&1 </dev/null)"
  RC=$?
}
reset --dry-run
assert_eq "zuruecksetzen: Plan nennt beide Farbdateien" "0 ja ja" "$RC $(has "$OUT" "caelestia/scheme.json") $(has "$OUT" "sequences.txt")"
reset --ja
assert_eq "zuruecksetzen: Exit 0" "0" "$RC"
assert_eq "zuruecksetzen: alte Farben und shell.json" '{"name":"nord","mode":"dark"} {"meins":1}' \
  "$(cat "$Z/scheme.json") $(cat "$H/.config/caelestia/shell.json")"
assert_eq "zuruecksetzen: nichts gelöscht" "1 apple-farben" "$(find "$Z" -name 'scheme.json.vor-zuruecksetzen-*' | wc -l | tr -d ' ') $(cat "$Z"/sequences.txt.vor-zuruecksetzen-* 2>/dev/null)"
assert_not_file "$Z/sequences.txt"
assert_eq "zuruecksetzen: Befehl für die Terminalfarben" "ja" "$(has "$OUT" "caelestia scheme set -m dark")"
reset --dry-run
assert_eq "zuruecksetzen ohne Stil: Plan nennt keine Farben" "0 nein" "$RC $(has "$OUT" "scheme.json")"

H="$TMP/h-stil-reset-leer"
make_home "$H"
Z="$H/.local/state/caelestia"
run_install "$H" --ja --ohne-bilder
echo apple-farben >"$Z/sequences.txt"
reset --ja
assert_eq "zuruecksetzen, vorher keine Farben: beide Dateien zur Seite, kein Befehl nötig" "0 2 nein" \
  "$RC $(find "$Z" -name '*.vor-zuruecksetzen-*' | wc -l | tr -d ' ') $(has "$OUT" "caelestia scheme set")"
assert_not_file "$Z/scheme.json"

finish
