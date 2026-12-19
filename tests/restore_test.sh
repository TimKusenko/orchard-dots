#!/usr/bin/env bash
# Prüft zuruecksetzen.sh gegen ein Fake-Home (ORCHARD_TEST_ROOT) mit selbst gebauten
# Vollsicherungen (gleicher tar-Aufruf wie in install.sh) und einem id-Stub.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"

TMP="$(mktemp -d)"
trap 'chmod -R u+w "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT
REAL_TAR="$(command -v tar)"

# --- Stubs ---------------------------------------------------------------------
STUBS="$TMP/stubs"
mkdir -p "$STUBS"
cat >"$STUBS/id" <<'EOF'
#!/bin/sh
if [ "$1" = -u ]; then echo "${STUB_UID:-1000}"; else /usr/bin/id "$@"; fi
EOF
# tar, das beim Entpacken erst alles schreibt und dann scheitert (für den Rollback).
KAPUTT="$TMP/stubs-tar-kaputt"
mkdir -p "$KAPUTT"
ln -s "$STUBS/id" "$KAPUTT/id"
cat >"$KAPUTT/tar" <<EOF
#!/bin/sh
case "\$1" in
  -x*) "$REAL_TAR" "\$@"; exit 2 ;;
esac
exec "$REAL_TAR" "\$@"
EOF
# Zusätzlich ein mv, das das Zur-Seite-Legen verweigert (dann bleibt nur der Hinweis).
MVKAPUTT="$TMP/stubs-mv-kaputt"
mkdir -p "$MVKAPUTT"
REAL_MV="$(command -v mv)"
cat >"$MVKAPUTT/mv" <<EOF
#!/bin/sh
for a in "\$@"; do case "\$a" in *.entpacken-fehlgeschlagen-*) exit 1 ;; esac; done
exec "$REAL_MV" "\$@"
EOF
chmod +x "$STUBS"/* "$KAPUTT"/* "$MVKAPUTT"/*

run_restore() {
  local h="$1"
  shift
  OUT="$(PATH="${RUN_PATH:-$STUBS:$PATH}" ORCHARD_TEST_ROOT="$h" ORCHARD_TTY="${RUN_TTY:-$TMP/kein-tty}" \
    STUB_UID="${RUN_UID:-1000}" bash "$ROOT/zuruecksetzen.sh" "$@" 2>&1 </dev/null)"
  RC=$?
}
has() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac; }
snapshot() { (cd "$1" && find . -print | sort && find . -type f -exec cksum {} + | sort); }
snapshot_ohne_chromium() { (cd "$1" && find . -path ./chromium -prune -o -print | sort && find . -path ./chromium -prune -o -type f -exec cksum {} + | sort); }
# Alles im Home außer dem Sicherungsordner (der darf sich nicht ändern, wird aber separat geprüft).
# Zur Seite gelegtes halbes Entpacken (*.entpacken-fehlgeschlagen-*) zählt nicht mit.
home_state() {
  (cd "$1" && find . \( -path ./.local -o -name '*.entpacken-fehlgeschlagen-*' \) -prune -o -print | sort &&
    find . \( -path ./.local -o -name '*.entpacken-fehlgeschlagen-*' \) -prune -o -type f -exec cksum {} + | sort)
}
count() { find "$1" -mindepth 1 -maxdepth 1 -name "$2" 2>/dev/null | wc -l | tr -d ' '; }

# Alter Stand: wird gesichert.
make_old() {
  local h="$1"
  mkdir -p "$h/.config/hypr" "$h/.config/fish" "$h/.local/share/orchard-dots-backup"
  echo "-- alt hypr" >"$h/.config/hypr/hyprland.lua"
  echo "set alt 1" >"$h/.config/fish/config.fish"
  echo "alias alt=1" >"$h/.bashrc"
}
# Vollsicherung wie in install.sh: tar -C home, relativ.
backup() {
  local h="$1" name="$2"
  (cd "$h" && "$REAL_TAR" -czf "$h/.local/share/orchard-dots-backup/$name" -C "$h" .config .bashrc)
}
# Neuer Stand (z. B. nach caelestia install): soll durch Zurücksetzen verschwinden.
make_new() {
  local h="$1"
  echo "-- neu caelestia" >"$h/.config/hypr/hyprland.lua"
  mkdir -p "$h/.config/foot" "$h/.config/chromium/Default"
  echo "neu" >"$h/.config/foot/foot.ini"
  echo "lesezeichen" >"$h/.config/chromium/Default/Bookmarks"
  echo "alias neu=1" >"$h/.bashrc"
}

# --- root → Exit 1 ----------------------------------------------------------------
H="$TMP/h-root"
make_old "$H"
backup "$H" komplett-20261201-100000.tar.gz
RUN_UID=0 run_restore "$H" --ja
assert_eq "root: Exit 1" "1" "$RC"
assert_eq "root: Meldung" "ja" "$(has "$OUT" "nicht als root")"

# --- Keine Sicherung → Exit 1 -------------------------------------------------------
H="$TMP/h-leer"
mkdir -p "$H/.config"
run_restore "$H" --ja
assert_eq "keine Sicherung: Exit 1" "1" "$RC"
assert_eq "keine Sicherung: Meldung" "ja" "$(has "$OUT" "Keine Vollsicherung")"
run_restore "$H" --ja "$TMP/gibtsnicht.tar.gz"
assert_eq "Datei fehlt: Exit 1" "1" "$RC"

# --- --ja: exakt der alte Stand, jetziger Stand umbenannt ----------------------------
H="$TMP/h-ja"
make_old "$H"
vorher="$(snapshot "$H/.config")"
backup "$H" komplett-20261201-100000.tar.gz
make_new "$H"
neu_ohne_browser="$(cd "$H/.config" && find . -path ./chromium -prune -o -print | sort)"
run_restore "$H" --yes # wie --ja
assert_eq "--ja: Exit 0" "0" "$RC"
assert_eq "--ja: Schlusstext" "ja" "$(has "$OUT" "Fertig. Abmelden und neu anmelden (oder neu starten).")"
assert_eq "--ja: nennt den alten Ordner" "ja" "$(has "$OUT" "Der Stand vor dem Zurücksetzen liegt in ~/.config.vor-zuruecksetzen-")"
assert_eq "--ja: ~/.config exakt wie vorher (ohne Browserprofil)" "$vorher" "$(snapshot_ohne_chromium "$H/.config")"
assert_eq "--ja: .bashrc wie vorher" "alias alt=1" "$(cat "$H/.bashrc")"
assert_eq "--ja: genau ein .config.vor-zuruecksetzen-*" "1" "$(count "$H" '.config.vor-zuruecksetzen-*')"
ALT="$(find "$H" -mindepth 1 -maxdepth 1 -name '.config.vor-zuruecksetzen-*' | head -n1)"
assert_eq "--ja: alter Stand komplett im umbenannten Ordner" "$neu_ohne_browser" "$(cd "$ALT" && find . -print | sort)"
assert_eq "--ja: alte hyprland.lua dort" "-- neu caelestia" "$(cat "$ALT/hypr/hyprland.lua" 2>/dev/null)"
assert_eq "--ja: alte .bashrc umbenannt" "alias neu=1" "$(cat "$H"/.bashrc.vor-zuruecksetzen-* 2>/dev/null)"
assert_eq "--ja: Browserprofil (nicht in der Sicherung) übernommen" "lesezeichen" \
  "$(cat "$H/.config/chromium/Default/Bookmarks" 2>/dev/null)"
assert_eq "--ja: Hinweis Browserprofil" "ja" "$(has "$OUT" "chromium")"
assert_file "$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz"

# --- Neueste Sicherung wird genommen, DATEI wählt eine bestimmte ------------------------
H="$TMP/h-wahl"
make_old "$H"
backup "$H" komplett-20261201-100000.tar.gz
echo "-- mittel" >"$H/.config/hypr/hyprland.lua"
backup "$H" komplett-20261202-100000.tar.gz
echo "-- neuer gleiche Sekunde" >"$H/.config/hypr/hyprland.lua"
backup "$H" komplett-20261202-100000-1.tar.gz
make_new "$H"
run_restore "$H" --dry-run
assert_eq "neueste: Plan nennt -1 (gleiche Sekunde, später)" "ja" "$(has "$OUT" "komplett-20261202-100000-1.tar.gz")"
assert_eq "neueste: Datum im Plan" "ja" "$(has "$OUT" "02.12.2026 10:00:00")"
run_restore "$H" --ja "$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz"
assert_eq "DATEI: Exit 0" "0" "$RC"
assert_eq "DATEI: älteste Sicherung zurück" "-- alt hypr" "$(cat "$H/.config/hypr/hyprland.lua")"

# --- Ohne Terminal und ohne --ja → sicherer Abbruch ----------------------------------
H="$TMP/h-kein-tty"
make_old "$H"
backup "$H" komplett-20261201-100000.tar.gz
make_new "$H"
vorher="$(snapshot "$H")"
run_restore "$H"
assert_eq "kein Terminal: Exit 1" "1" "$RC"
assert_eq "kein Terminal: Hinweis auf --ja" "ja" "$(has "$OUT" "--ja")"
assert_eq "kein Terminal: nichts geändert" "$vorher" "$(snapshot "$H")"

# --- Antwort „n“ → nichts geändert; Antwort „j“ → zurückgesetzt ------------------------
echo n >"$TMP/antwort-n"
RUN_TTY="$TMP/antwort-n" run_restore "$H"
assert_eq "Antwort n: Exit 0" "0" "$RC"
assert_eq "Antwort n: Frage gestellt" "ja" "$(has "$OUT" "Fortfahren? [j/N]")"
assert_eq "Antwort n: nichts geändert" "$vorher" "$(snapshot "$H")"
echo j >"$TMP/antwort-j"
RUN_TTY="$TMP/antwort-j" run_restore "$H"
assert_eq "Antwort j: Exit 0" "0" "$RC"
assert_eq "Antwort j: zurückgesetzt" "-- alt hypr" "$(cat "$H/.config/hypr/hyprland.lua")"

# --- --dry-run → nichts geändert ------------------------------------------------------
H="$TMP/h-dry"
make_old "$H"
backup "$H" komplett-20261201-100000.tar.gz
make_new "$H"
vorher="$(snapshot "$H")"
run_restore "$H" --dry-run
assert_eq "--dry-run: Exit 0" "0" "$RC"
assert_eq "--dry-run: Plan" "ja" "$(has "$OUT" "komplett-20261201-100000.tar.gz")"
assert_eq "--dry-run: Meldung" "ja" "$(has "$OUT" "Probelauf – nichts geändert")"
assert_eq "--dry-run: nichts geändert" "$vorher" "$(snapshot "$H")"

# --- Archiv mit ../x, absolutem Pfad oder fremdem Ordner → Abbruch ---------------------
for art in punkt absolut fremd; do
  H="$TMP/h-boese-$art"
  make_old "$H"
  mkdir -p "$TMP/boese-$art/d" "$H/.ssh"
  echo boese >"$TMP/boese-$art/x"
  echo schluessel >"$H/.ssh/id"
  A="$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz"
  case "$art" in
    punkt) "$REAL_TAR" -czPf "$A" -C "$TMP/boese-$art/d" ../x ;;
    absolut) "$REAL_TAR" -czPf "$A" "$TMP/boese-$art/x" ;;
    fremd) "$REAL_TAR" -czf "$A" -C "$H" .config .ssh ;;
  esac
  make_new "$H"
  vorher="$(snapshot "$H")"
  run_restore "$H" --ja
  assert_eq "Archiv $art: Exit 1" "1" "$RC"
  assert_eq "Archiv $art: Meldung" "ja" "$(has "$OUT" "unsicheren Eintrag")"
  assert_eq "Archiv $art: nichts geändert" "$vorher" "$(snapshot "$H")"
done
assert_not_file "$TMP/x"

# --- Beschädigtes Archiv (abgeschnitten) → Abbruch vor jeder Änderung -------------------
H="$TMP/h-kaputt"
make_old "$H"
backup "$H" ganz.tar.gz
head -c 60 "$H/.local/share/orchard-dots-backup/ganz.tar.gz" >"$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz"
rm -f "$H/.local/share/orchard-dots-backup/ganz.tar.gz"
make_new "$H"
vorher="$(snapshot "$H")"
run_restore "$H" --ja
assert_eq "beschädigt: Exit 1" "1" "$RC"
assert_eq "beschädigt: Meldung" "ja" "$(has "$OUT" "beschädigt")"
assert_eq "beschädigt: nichts geändert" "$vorher" "$(snapshot "$H")"

# --- Entpacken scheitert → Rollback, alles wie vorher -----------------------------------
H="$TMP/h-rollback"
make_old "$H"
backup "$H" komplett-20261201-100000.tar.gz
make_new "$H"
vorher="$(home_state "$H")"
RUN_PATH="$KAPUTT:$PATH" run_restore "$H" --ja
assert_eq "Rollback: Exit 1" "1" "$RC"
assert_eq "Rollback: Meldung" "ja" "$(has "$OUT" "zurückgeholt")"
assert_eq "Rollback: Home wie vorher" "$vorher" "$(home_state "$H")"
assert_eq "Rollback: kein .config.vor-zuruecksetzen-* übrig" "0" "$(count "$H" '.config.vor-zuruecksetzen-*')"

# --- Rollback mit schreibgeschütztem Ordner im Archiv: nichts wird gelöscht ---------------
H="$TMP/h-rollback-ro"
make_old "$H"
mkdir -p "$H/.config/nurlesen"
echo fest >"$H/.config/nurlesen/datei"
chmod 555 "$H/.config/nurlesen"
backup "$H" komplett-ursprung-20261201-100000.tar.gz
chmod 755 "$H/.config/nurlesen"
make_new "$H"
vorher="$(home_state "$H")"
RUN_PATH="$KAPUTT:$PATH" run_restore "$H" --ja
assert_eq "Rollback ro: Exit 1" "1" "$RC"
assert_eq "Rollback ro: Meldung zurückgeholt" "ja" "$(has "$OUT" "Der vorherige Stand ist zurückgeholt.")"
assert_eq "Rollback ro: Home wie vorher" "$vorher" "$(home_state "$H")"
HALB="$(find "$H" -mindepth 1 -maxdepth 1 -name '.config.entpacken-fehlgeschlagen-*' | head -n1)"
assert_eq "Rollback ro: Halbfertiges zur Seite gelegt (nicht gelöscht)" "fest" "$(cat "$HALB/nurlesen/datei" 2>/dev/null)"

# --- Rollback, wenn das Zur-Seite-Legen scheitert: alter Stand bleibt, mv-Befehl steht da ---
H="$TMP/h-rollback-mv"
make_old "$H"
backup "$H" komplett-ursprung-20261201-100000.tar.gz
make_new "$H"
RUN_PATH="$MVKAPUTT:$KAPUTT:$PATH" run_restore "$H" --ja
assert_eq "Rollback mv: Exit 1" "1" "$RC"
assert_eq "Rollback mv: mv-Befehl genannt" "ja" "$(has "$OUT" "mv ~/.config.vor-zuruecksetzen-")"
ALT="$(find "$H" -mindepth 1 -maxdepth 1 -name '.config.vor-zuruecksetzen-*' | head -n1)"
assert_eq "Rollback mv: alter Stand sicher im umbenannten Ordner" "-- neu caelestia" "$(cat "$ALT/hypr/hyprland.lua" 2>/dev/null)"

# --- Ursprung ist Standard, --neueste nimmt die neueste normale, Liste mit Markierung -----
H="$TMP/h-ursprung"
make_old "$H"
echo "-- ursprung" >"$H/.config/hypr/hyprland.lua"
backup "$H" komplett-ursprung-20261101-080000.tar.gz
echo "-- normal alt" >"$H/.config/hypr/hyprland.lua"
backup "$H" komplett-20261201-100000.tar.gz
echo "-- normal neu" >"$H/.config/hypr/hyprland.lua"
backup "$H" komplett-20261202-100000.tar.gz
# Umbenannte oder fremde Namen: nie gewählt (komplett-test sortiert nach den Zahlen).
cp "$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz" "$H/.local/share/orchard-dots-backup/komplett-test.tar.gz"
cp "$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz" "$H/.local/share/orchard-dots-backup/komplett-ursprung-zz.tar.gz"
cp "$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz" "$H/.local/share/orchard-dots-backup/komplett-20991231-235959-x.tar.gz"
make_new "$H"
run_restore "$H" --dry-run
assert_eq "Ursprung: Plan listet Ursprung" "ja" "$(has "$OUT" "komplett-ursprung-20261101-080000.tar.gz  (Ursprung, Stand vor Orchard, vom 01.11.2026 08:00:00 Uhr")"
assert_eq "Ursprung: Plan listet normale" "ja" "$(has "$OUT" "komplett-20261201-100000.tar.gz  (normal")"
assert_eq "Ursprung: Ursprung markiert" "ja" "$(printf '%s
' "$OUT" | grep 'komplett-ursprung-20261101' | grep -q 'wird verwendet' && echo ja || echo nein)"
assert_eq "Ursprung: fremde Namen nicht gelistet" "nein" "$(has "$OUT" "komplett-test")"
run_restore "$H" --ja
assert_eq "Ursprung: Exit 0" "0" "$RC"
assert_eq "Ursprung: ohne Angabe der Ursprung" "-- ursprung" "$(cat "$H/.config/hypr/hyprland.lua")"
assert_eq "Ursprung: Hinweis Login-Shell" "ja" "$(has "$OUT" "chsh -s /bin/bash")"
run_restore "$H" --ja --neueste
assert_eq "--neueste: Exit 0" "0" "$RC"
assert_eq "--neueste: neueste normale (nicht komplett-test)" "-- normal neu" "$(cat "$H/.config/hypr/hyprland.lua")"
run_restore "$H" --ja --latest
assert_eq "--latest: wie --neueste" "-- normal neu" "$(cat "$H/.config/hypr/hyprland.lua")"
run_restore "$H" --ja --neueste "$H/.local/share/orchard-dots-backup/komplett-20261201-100000.tar.gz"
assert_eq "--neueste + DATEI: Exit 64" "64" "$RC"
assert_file "$H/.local/share/orchard-dots-backup/komplett-test.tar.gz"

# --- Ohne Ursprung: neueste normale mit Hinweis; --neueste ohne normale → Exit 1 ----------
H="$TMP/h-nur-ursprung"
make_old "$H"
backup "$H" komplett-ursprung-20261101-080000.tar.gz
run_restore "$H" --ja --neueste
assert_eq "--neueste ohne normale: Exit 1" "1" "$RC"
H="$TMP/h-nur-test"
make_old "$H"
backup "$H" komplett-test.tar.gz
run_restore "$H" --ja
assert_eq "nur komplett-test: keine Sicherung, Exit 1" "1" "$RC"
assert_eq "nur komplett-test: Meldung" "ja" "$(has "$OUT" "Keine Vollsicherung")"

# --- Browserprofil kommt aus der Sicherung: jetziges bleibt im alten Ordner, mit Hinweis ---
H="$TMP/h-browser"
make_old "$H"
mkdir -p "$H/.config/chromium"
echo "aus sicherung" >"$H/.config/chromium/x"
backup "$H" komplett-ursprung-20261101-080000.tar.gz
make_new "$H"
run_restore "$H" --ja
assert_eq "Browser doppelt: Exit 0" "0" "$RC"
assert_eq "Browser doppelt: Hinweis mit Pfad" "ja" "$(has "$OUT" "Dein jetziges Profil ist in ~/.config.vor-zuruecksetzen-")"
assert_eq "Browser doppelt: jetziges Profil nicht verloren" "lesezeichen" "$(cat "$H"/.config.vor-zuruecksetzen-*/chromium/Default/Bookmarks 2>/dev/null)"

