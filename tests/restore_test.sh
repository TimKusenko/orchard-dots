#!/usr/bin/env bash
# Prüft zuruecksetzen.sh gegen ein Fake-Home (ORCHARD_TEST_ROOT) mit selbst gebauten
# Vollsicherungen (gleicher tar-Aufruf wie in install.sh) und einem id-Stub.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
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
chmod +x "$STUBS"/* "$KAPUTT"/*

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
home_state() { (cd "$1" && find . -path ./.local -prune -o -print | sort && find . -path ./.local -prune -o -type f -exec cksum {} + | sort); }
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
run_restore "$H" --ja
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

# --- Unbekannte Option ---------------------------------------------------------------------
run_restore "$H" --gibtsnicht
assert_eq "unbekannte Option: Exit 64" "64" "$RC"

finish
