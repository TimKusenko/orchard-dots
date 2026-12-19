#!/usr/bin/env bash
# Prüft install.sh: Sicherungen, zuruecksetzen.sh und Einrichten ohne Caelestia. Aufgeteilt, damit die Teile gleichzeitig laufen können.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/install-aufbau.sh
. "$ROOT/tests/install-aufbau.sh"

# --- Vollsicherung vor Paketen und caelestia install; zuruecksetzen.sh holt den Stand vorher ---
H="$TMP/h-komplett"
mkdir -p "$H/.config/hypr" "$H/.config/fish" "$H/.config/foo/Cache" "$H/.config/BraveSoftware/B" \
  "$H/.config/Code/CachedData" "$H/.config/Code/User"
echo "-- altes hyprland" >"$H/.config/hypr/hyprland.lua"
echo "set x 1" >"$H/.config/fish/config.fish"
echo "c" >"$H/.config/foo/Cache/c"
echo "b" >"$H/.config/BraveSoftware/B/b"
echo "d" >"$H/.config/Code/CachedData/d"
echo "u" >"$H/.config/Code/User/settings.json"
echo "alias x=1" >"$H/.bashrc"
printf 'caelestia-cli\ncaelestia-shell\nopenssh\n' >"$H.pakete" # jq, rsync fehlen → sudo pacman
vorher_config="$(snapshot "$H/.config")"
run_install "$H" --ja --ohne-bilder
assert_eq "komplett: Exit 0" "0" "$RC"
KB="$H/.local/share/orchard-dots-backup"
A="$(find "$KB" -maxdepth 1 -name 'komplett-*.tar.gz' | head -n1)"
assert_file "$A"
reihe="$(grep -E '^(tar -c|sudo pacman|caelestia install)' "$H.log" | cut -d' ' -f1-2 | tr '\n' ',')"
assert_eq "komplett: Reihenfolge im Stub-Log" "tar -czf,sudo pacman,caelestia install," "$reihe"
assert_eq "komplett: Archiv hat hyprland.lua von vorher" "-- altes hyprland" "$(tar -xzOf "$A" .config/hypr/hyprland.lua 2>/dev/null </dev/null)"
assert_eq "komplett: Archiv hat .bashrc" "alias x=1" "$(tar -xzOf "$A" .bashrc 2>/dev/null </dev/null)"
inhalt="$(tar -tzf "$A" </dev/null)"
assert_eq "komplett: */Cache ausgeschlossen" "nein" "$(has "$inhalt" "foo/Cache")"
assert_eq "komplett: BraveSoftware ausgeschlossen" "nein" "$(has "$inhalt" "BraveSoftware")"
assert_eq "komplett: Code/CachedData ausgeschlossen" "nein" "$(has "$inhalt" "CachedData")"
assert_eq "komplett: Code/User drin" "ja" "$(has "$inhalt" ".config/Code/User/settings.json")"
assert_eq "komplett: Sicherungsordner nicht drin" "nein" "$(has "$inhalt" "orchard-dots-backup")"
assert_eq "komplett: caelestia install hat hyprland.lua ersetzt" "ja" "$(has "$(cat "$H/.config/hypr/hyprland.lua")" "package.path")"
# Aus der Kopie im Sicherungsordner, wie im Notfall.
OUT="$(cd / && PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" STUB_LOG="$H.log" bash "$KB/zuruecksetzen.sh" --ja 2>&1 </dev/null)"
RC=$?
assert_eq "zurücksetzen nach install: Exit 0" "0" "$RC"
ohne_ausgeschlossen() { printf '%s\n' "$1" | grep -v -e BraveSoftware -e 'foo/Cache' -e CachedData; }
assert_eq "zurücksetzen nach install: ~/.config wie vor der Installation" \
  "$(ohne_ausgeschlossen "$vorher_config")" "$(ohne_ausgeschlossen "$(snapshot "$H/.config")")"
assert_eq "zurücksetzen nach install: .bashrc wie vorher" "alias x=1" "$(cat "$H/.bashrc")"
assert_eq "zurücksetzen nach install: Browserprofil übernommen" "b" "$(cat "$H/.config/BraveSoftware/B/b" 2>/dev/null)"
assert_eq "zurücksetzen nach install: Orchard-Stand umbenannt" "1" \
  "$(find "$H" -mindepth 1 -maxdepth 1 -name '.config.vor-zuruecksetzen-*' | wc -l | tr -d ' ')"