# --- Firefox in ~/.config/mozilla: jetziges Profil bleibt, ältere Archive mit Profil auch ---
H="$TMP/h-mozilla"
make_old "$H"
backup "$H" komplett-ursprung-20261101-080000.tar.gz
make_new "$H"
mkdir -p "$H/.config/mozilla/firefox"
echo "jetzt" >"$H/.config/mozilla/firefox/profiles.ini"
run_restore "$H" --ja
assert_eq "Firefox: jetziges Profil übernommen" "0 jetzt" "$RC $(cat "$H/.config/mozilla/firefox/profiles.ini" 2>/dev/null)"
H="$TMP/h-mozilla-alt"
make_old "$H"
mkdir -p "$H/.config/mozilla/firefox"
echo "archiv" >"$H/.config/mozilla/firefox/profiles.ini"
backup "$H" komplett-ursprung-20261101-080000.tar.gz
make_new "$H"
echo "jetzt" >"$H/.config/mozilla/firefox/profiles.ini"
run_restore "$H" --dry-run
assert_eq "Firefox im Archiv: Plan nennt es" "ja" "$(has "$OUT" "mozilla steht in dieser Sicherung")"
run_restore "$H" --ja
assert_eq "Firefox im Archiv: beide Profile da" "archiv jetzt" \
  "$(cat "$H/.config/mozilla/firefox/profiles.ini") $(cat "$H"/.config.vor-zuruecksetzen-*/mozilla/firefox/profiles.ini)"
