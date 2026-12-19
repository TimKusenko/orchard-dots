#!/usr/bin/env bash
# Prüft install.sh: eigene Änderungen, Firefox, Abbrüche und Rechte. Aufgeteilt, damit die Teile gleichzeitig laufen können.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/install-aufbau.sh
. "$ROOT/tests/install-aufbau.sh"

# --- uninstall.sh: eigene Änderungen an Shell-Ordner und Werkzeugen kommen in die Ablage -----------
run_reset() { PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$1" STUB_LOG="$1.log" bash "$REPO/zuruecksetzen.sh" --ja >/dev/null 2>&1 </dev/null; }
ablagen() { find "$1/.local/share/orchard-dots-backup" -maxdepth 1 -name 'entfernt-*' | wc -l | tr -d ' '; }
QSREL=.config/quickshell/caelestia
ABREL=.local/share/orchard-dots-backup

H="$TMP/h-eigen-1" # install → reset → eigener Ordner → uninstall
make_home "$H"
run_install "$H" --ja --ohne-bilder
run_reset "$H"
mkdir -p "$H/$QSREL"
echo "// eigen" >"$H/$QSREL/shell.qml"
run_uninstall "$H"
assert_eq "eigener Ordner nach reset: Exit 0" "0" "$RC"
assert_eq "eigener Ordner nach reset: liegt in der Ablage" "// eigen" "$(cat "$H/$ABREL"/entfernt-*/caelestia/shell.qml 2>/dev/null)"
assert_eq "eigener Ordner nach reset: Ort genannt" "ja" "$(has "$OUT" "$(echo "$H/$ABREL"/entfernt-*): caelestia")"
assert_not_file "$H/$QSREL"

H="$TMP/h-eigen-2" # eigener Ordner vor Orchard → install → reset → geändert → uninstall
make_home "$H"
mkdir -p "$H/$QSREL"
echo "// alt" >"$H/$QSREL/shell.qml"
run_install "$H" --ja --ohne-bilder
run_reset "$H"
echo "// neu" >>"$H/$QSREL/shell.qml"
run_uninstall "$H"
assert_eq "eigener Ordner geändert: Fassung von davor zurück" "// alt" "$(cat "$H/$QSREL/shell.qml")"
assert_eq "eigener Ordner geändert: neue Fassung in der Ablage" "// neu" "$(tail -n1 "$H/$ABREL"/entfernt-*/caelestia/shell.qml 2>/dev/null)"

H="$TMP/h-eigen-2b" # ebenso, aber nach dem reset unverändert: keine Ablage
make_home "$H"
mkdir -p "$H/$QSREL"
echo "// alt" >"$H/$QSREL/shell.qml"
run_install "$H" --ja --ohne-bilder
run_reset "$H"
run_uninstall "$H"
assert_eq "eigener Ordner unverändert: zurück, keine Ablage" "// alt 0" "$(cat "$H/$QSREL/shell.qml") $(ablagen "$H")"

H="$TMP/h-eigen-3" # install → mine.qml → uninstall
make_home "$H"
run_install "$H" --ja --ohne-bilder
echo "// mine" >"$H/$QSREL/mine.qml"
vorher="$(snapshot "$H")"
run_uninstall "$H" --dry-run
assert_eq "mine.qml: Probelauf nennt die Ablage" "ja" "$(has "$OUT" "orchard-dots-backup/entfernt-")"
assert_eq "mine.qml: Probelauf ändert nichts" "$vorher" "$(snapshot "$H")"
ORCHARD_LANG=en run_uninstall "$H" --dry-run
assert_eq "mine.qml: englische Meldung" "ja" "$(has "$OUT" "differs from Orchard's version, kept in")"
run_uninstall "$H"
assert_eq "mine.qml: liegt in der Ablage" "// mine" "$(cat "$H/$ABREL"/entfernt-*/caelestia/mine.qml 2>/dev/null)"
assert_not_file "$H/$QSREL"

H="$TMP/h-eigen-0" # unverändert; build/, .git und .DS_Store zählen nicht
make_home "$H"
run_install "$H" --ja --ohne-bilder
mkdir -p "$H/$QSREL/build" "$H/$QSREL/.git"
echo x >"$H/$QSREL/build/x"
echo x >"$H/$QSREL/.git/x"
touch "$H/$QSREL/.DS_Store"
run_uninstall "$H"
assert_eq "Shell unverändert: keine Ablage" "0 0" "$RC $(ablagen "$H")"
assert_not_file "$H/$QSREL"

H="$TMP/h-eigen-bin" # geänderte Werkzeuge, fremder Ordner-Link, geänderte Sicherung .vor-orchard
make_home "$H"
run_install "$H" --ja --ohne-bilder
echo "# mein Zusatz" >>"$H/.local/bin/orchard-apps"
rm -rf "${H:?}/$QSREL"
mkdir -p "$TMP/fremd-shell"
echo "// fremd" >"$TMP/fremd-shell/shell.qml"
ln -s "$TMP/fremd-shell" "$H/$QSREL"
echo "eigenes" >"$H/.config/caelestia/orchard.json.vor-orchard"
run_uninstall "$H"
assert_eq "Werkzeug geändert: in der Ablage" "# mein Zusatz" "$(tail -n1 "$H/$ABREL"/entfernt-*/orchard-apps 2>/dev/null)"
assert_eq "nur Geändertes in der Ablage" "caelestia orchard-apps orchard.json.vor-orchard" "$(find "$H/$ABREL"/entfernt-* -mindepth 1 -maxdepth 1 2>/dev/null | sed 's|.*/||' | sort | tr '\n' ' ' | sed 's/ $//')"
assert_eq "eigener Link: Link in der Ablage, Ziel unberührt" "$TMP/fremd-shell // fremd" "$(readlink "$H/$ABREL"/entfernt-*/caelestia) $(cat "$TMP/fremd-shell/shell.qml")"
assert_not_file "$H/.local/bin/orchard-apps"

H="$TMP/h-eigen-ohne-repo" # shell/ fehlt im Repo: nichts zum Vergleichen, also aufheben
make_home "$H"
run_install "$H" --ja --ohne-bilder
mv "$REPO/shell" "$TMP/shell-weg"
run_uninstall "$H"
mv "$TMP/shell-weg" "$REPO/shell"
assert_eq "shell/ fehlt im Repo: Ordner in der Ablage" "// shell" "$(cat "$H/$ABREL"/entfernt-*/caelestia/shell.qml 2>/dev/null)"

H="$TMP/h-eigen-ablage-kaputt" # Ablage lässt sich nicht anlegen: nichts löschen
make_home "$H"
run_install "$H" --ja --ohne-bilder
echo "// mine" >"$H/$QSREL/mine.qml"
chmod 500 "$H/$ABREL"
run_uninstall "$H"
chmod 700 "$H/$ABREL"
assert_eq "Ablage scheitert: Exit 1, Datei noch da" "1 // mine" "$RC $(cat "$H/$QSREL/mine.qml" 2>/dev/null)"

# --- Firefox: user.js und userChrome.css werden vor caelestia install aufgehoben --------------------
FF=.mozilla/firefox/ab12.default-release
firefox_home() {
  mkdir -p "$1/$FF/chrome" "$1/.config/mozilla/firefox/cd34.default"
  echo "// mein user.js" >"$1/$FF/user.js"
  echo "/* mein css */" >"$1/$FF/chrome/userChrome.css"
  echo "// xdg" >"$1/.config/mozilla/firefox/cd34.default/user.js"
  echo "geheim" >"$1/.config/mozilla/firefox/cd34.default/logins.json"
}
H="$TMP/h-firefox"
firefox_home "$H"
run_install "$H" --ja --ohne-bilder
assert_eq "Firefox: Exit 0" "0" "$RC"
FB="$(echo "$H/$ABREL"/firefox-*)"
assert_eq "Firefox: Stub hat user.js ersetzt" "// caelestia" "$(cat "$H/$FF/user.js")"
assert_eq "Firefox: user.js gesichert" "// mein user.js" "$(cat "$FB/$FF/user.js" 2>/dev/null)"
assert_eq "Firefox: userChrome.css gesichert" "/* mein css */" "$(cat "$FB/$FF/chrome/userChrome.css" 2>/dev/null)"
assert_eq "Firefox: auch aus ~/.config/mozilla" "// xdg" "$(cat "$FB/.config/mozilla/firefox/cd34.default/user.js" 2>/dev/null)"
assert_eq "Firefox: sonst nichts kopiert" "3" "$(find "$FB" -type f 2>/dev/null | wc -l | tr -d ' ')"
assert_eq "Firefox: Ort genannt" "ja" "$(has "$OUT" "$FB")"
assert_eq "Firefox: Profil in ~/.config/mozilla nicht in der Vollsicherung" "nein" \
  "$(has "$(tar -tzf "$H/$ABREL"/komplett-ursprung-*.tar.gz </dev/null)" "mozilla")"
run_install "$H" --ja --ohne-bilder
assert_eq "Firefox: nur vor caelestia install" "1" "$(find "$H/$ABREL" -maxdepth 1 -name 'firefox-*' | wc -l | tr -d ' ')"
for sp in de en; do
  H="$TMP/h-firefox-kaputt-$sp"
  firefox_home "$H"
  chmod 000 "$H/$FF/user.js"
  ORCHARD_LANG=$sp run_install "$H" --ja --ohne-bilder
  chmod 644 "$H/$FF/user.js"
  if [ "$sp" = de ]; then soll="/$FF/user.js lässt sich nicht"; else soll="/$FF/user.js cannot be"; fi
  assert_eq "Firefox unlesbar ($sp): Exit 1, Meldung" "1 ja" "$RC $(has "$OUT" "$soll")"
  assert_eq "Firefox unlesbar ($sp): kein caelestia install" "0" "$(log_count "$H" "^caelestia install")"
  assert_eq "Firefox unlesbar ($sp): Datei unverändert" "// mein user.js" "$(cat "$H/$FF/user.js")"
done

# --- caelestia install abgebrochen: der nächste Lauf holt es nach ------------------------------------
H="$TMP/h-abbruch"
mkdir -p "$H"
STUB_CAELESTIA_FAIL=1 run_install "$H" --ja --ohne-bilder
assert_eq "Abbruch: Exit 1" "1" "$RC"
assert_eq "Abbruch: hyprland.lua ist schon da" "ja" "$(has "$(cat "$H/.config/hypr/hyprland.lua")" "caelestia")"
assert_eq "Abbruch: Meldung sagt, was zu tun ist" "ja" "$(has "$OUT" "Starte den Installer erneut")"
run_install "$H" --ja --ohne-bilder
assert_eq "Abbruch: zweiter Lauf Exit 0" "0" "$RC"
assert_eq "Abbruch: zweiter Lauf richtet noch einmal ein" "2 nein" "$(log_count "$H" "^caelestia install") $(has "$OUT" "schon eingerichtet")"
run_install "$H" --ja --ohne-bilder
assert_eq "Abbruch: dritter Lauf nicht mehr" "2 ja" "$(log_count "$H" "^caelestia install") $(has "$OUT" "schon eingerichtet")"
H="$TMP/h-abbruch-en"
mkdir -p "$H"
STUB_CAELESTIA_FAIL=1 ORCHARD_LANG=en run_install "$H" --yes --no-wallpapers
assert_eq "Abbruch: englische Meldung" "ja" "$(has "$OUT" "Start the installer again")"

# --- Downloads, die abbrechen: bis zu drei Versuche ---------------------------------------------------
H="$TMP/h-nochmal"
mkdir -p "$H"
STUB_YAY_FEHLT=darkly-bin:2 run_install "$H" --ja --ohne-bilder
assert_eq "AUR bricht zweimal ab: Exit 0, drei Versuche" "0 3" "$RC $(log_count "$H" "^yay .*darkly-bin")"
assert_eq "AUR bricht zweimal ab: Meldung" "ja" "$(has "$OUT" "Versuch 3 von 3")"
H="$TMP/h-nochmal-zusatz"
mkdir -p "$H"
STUB_YAY_FEHLT=qtengine:9 run_install "$H" --ja --ohne-bilder
assert_eq "AUR-Zusatzpaket fehlt: Caelestia wird trotzdem eingerichtet" "0 3 1 ja" \
  "$RC $(log_count "$H" "^yay .*qtengine") $(log_count "$H" "^caelestia install") $(has "$OUT" "qtengine ließ sich nicht installieren")"
H="$TMP/h-nochmal-shell"
mkdir -p "$H"
STUB_YAY_FEHLT=caelestia-shell:9 run_install "$H" --ja --ohne-bilder
assert_eq "Caelestia nicht ladbar: Exit 1 nach drei Versuchen" "1 3 0" \
  "$RC $(log_count "$H" "^yay .*caelestia-shell") $(log_count "$H" "^caelestia install")"
H="$TMP/h-strgc"
mkdir -p "$H"
STUB_YAY_FEHLT=darkly-bin:9 STUB_YAY_RC=130 run_install "$H" --ja --ohne-bilder
assert_eq "Strg+C: sofort Schluss" "130 1 0" \
  "$RC $(log_count "$H" "^yay .*darkly-bin") $(log_count "$H" "^caelestia install")"

# --- Rechte: Sicherungen nur für den Nutzer, verteilte Dateien wie immer ------------------------------
rechte() { find "$1" -prune -perm "$2" | wc -l | tr -d ' '; } # 1 = genau diese Rechte
H="$TMP/h-rechte"
firefox_home "$H" # ohne ~/.local: ~/.local/share muss normale Rechte bekommen
mkdir -p "$H/.config/app"
echo a >"$H/.config/app/a"
chmod 644 "$H/.config/app/a"
alte_umask="$(umask)"
umask 022
run_install "$H" --ja --ohne-bilder
for pfad in "$H/$ABREL" "$H/$ABREL"/firefox-* "$H/$ABREL"/2*; do
  assert_eq "Rechte 700: ${pfad##*/}" "1" "$(rechte "$pfad" 700)"
done
assert_eq "Rechte 600: Archiv" "1" "$(rechte "$(echo "$H/$ABREL"/komplett-ursprung-*.tar.gz)" 600)"
assert_eq "Rechte: ~/.local/share, Shell-Ordner, hyprland.lua, Shell-Datei normal" "1 1 1 1" \
  "$(rechte "$H/.local/share" 755) $(rechte "$H/$QSREL" 755) $(rechte "$H/.config/hypr/hyprland.lua" 644) $(rechte "$H/$QSREL/shell.qml" 644)"
run_reset "$H"
assert_eq "Rechte: zurückgesetzte Datei wie vorher" "1" "$(rechte "$H/.config/app/a" 644)"
chmod 755 "$H/$ABREL" # so legten es frühere Versionen an
run_install "$H" --ja --ohne-bilder
assert_eq "Rechte 700: auch bei vorhandenem Ordner" "1" "$(rechte "$H/$ABREL" 700)"
echo "// mine" >"$H/$QSREL/mine.qml"
run_uninstall "$H"
assert_eq "Rechte 700: Ablage von uninstall.sh" "1" "$(rechte "$(echo "$H/$ABREL"/entfernt-*)" 700)"
umask "$alte_umask"

finish