# --- Nach 4 Installationen genau 3 Vollsicherungen; nur dieses Muster wird gelöscht -----
H="$TMP/h-vier"
make_home "$H"
KB="$H/.local/share/orchard-dots-backup"
mkdir -p "$KB/unter"
echo alt >"$KB/komplett-20000101-000000.tar.gz"
echo fremd >"$KB/anders.tar.gz"
echo fremd >"$KB/unter/komplett-20000101-000000.tar.gz"
echo fremd >"$KB/komplett-20000101-000000.tar.gz.txt"
echo fremd >"$KB/komplett-test.tar.gz"
echo fremd >"$KB/komplett-ursprung-test.tar.gz"
echo fremd >"$KB/komplett-20000101-000000-x.tar.gz"
echo fremd >"$KB/komplett-2000
0101-000000.tar.gz"
for _ in 1 2 3 4 5; do run_install "$H" --ja --ohne-bilder; done
assert_eq "vier: Exit 0" "0" "$RC"
assert_eq "vier: genau 3 normale Vollsicherungen" "3" "$(find "$KB" -maxdepth 1 -name 'komplett-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9]*[0-9].tar.gz' | wc -l | tr -d ' ')"
assert_eq "vier: der Ursprung bleibt" "1" "$(find "$KB" -maxdepth 1 -name 'komplett-ursprung-[0-9]*[0-9].tar.gz' | wc -l | tr -d ' ')"
assert_not_file "$KB/komplett-20000101-000000.tar.gz"
assert_file "$KB/komplett-test.tar.gz"
assert_file "$KB/komplett-ursprung-test.tar.gz"
assert_file "$KB/komplett-20000101-000000-x.tar.gz"
assert_file "$KB/komplett-2000
0101-000000.tar.gz"
assert_file "$KB/anders.tar.gz"
assert_file "$KB/unter/komplett-20000101-000000.tar.gz"
assert_file "$KB/komplett-20000101-000000.tar.gz.txt"
neueste="$(find "$KB" -maxdepth 1 -name 'komplett-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9]*[0-9].tar.gz' | sed 's/\.tar\.gz$//' | LC_ALL=C sort | tail -n1)"
assert_eq "vier: neueste ist die vom letzten Lauf" "ja" "$(has "$OUT" "$neueste.tar.gz")"
assert_eq "vier: keine halbfertigen Archive" "0" "$(find "$KB" -maxdepth 1 -name '*.unfertig' | wc -l | tr -d ' ')"
run_uninstall "$H"
assert_eq "vier: uninstall mit Vollsicherungen Exit 0" "0" "$RC"
assert_eq "vier: uninstall hält Archive nicht für Sicherungsordner" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua" 2>/dev/null)"

# --- ~/.config ist ein Link → Abbruch vor jeder Änderung; Ordner-Links werden genannt ---
H="$TMP/h-config-link"
mkdir -p "$H" "$TMP/echte-config/hypr"
echo x >"$TMP/echte-config/hypr/hyprland.lua"
ln -s "$TMP/echte-config" "$H/.config"
printf 'caelestia-cli\ncaelestia-shell\n' >"$H.pakete"
run_install "$H" --ja --ohne-bilder
assert_eq "config-Link: Exit 1" "1" "$RC"
assert_eq "config-Link: Meldung" "ja" "$(has "$OUT" "Ordner ~/.config ist ein Link")"
assert_eq "config-Link: kein sudo" "0" "$(log_count "$H" "^sudo")"
assert_eq "config-Link: kein tar" "0" "$(log_count "$H" "^tar")"
assert_not_file "$H/.local"
H="$TMP/h-ordner-link"
make_home "$H"
mkdir -p "$TMP/nvim-echt"
ln -s "$TMP/nvim-echt" "$H/.config/nvim"
run_install "$H" --ja --ohne-bilder
assert_eq "Ordner-Link: Exit 0" "0" "$RC"
assert_eq "Ordner-Link: Hinweis mit Liste" "ja" "$(has "$OUT" "  ~/.config/nvim")"
assert_eq "Ordner-Link: Link bleibt" "$TMP/nvim-echt" "$(readlink "$H/.config/nvim")"

# --- Sicherung scheitert oder ist leer → Exit 1, nichts geändert --------------------------
for art in FAIL LEER; do
  H="$TMP/h-tar-$art"
  make_home "$H"
  : >"$H.pakete" # nichts installiert → würde sudo pacman und yay aufrufen
  vorher="$(snapshot "$H/.config")"
  OUT="$(env PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" ORCHARD_ARCH_RELEASE="$ARCH" ORCHARD_TTY="$TMP/kein-tty" \
    STUB_LOG="$H.log" STUB_INSTALLED="$H.pakete" STUB_GIT_SRC="$REPO" "STUB_TAR_$art=1" \
    bash "$REPO/install.sh" --ja --ohne-bilder 2>&1 </dev/null)"
  RC=$?
  assert_eq "tar $art: Exit 1" "1" "$RC"
  assert_eq "tar $art: Meldung" "ja" "$(has "$OUT" "Vollsicherung")"
  assert_eq "tar $art: kein sudo" "0" "$(log_count "$H" "^sudo")"
  assert_eq "tar $art: kein yay" "0" "$(log_count "$H" "^yay")"
  assert_eq "tar $art: kein caelestia install" "0" "$(log_count "$H" "^caelestia install")"
  assert_eq "tar $art: ~/.config unverändert" "$vorher" "$(snapshot "$H/.config")"
  assert_eq "tar $art: kein Archiv übrig" "0" "$(find "$H/.local/share/orchard-dots-backup" -maxdepth 1 -name 'komplett-*' 2>/dev/null | wc -l | tr -d ' ')"