assert_eq "Firefox im Archiv: Hinweis mit Pfad" "ja" "$(has "$OUT" "/.config/mozilla kam aus der Sicherung. Dein jetziges Profil ist in ~/.config.vor-zuruecksetzen-")"

# --- Läuft als Kopie außerhalb des Repos ----------------------------------------------------
H="$TMP/h-kopie"
make_old "$H"
backup "$H" komplett-ursprung-20261101-080000.tar.gz
make_new "$H"
cp "$ROOT/zuruecksetzen.sh" "$H/.local/share/orchard-dots-backup/zuruecksetzen.sh"
OUT="$(cd / && PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" ORCHARD_TTY="$TMP/kein-tty" \
  bash "$H/.local/share/orchard-dots-backup/zuruecksetzen.sh" --ja 2>&1 </dev/null)"
RC=$?
assert_eq "Kopie: Exit 0" "0" "$RC"
assert_eq "Kopie: zurückgesetzt" "-- alt hypr" "$(cat "$H/.config/hypr/hyprland.lua")"

# --- Unbekannte Option ---------------------------------------------------------------------
run_restore "$H" --gibtsnicht
assert_eq "unbekannte Option: Exit 64" "64" "$RC"

# --- Englisch ---------------------------------------------------------------------------------
H="$TMP/h-en"
make_old "$H"
backup "$H" komplett-ursprung-20261101-080000.tar.gz
make_new "$H"
echo y >"$TMP/antwort-y"
export ORCHARD_LANG=en
RUN_TTY="$TMP/antwort-y" run_restore "$H"
assert_eq "en: Exit 0" "0" "$RC"
assert_eq "en: Frage" "ja" "$(has "$OUT" "Continue? [y/N]")"
assert_eq "en: Datum" "ja" "$(has "$OUT" "2026-11-01 08:00:00")"
assert_eq "en: Schlusstext" "ja" "$(has "$OUT" "Done. Log out and back in (or reboot).")"
assert_eq "en: zurückgesetzt" "-- alt hypr" "$(cat "$H/.config/hypr/hyprland.lua")"
assert_eq "en: keine deutschen Reste" "" "$(printf '%s\n' "$OUT" | grep -E 'ä|ö|ü|ß|Ä|Ö|Ü|„|Hinweis|Sicherung')"
export ORCHARD_LANG=de

# --- Englischer Name --yes ---
H="$TMP/h-yes"
mkdir -p "$H"
run_restore "$H" --yes
assert_eq "--yes: gilt als Option (Fehler nur, weil keine Sicherung da ist)" "1 ja" "$RC $(has "$OUT" "Keine Vollsicherung gefunden")"
for L in de en; do
  OUT="$(ORCHARD_LANG=$L bash "$ROOT/zuruecksetzen.sh" --help)"
  assert_eq "zuruecksetzen.sh --help ($L) nennt beide Namen" "ja ja" "$(has "$OUT" "--ja") $(has "$OUT" "--yes")"
done

finish