done

# --- Ohne Caelestia: yay + caelestia install ----------------------------------------
H="$TMP/h-neu"
mkdir -p "$H"
run_install "$H" --ja
assert_eq "neu: Exit 0 (Bilder-Fehler ist nicht fatal)" "0" "$RC"
assert_eq "neu: Hinweis leerer Ursprung" "ja" "$(has "$OUT" "gab es noch nicht")"
KB="$H/.local/share/orchard-dots-backup"
assert_eq "neu: Ursprung enthält nur ein leeres ~/.config" ".config/" "$(tar -tzf "$KB"/komplett-ursprung-*.tar.gz 2>/dev/null </dev/null)"
assert_file "$KB/zuruecksetzen.sh"
assert_eq "neu: yay installiert Caelestia" "1" "$(log_count "$H" "^yay -S --needed .*caelestia-cli caelestia-shell")"
assert_eq "neu: caelestia install --noconfirm (wegen --ja)" "1" "$(log_count "$H" "^caelestia install --enable-components= --noconfirm$")"
assert_eq "neu: Bilder versucht (curl)" "ja" "$([ "$(log_count "$H" "^curl")" -gt 0 ] && echo ja || echo nein)"
assert_eq "neu: Hinweis Bilder später" "ja" "$(has "$OUT" "erneut versuchen mit: ~/.local/bin/orchard-wallpapers")"
run_uninstall "$H"
assert_eq "neu: uninstall nennt yay-Pakete" "ja" "$(has "$OUT" "yay -Rns caelestia-cli caelestia-shell")"
assert_eq "neu: uninstall nennt Repo-Pakete" "ja" "$(has "$OUT" "sudo pacman -Rns openssh rsync jq")"

# --- Ohne ~/.config, aber mit .bashrc: Zurücksetzen räumt Orchards ~/.config zur Seite ---
H="$TMP/h-nur-bashrc"
mkdir -p "$H"
echo "alias x=1" >"$H/.bashrc"
run_install "$H" --ja --ohne-bilder
assert_eq "nur .bashrc: Exit 0" "0" "$RC"
assert_file "$H/.config/caelestia/hypr-vars.lua"
OUT="$(PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" STUB_LOG="$H.log" \
  bash "$H/.local/share/orchard-dots-backup/zuruecksetzen.sh" --ja 2>&1 </dev/null)"
RC=$?
assert_eq "nur .bashrc: Zurücksetzen Exit 0" "0" "$RC"
assert_eq "nur .bashrc: ~/.config wieder leer" "." "$(cd "$H/.config" && find . -print)"
assert_eq "nur .bashrc: .bashrc wie vorher" "alias x=1" "$(cat "$H/.bashrc")"
assert_eq "nur .bashrc: Orchard-Stand umbenannt" "-- user" "$(cat "$H"/.config.vor-zuruecksetzen-*/caelestia/hypr-user.lua 2>/dev/null)"

# --- Sicherung scheitert ohne ~/.config: kein leerer Ordner bleibt zurück ----------------
H="$TMP/h-leer-fail"
mkdir -p "$H"
STUB_TAR_FAIL=1 run_install "$H" --ja --ohne-bilder
assert_eq "leer + tar-Fehler: Exit 1" "1" "$RC"
assert_not_file "$H/.config"

# --- Nicht lesbarer Ordner in ~/.config: nie stiller Abbruch -----------------------------
# GNU tar endet hier mit 2 (Abbruch mit Meldung), bsdtar mit 1.
H="$TMP/h-unlesbar"
make_home "$H"
mkdir -p "$H/.config/gesperrt/tief"
chmod 000 "$H/.config/gesperrt"
run_install "$H" --ja --ohne-bilder
chmod 755 "$H/.config/gesperrt"
assert_eq "unlesbarer Ordner: Erfolg oder sichtbare Meldung" "ja" \
  "$(if [ "$RC" -eq 0 ]; then has "$OUT" "Fertig!"; else has "$OUT" "Fehler: Vollsicherung"; fi)"

# --- Fehlendes yay → Exit 1 mit Hinweis, nichts geändert ---------------------------
H="$TMP/h-noyay"
mkdir -p "$H"
RUN_PATH="$NOYAY" run_install "$H" --ja
assert_eq "ohne yay: Exit 1" "1" "$RC"
assert_eq "ohne yay: Hinweis" "ja" "$(has "$OUT" "yay fehlt")"
assert_eq "ohne yay: nichts installiert" "0" "$(log_count "$H" "-S")"
assert_not_file "$H/.config"

# --- Per curl (kein Checkout): klonen und von dort neu starten ------------------------
H="$TMP/h-curl"
make_home "$H"
RUN_SCRIPT="$TMP/nirgends/install.sh"
mkdir -p "$TMP/nirgends"
OUT="$(cd "$TMP" && PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" ORCHARD_ARCH_RELEASE="$ARCH" ORCHARD_TTY="$TMP/kein-tty" \
  STUB_LOG="$H.log" STUB_INSTALLED="$H.pakete" STUB_GIT_SRC="$REPO" \
  bash -c "$(cat "$REPO/install.sh")" install.sh --dry-run 2>&1 </dev/null)"
RC=$?
assert_eq "curl: Exit 0" "0" "$RC"
assert_eq "curl: geklont" "1" "$(log_count "$H" "^git clone https://github.com/TimKusenko/orchard-dots.git")"
assert_file "$H/.local/share/orchard-dots/install.sh"
assert_eq "curl: Probelauf aus dem Klon" "ja" "$(has "$OUT" "Probelauf – nichts geändert")"
OUT="$(cd "$TMP" && PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" ORCHARD_ARCH_RELEASE="$ARCH" ORCHARD_TTY="$TMP/kein-tty" \
  STUB_LOG="$H.log" STUB_INSTALLED="$H.pakete" STUB_GIT_SRC="$REPO" \
  bash -c "$(cat "$REPO/install.sh")" install.sh --dry-run 2>&1 </dev/null)"
assert_eq "curl zweimal: pull statt clone" "1" "$(log_count "$H" "pull --ff-only")"
assert_eq "curl zweimal: kein zweiter clone" "1" "$(log_count "$H" "^git clone")"


# --- Klonen scheitert → verständliche Meldung ------------------------------------------
H="$TMP/h-klonfehler"
mkdir -p "$H"
OUT="$(cd "$TMP" && PATH="$STUBS:$PATH" STUB_GIT_FAIL=1 ORCHARD_TEST_ROOT="$H" ORCHARD_ARCH_RELEASE="$ARCH" \
  STUB_LOG="$H.log" STUB_GIT_SRC="$REPO" bash -c "$(cat "$REPO/install.sh")" install.sh --dry-run 2>&1 </dev/null)"
RC=$?
assert_eq "Klon scheitert: Exit 1" "1" "$RC"
assert_eq "Klon scheitert: Meldung" "ja" "$(has "$OUT" "Besteht eine Internetverbindung?")"

# --- Unvollständiger Klon: kein Endlos-Neustart ------------------------------------
H="$TMP/h-kaputt"
mkdir -p "$H" "$TMP/kaputt-src"
cp "$REPO/install.sh" "$TMP/kaputt-src/"
OUT="$(cd "$TMP" && PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$H" ORCHARD_ARCH_RELEASE="$ARCH" ORCHARD_TTY="$TMP/kein-tty" \
  STUB_LOG="$H.log" STUB_INSTALLED="$H.pakete" STUB_GIT_SRC="$TMP/kaputt-src" \
  bash -c "$(cat "$REPO/install.sh")" install.sh --dry-run 2>&1 </dev/null)"
RC=$?
assert_eq "kaputter Klon: Exit 1" "1" "$RC"
assert_eq "kaputter Klon: Meldung" "ja" "$(has "$OUT" "ist unvollständig")"
assert_eq "kaputter Klon: genau ein git-Aufruf" "1" "$(log_count "$H" "^git")"
H="$TMP/h-reexec"
mkdir -p "$H"
OUT="$(cd "$TMP" && PATH="$STUBS:$PATH" ORCHARD_REEXEC=1 ORCHARD_TEST_ROOT="$H" ORCHARD_ARCH_RELEASE="$ARCH" \
  STUB_LOG="$H.log" STUB_GIT_SRC="$REPO" bash -c "$(cat "$REPO/install.sh")" install.sh --dry-run 2>&1 </dev/null)"
RC=$?
assert_eq "Neustart ohne Checkout: Exit 1" "1" "$RC"
assert_eq "Neustart ohne Checkout: Meldung" "ja" "$(has "$OUT" "ist unvollständig")"
assert_eq "Neustart ohne Checkout: kein git" "0" "$(log_count "$H" "^git")"

finish
