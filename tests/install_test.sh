#!/usr/bin/env bash
# Prüft install.sh und uninstall.sh gegen ein Fake-Home (ORCHARD_TEST_ROOT),
# ein kleines Fake-Repo und Stub-Befehle (pacman, yay, sudo, caelestia, git, curl, id).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"

TMP="$(mktemp -d)"
trap 'chmod -R u+rwx "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT

# --- Fake-Repo (Checkout) ----------------------------------------------------
REPO="$TMP/repo"
mkdir -p "$REPO/dev" "$REPO/packages" "$REPO/shell/modules" "$REPO/overlay/caelestia" "$REPO/home/.local/bin"
cp "$ROOT/install.sh" "$ROOT/uninstall.sh" "$ROOT/zuruecksetzen.sh" "$REPO/" 2>/dev/null
cp "$ROOT/dev/sync.sh" "$REPO/dev/"
cp "$ROOT/home/.local/bin/orchard-wallpapers" "$ROOT/home/.local/bin/orchard-apps" "$ROOT/home/.local/bin/orchard-style" "$REPO/home/.local/bin/"
cp -R "$ROOT/styles" "$REPO/"
cp "$ROOT/packages/apps.txt" "$REPO/packages/"
printf '# Kommentar\nopenssh\n\nrsync   # mit Kommentar\njq\n' >"$REPO/packages/pacman.txt"
echo "// shell" >"$REPO/shell/shell.qml"
echo "// modul" >"$REPO/shell/modules/a.qml"
echo '{"orchard":true}' >"$REPO/overlay/caelestia/shell.json"
echo "return {}" >"$REPO/overlay/caelestia/hypr-vars.lua"
echo "-- user" >"$REPO/overlay/caelestia/hypr-user.lua"
echo '{"desktop":true}' >"$REPO/overlay/caelestia/orchard.json"

ARCH="$TMP/arch-release"
touch "$ARCH"

# --- Stubs -------------------------------------------------------------------
STUBS="$TMP/stubs"
mkdir -p "$STUBS"
cat >"$STUBS/pacman" <<'EOF'
#!/bin/sh
echo "pacman $*" >>"$STUB_LOG"
case "$1" in
  -Q)
    shift
    for p in "$@"; do grep -qx "$p" "$STUB_INSTALLED" 2>/dev/null || exit 1; done
    exit 0
    ;;
  -S)
    shift
    for p in "$@"; do
      case "$p" in -*) ;; *) grep -qx "$p" "$STUB_INSTALLED" 2>/dev/null || echo "$p" >>"$STUB_INSTALLED" ;; esac
    done
    ;;
esac
exit 0
EOF
# yay: STUB_YAY_FEHLT="<Paket>:<n>" lässt die ersten n Versuche mit diesem Paket scheitern.
{
  cat <<'EOF'
#!/bin/sh
echo "yay $*" >>"$STUB_LOG"
p="${STUB_YAY_FEHLT%%:*}"
case " $* " in
  *" ${p:-nie} "*) [ "$(grep -c "^yay .*$p" "$STUB_LOG")" -gt "${STUB_YAY_FEHLT#*:}" ] || exit "${STUB_YAY_RC:-1}" ;;
esac
EOF
  sed '1,2d' "$STUBS/pacman"
} >"$STUBS/yay"
cat >"$STUBS/sudo" <<'EOF'
#!/bin/sh
echo "sudo $*" >>"$STUB_LOG"
case "$*" in *" ${STUB_SUDO_FAIL:-nie}") exit 1 ;; esac
exec "$@"
EOF
cat >"$STUBS/caelestia" <<'EOF'
#!/bin/sh
echo "caelestia $*" >>"$STUB_LOG"
if [ "$1" = install ]; then
  mkdir -p "$ORCHARD_TEST_ROOT/.config/hypr"
  echo 'package.path = home .. "/.config/caelestia/?.lua"' >"$ORCHARD_TEST_ROOT/.config/hypr/hyprland.lua"
  [ -z "${STUB_CAELESTIA_FAIL:-}" ] || exit 1 # mitten im Einrichten abgebrochen
  for p in "$ORCHARD_TEST_ROOT"/.mozilla/firefox/*.default*; do # wie manifest.toml der Dots
    [ -d "$p" ] || continue
    mkdir -p "$p/chrome"
    rm -f "$p/user.js"
    echo "// caelestia" >"$p/user.js"
    echo "/* caelestia */" >"$p/chrome/userChrome.css"
  done
fi
exit 0
EOF
cat >"$STUBS/git" <<'EOF'
#!/bin/sh
echo "git $*" >>"$STUB_LOG"
if [ "$1" = clone ]; then
  [ -n "${STUB_GIT_FAIL:-}" ] && exit 128
  for last in "$@"; do :; done
  cp -R "$STUB_GIT_SRC" "$last" && mkdir -p "$last/.git"
fi
exit 0
EOF
cat >"$STUBS/curl" <<'EOF'
#!/bin/sh
echo "curl $*" >>"$STUB_LOG"
exit 22
EOF
cat >"$STUBS/id" <<'EOF'
#!/bin/sh
if [ "$1" = -u ]; then echo "${STUB_UID:-1000}"; else /usr/bin/id "$@"; fi
EOF
# tar: protokolliert und ruft das echte tar. STUB_TAR_FAIL → Fehler ohne Archiv,
# STUB_TAR_LEER → 0-Byte-Archiv mit Exit 0.
REAL_TAR="$(command -v tar)"
cat >"$STUBS/tar" <<STUBENDE
#!/bin/sh
echo "tar \$*" >>"\$STUB_LOG"
case "\$1" in
  -c*)
    [ -n "\${STUB_TAR_FAIL:-}" ] && { echo "tar: kaputt" >&2; exit 2; }
    [ -n "\${STUB_TAR_LEER:-}" ] && { : >"\$2"; exit 0; }
    ;;
esac
exec "$REAL_TAR" "\$@"
STUBENDE
chmod +x "$STUBS"/*

# Stub-Verzeichnis ohne yay und mit nur den nötigen Systemwerkzeugen (auch auf Arch).
# gzip: GNU tar ruft es für -z als eigenes Programm auf (bsdtar packt selbst).
NOYAY="$TMP/stubs-ohne-yay"
mkdir -p "$NOYAY"
for s in pacman sudo caelestia git curl id; do ln -s "$STUBS/$s" "$NOYAY/$s"; done
for tool in bash sh cat grep sed mkdir cp rm date find sort dirname basename mv tr cut ls cksum cmp rsync touch head wc \
  tar gzip du readlink tail awk chmod rmdir sleep diff mktemp env; do
  p="$(command -v "$tool")" && ln -s "$p" "$NOYAY/$tool"
done

# run <home> <args…>; setzt OUT und RC. Weitere Umgebung per Variablen davor.
run_install() {
  local h="$1"
  shift
  OUT="$(PATH="${RUN_PATH:-$STUBS:$PATH}" ORCHARD_TEST_ROOT="$h" ORCHARD_ARCH_RELEASE="${RUN_ARCH:-$ARCH}" \
    ORCHARD_TTY="${RUN_TTY:-$TMP/kein-tty}" STUB_LOG="$h.log" STUB_INSTALLED="$h.pakete" \
    STUB_UID="${RUN_UID:-1000}" STUB_GIT_SRC="$REPO" ORCHARD_PAUSE=0 bash "${RUN_SCRIPT:-$REPO/install.sh}" "$@" 2>&1 </dev/null)"
  RC=$?
}
run_uninstall() {
  local h="$1"
  shift
  OUT="$(PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$h" STUB_LOG="$h.log" bash "$REPO/uninstall.sh" "$@" 2>&1 </dev/null)"
  RC=$?
}
has() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac; }
snapshot() { (cd "$1" && find . -print | sort && find . -type f -exec cksum {} + | sort); }
log_count() { if [ -f "$1.log" ]; then grep -c -- "$2" "$1.log" || true; else echo 0; fi; }

# Grundzustand: Caelestia schon eingerichtet, eigene shell.json und hypr-vars.lua.
make_home() {
  local h="$1"
  mkdir -p "$h/.config/hypr" "$h/.config/caelestia/monitors"
  echo 'require("hypr-vars") -- /.config/caelestia/' >"$h/.config/hypr/hyprland.lua"
  echo '{"meins":1}' >"$h/.config/caelestia/shell.json"
  echo "-- meine vars" >"$h/.config/caelestia/hypr-vars.lua"
  echo '{"state":1}' >"$h/.config/caelestia/monitors/x.json"
  printf 'caelestia-cli\ncaelestia-shell\nopenssh\n' >"$h.pakete"
}

# --- root → Exit 1 ------------------------------------------------------------
H="$TMP/h-root"
make_home "$H"
RUN_UID=0 run_install "$H" --ja
assert_eq "root: Exit 1" "1" "$RC"
assert_eq "root: Meldung" "ja" "$(has "$OUT" "nicht als root")"
assert_eq "root: nichts installiert" "0" "$(log_count "$H" "-S")"

# --- Kein Arch → Exit 1 ------------------------------------------------------
H="$TMP/h-arch"
make_home "$H"
RUN_ARCH="$TMP/gibtsnicht" run_install "$H" --ja
assert_eq "kein Arch: Exit 1" "1" "$RC"
assert_eq "kein Arch: Meldung" "ja" "$(has "$OUT" "nur für Arch Linux")"

# --- --dry-run ----------------------------------------------------------------
H="$TMP/h-dry"
make_home "$H"
vorher="$(snapshot "$H")"
run_install "$H" --dry-run
assert_eq "--dry-run: Exit 0" "0" "$RC"
assert_eq "--dry-run: Dateibaum unverändert" "$vorher" "$(snapshot "$H")"
assert_eq "--dry-run: Meldung" "ja" "$(has "$OUT" "Probelauf – nichts geändert")"
assert_eq "--dry-run: zeigt fehlendes Paket jq" "ja" "$(has "$OUT" "jq")"
assert_eq "--dry-run: zeigt fehlendes Paket rsync" "ja" "$(has "$OUT" "rsync")"
assert_eq "--dry-run: installiertes openssh nicht als fehlend" "nein" "$(has "$OUT" "openssh")"
assert_eq "--dry-run: zeigt Zielpfad quickshell" "ja" "$(has "$OUT" ".config/quickshell/caelestia/")"
assert_eq "--dry-run: zeigt orchard.json" "ja" "$(has "$OUT" ".config/caelestia/orchard.json")"
assert_eq "--dry-run: zeigt Bilderordner" "ja" "$(has "$OUT" "Pictures/Wallpapers/serpantinum")"
assert_eq "--dry-run: kein Installieren" "0" "$(log_count "$H" "-S")"
assert_eq "--dry-run: kein sudo" "0" "$(log_count "$H" "^sudo")"
assert_eq "--dry-run: kein yay" "0" "$(log_count "$H" "^yay")"
assert_eq "--dry-run: nennt Vollsicherung (Ursprung)" "ja" "$(has "$OUT" "Würde ~/.config komplett sichern nach $H/.local/share/orchard-dots-backup/komplett-ursprung-")"
assert_eq "--dry-run: kein tar" "0" "$(log_count "$H" "^tar")"

# --- Ohne --ja, Antwort „n“ → Exit 0, nichts geändert --------------------------
H="$TMP/h-nein"
make_home "$H"
echo n >"$TMP/antwort-n"
vorher="$(snapshot "$H")"
RUN_TTY="$TMP/antwort-n" run_install "$H"
assert_eq "Antwort n: Exit 0" "0" "$RC"
assert_eq "Antwort n: Frage gestellt" "ja" "$(has "$OUT" "Fortfahren? [j/N]")"
assert_eq "Antwort n: Dateibaum unverändert" "$vorher" "$(snapshot "$H")"
assert_eq "Antwort n: nichts installiert" "0" "$(log_count "$H" "-S")"

# --- Ohne --ja und ohne Terminal → sicherer Abbruch --------------------------
H="$TMP/h-kein-tty"
make_home "$H"
vorher="$(snapshot "$H")"
run_install "$H"
assert_eq "kein Terminal: Exit 1" "1" "$RC"
assert_eq "kein Terminal: Hinweis auf --ja" "ja" "$(has "$OUT" "--ja")"
assert_eq "kein Terminal: Dateibaum unverändert" "$vorher" "$(snapshot "$H")"

# --- Antwort „j“ per Terminal → installiert -----------------------------------
H="$TMP/h-ja"
make_home "$H"
echo j >"$TMP/antwort-j"
RUN_TTY="$TMP/antwort-j" run_install "$H" --ohne-bilder
assert_eq "Antwort j: Exit 0" "0" "$RC"
assert_eq "Antwort j: Overlay angekommen" "-- user" "$(cat "$H/.config/caelestia/hypr-user.lua")"
assert_eq "Antwort j: eigene hypr-vars.lua bleibt" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua")"

# --- --ja mit eigener hypr-user.lua: bleibt wie alle Einstellungen ---
H="$TMP/h-voll"
make_home "$H"
echo "-- mein user" >"$H/.config/caelestia/hypr-user.lua"
hypr_vorher="$(snapshot "$H/.config/hypr")"
run_install "$H" --ja --ohne-bilder --kein-stil
assert_eq "--ja: Exit 0" "0" "$RC"
BK="$H/.local/share/orchard-dots-backup"
backups() { find "$BK" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sed 's|.*/||' | sort; }
first="$(backups | head -n1)"
assert_eq "--ja: genau eine Sicherung" "1" "$(backups | wc -l | tr -d ' ')"
assert_not_file "$BK/$first/.config/caelestia/hypr-user.lua"
assert_not_file "$H/.config/caelestia/hypr-user.lua.vor-orchard"
assert_eq "--ja: eigene hypr-user.lua bleibt" "-- mein user" "$(cat "$H/.config/caelestia/hypr-user.lua")"
assert_eq "--ja: eigene hypr-vars.lua bleibt" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua")"
assert_eq "--ja: eigene shell.json bleibt (Einstellung des Nutzers)" '{"meins":1}' "$(cat "$H/.config/caelestia/shell.json")"
assert_eq "--ja: Paketliste gesichert" "jq rsync" "$(sort "$BK/$first/.orchard-pakete" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
assert_file "$H/.config/caelestia/orchard.json"
assert_file "$H/.config/quickshell/caelestia/shell.qml"
assert_file "$H/.local/bin/orchard-wallpapers"
assert_eq "--ja: monitors/ unberührt" '{"state":1}' "$(cat "$H/.config/caelestia/monitors/x.json")"
assert_eq "--ja: fehlende Pakete per sudo pacman --needed" "1" "$(log_count "$H" "^sudo pacman -S --needed .*jq")"
assert_eq "--ja: openssh nicht erneut" "0" "$(log_count "$H" "^sudo pacman -S.*openssh")"
assert_eq "--ja: yay nie mit sudo" "0" "$(log_count "$H" "^sudo yay")"
assert_eq "--ja: Caelestia vorhanden → kein yay" "0" "$(log_count "$H" "^yay")"
assert_eq "--ja: hypr von Caelestia → kein caelestia install" "0" "$(log_count "$H" "^caelestia install")"
assert_eq "--ja: hypr/ unberührt" "$hypr_vorher" "$(snapshot "$H/.config/hypr")"
assert_eq "--ja: --ohne-bilder → kein curl" "0" "$(log_count "$H" "^curl")"
assert_eq "--ja: Hinweis Neustart" "ja" "$(has "$OUT" "caelestia shell -d")"
assert_eq "--ja: Hinweis Rückweg" "ja" "$(has "$OUT" "uninstall.sh")"
komplett() { find "$BK" -mindepth 1 -maxdepth 1 -type f -name 'komplett-*.tar.gz' 2>/dev/null | sort; }
assert_eq "--ja: genau eine Vollsicherung" "1" "$(komplett | wc -l | tr -d ' ')"
assert_eq "--ja: Vollsicherung enthält alte hypr-vars.lua" "-- meine vars" \
  "$(tar -xzOf "$(komplett | head -n1)" .config/caelestia/hypr-vars.lua 2>/dev/null </dev/null)"
assert_eq "--ja: Hinweis zuruecksetzen.sh" "ja" "$(has "$OUT" "zuruecksetzen.sh (geht auch in der Text-Konsole, Strg+Alt+F3)")"
assert_eq "--ja: Pfad der Vollsicherung genannt" "ja" "$(has "$OUT" "$(komplett | head -n1)")"
assert_eq "--ja: erste Vollsicherung ist der Ursprung" "ja" "$(komplett | head -n1 | grep -q '/komplett-ursprung-[0-9]\{8\}-[0-9]\{6\}\.tar\.gz$' && echo ja || echo nein)"
assert_file "$BK/zuruecksetzen.sh"
assert_eq "--ja: Notausgang-Kopie gleich dem Repo-Skript" "ja" "$(cmp -s "$BK/zuruecksetzen.sh" "$REPO/zuruecksetzen.sh" && echo ja || echo nein)"
assert_eq "--ja: Hinweis auf Notausgang im Sicherungsordner" "ja" "$(has "$OUT" "bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh")"
assert_eq "--ja: Hinweis Login-Shell" "ja" "$(has "$OUT" "chsh -s /bin/bash")"

# --- Zweiter Lauf → neue Sicherung, keine doppelten Pakete ----------------------
sleep 1
echo "-- zwischendurch" >"$H/.config/caelestia/hypr-user.lua"
echo '{"zwischendurch":1}' >"$H/.config/caelestia/shell.json"
run_install "$H" --ja --ohne-bilder --kein-stil
assert_eq "zweiter Lauf: Exit 0" "0" "$RC"
assert_eq "zweiter Lauf: zwei Sicherungen" "2" "$(backups | wc -l | tr -d ' ')"
assert_eq "zweiter Lauf: normale Vollsicherung neben dem Ursprung" "1 1" \
  "$(find "$BK" -maxdepth 1 -name 'komplett-ursprung-*.tar.gz' | wc -l | tr -d ' ') $(find "$BK" -maxdepth 1 -name 'komplett-[0-9]*.tar.gz' | wc -l | tr -d ' ')"
second="$(backups | tail -n1)"
assert_not_file "$BK/$second/.config/caelestia/hypr-user.lua"
assert_eq "zweiter Lauf: hypr-user.lua bleibt" "-- zwischendurch" "$(cat "$H/.config/caelestia/hypr-user.lua")"
assert_eq "zweiter Lauf: shell.json bleibt" '{"zwischendurch":1}' "$(cat "$H/.config/caelestia/shell.json")"
assert_eq "zweiter Lauf: jq nur einmal installiert" "1" "$(log_count "$H" "^pacman -S .*jq")"
assert_eq "zweiter Lauf: hypr/ unberührt" "$hypr_vorher" "$(snapshot "$H/.config/hypr")"

# --- uninstall.sh → Zustand vor Orchard ------------------------------------------
run_uninstall "$H" --dry-run
assert_eq "uninstall --dry-run: Exit 0" "0" "$RC"
assert_eq "uninstall --dry-run: nichts geändert" "-- zwischendurch" "$(cat "$H/.config/caelestia/hypr-user.lua")"
run_uninstall "$H"
assert_eq "uninstall: Exit 0" "0" "$RC"
assert_eq "uninstall: eigene hypr-user.lua bleibt mit den Änderungen" "-- zwischendurch" "$(cat "$H/.config/caelestia/hypr-user.lua" 2>/dev/null)"
assert_eq "uninstall: hypr-vars.lua bleibt" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua" 2>/dev/null)"
assert_eq "uninstall: eigene shell.json bleibt mit den Änderungen" '{"zwischendurch":1}' "$(cat "$H/.config/caelestia/shell.json" 2>/dev/null)"
assert_not_file "$H/.config/quickshell/caelestia"
assert_not_file "$H/.config/caelestia/orchard.json"
assert_not_file "$H/.config/caelestia/hypr-vars.lua.vor-orchard"
assert_not_file "$H/.config/caelestia/shell.json.vor-orchard"
assert_not_file "$H/.config/caelestia/.orchard-erstlauf"
assert_not_file "$H/.local/bin/orchard-wallpapers"
assert_eq "uninstall: monitors/ unberührt" '{"state":1}' "$(cat "$H/.config/caelestia/monitors/x.json")"
assert_eq "uninstall: hypr/ unberührt" "$hypr_vorher" "$(snapshot "$H/.config/hypr")"
assert_eq "uninstall: Hinweis nur auf installierte Pakete" "ja" "$(has "$OUT" "sudo pacman -Rns rsync jq")"
assert_eq "uninstall: openssh war schon da → kein Hinweis" "nein" "$(has "$OUT" "openssh")"
assert_eq "uninstall: Caelestia war schon da → kein yay-Hinweis" "nein" "$(has "$OUT" "yay -Rns")"
assert_eq "uninstall: Hinweis auf Sync-Dateien" "ja" "$(has "$OUT" "  ~/.local/bin/orchard-*")"
assert_eq "uninstall: Hinweis leere Ordner" "ja" "$(has "$OUT" "Leere Ordner")"
assert_eq "uninstall: Hinweis spätere Stände" "ja" "$(has "$OUT" "spätere Stände")"
assert_eq "uninstall: Vollsicherungen bleiben liegen" "2" "$(komplett | wc -l | tr -d ' ')"
assert_eq "uninstall: nennt Notausgang im Sicherungsordner" "ja" "$(has "$OUT" "bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh")"
run_uninstall "$H"
assert_eq "uninstall zweimal: Exit 0" "0" "$RC"
assert_eq "uninstall zweimal: nichts zu tun" "ja" "$(has "$OUT" "Orchard ist nicht installiert – nichts zu tun.")"
assert_eq "uninstall zweimal: hypr-vars.lua bleibt" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua" 2>/dev/null)"
H="$TMP/h-nie"
mkdir -p "$H"
run_uninstall "$H"
assert_eq "uninstall ohne Installation: Exit 0" "0" "$RC"
assert_eq "uninstall ohne Installation: Meldung" "ja" "$(has "$OUT" "nichts zu tun")"

# --- Später hinzugekommene Overlay-Datei: aus der frühesten kennenden Sicherung ------
H="$TMP/h-spaeter"
make_home "$H"
run_install "$H" --ja --ohne-bilder
mv "$REPO/overlay/caelestia/orchard.json" "$TMP/orchard.json.weg"
echo "neu" >"$REPO/overlay/caelestia/spaeter.json"
echo "eigen" >"$H/.config/caelestia/spaeter.json"
sleep 1
run_install "$H" --ja --ohne-bilder
assert_eq "später: Overlay ersetzt eigene Datei" "neu" "$(cat "$H/.config/caelestia/spaeter.json")"
run_uninstall "$H"
assert_eq "später: eigene Datei aus späterer Sicherung zurück" "eigen" "$(cat "$H/.config/caelestia/spaeter.json" 2>/dev/null)"
assert_not_file "$H/.config/caelestia/orchard.json"
rm -f "$REPO/overlay/caelestia/spaeter.json"
mv "$TMP/orchard.json.weg" "$REPO/overlay/caelestia/orchard.json"

# --- hypr-user.lua gab es vorher nicht: uninstall entfernt sie, Eigenes daraus geht nicht verloren ---
H="$TMP/h-user-neu"
make_home "$H"
davor="$(snapshot "$H/.config")"
run_install "$H" --ja --ohne-bilder --kein-stil
run_uninstall "$H"
assert_eq "hypr-user.lua neu: uninstall stellt ~/.config genau her" "$davor" "$(snapshot "$H/.config" | grep -v '^\./quickshell$')"
assert_eq "hypr-user.lua neu, unverändert: keine Ablage" "0" "$(find "$H/.local/share/orchard-dots-backup" -name 'entfernt-*' | wc -l | tr -d ' ')"
run_install "$H" --ja --ohne-bilder --kein-stil
echo "-- mein bind" >>"$H/.config/caelestia/hypr-user.lua"
run_uninstall "$H" --dry-run
assert_eq "hypr-user.lua geändert: Probelauf nennt die Ablage, legt sie nicht an" "ja 0" \
  "$(has "$OUT" "orchard-dots-backup/entfernt-") $(find "$H/.local/share/orchard-dots-backup" -name 'entfernt-*' | wc -l | tr -d ' ')"
run_uninstall "$H"
assert_eq "hypr-user.lua geändert: ~/.config genau wie davor" "0 $davor" "$RC $(snapshot "$H/.config" | grep -v '^\./quickshell$')"
assert_eq "hypr-user.lua geändert: Fassung liegt in der Ablage, genannt" "-- mein bind ja" \
  "$(tail -n1 "$H"/.local/share/orchard-dots-backup/entfernt-*/hypr-user.lua 2>/dev/null) $(has "$OUT" "orchard-dots-backup/entfernt-")"

# --- Frühere Orchard-Version hat hypr-user.lua überschrieben: uninstall holt trotzdem das Original ---
H="$TMP/h-user-alt"
make_home "$H"
echo "-- original" >"$H/.config/caelestia/hypr-user.lua"
davor="$(snapshot "$H/.config")"
run_install "$H" --ja --ohne-bilder --kein-stil
for b in "$H/.local/share/orchard-dots-backup"/*/; do # so sah es nach der alten Version aus
  mkdir -p "$b.config/caelestia"
  echo "-- original" >"$b.config/caelestia/hypr-user.lua"
  echo ".config/caelestia/hypr-user.lua" >>"$b.orchard-ziele"
done
echo "-- original" >"$H/.config/caelestia/hypr-user.lua.vor-orchard"
echo "-- user" >"$H/.config/caelestia/hypr-user.lua"
sleep 1
run_install "$H" --ja --ohne-bilder --kein-stil
run_uninstall "$H"
assert_eq "Umstieg von alter Version: ~/.config genau wie davor" "0 $davor" "$RC $(snapshot "$H/.config" | grep -v '^\./quickshell$')"

# --- Sync mit früheren Fassungen der Startdateien vor der ersten Installation ---
alte_fassung() { # alte_fassung <name> <nummer>: frühere Fassungen aus overlay/caelestia/
  case "$1-$2" in
    hypr-vars.lua-*) printf '%s\n' "-- Orchard: eigene Hyprland-Variablen für Caelestia (Startpunkt für Etappe 3)." \
      "-- Hier Werte eintragen, die Caelestias Standard überschreiben sollen." "return {}" ;;
    hypr-user.lua-1) printf '%s\n' "-- Orchard: eigene Hyprland-Anweisungen für Caelestia (Startpunkt für Etappe 3)." \
      "-- Diese Datei ist absichtlich leer; Einträge kommen später hinzu." ;;
    hypr-user.lua-2) printf '%s\n' "-- Orchard: eigene Hyprland-Anweisungen für Caelestia." \
      "-- Absichtlich leer. Achtung: Jede Installation überschreibt diese Datei; die alte Fassung" \
      "-- liegt danach in ~/.local/share/orchard-dots-backup/<Zeitpunkt>/." ;;
  esac
}
for nr in 1 2; do
  for stil in --kein-stil --stil; do
    H="$TMP/h-alte-fassung-$nr$stil"
    mkdir -p "$H/.config/caelestia" "$H/.config/hypr"
    echo 'require("hypr-vars") -- /.config/caelestia/' >"$H/.config/hypr/hyprland.lua"
    touch "$H/.config/caelestia/.orchard-erstlauf"
    for f in hypr-vars.lua hypr-user.lua; do alte_fassung "$f" "$nr" >"$H/.config/caelestia/$f"; done
    if [ "$stil" = --stil ]; then run_install "$H" --ja --ohne-bilder --stil apple; else run_install "$H" --ja --ohne-bilder --kein-stil; fi
    run_uninstall "$H"
    assert_eq "alte Fassung $nr, $stil: uninstall entfernt die Startdateien" "0 " "$RC $(find "$H/.config/caelestia" -mindepth 1 2>/dev/null)"
    assert_eq "alte Fassung $nr, $stil: keine unnötige Ablage" "0" "$(find "$H/.local/share/orchard-dots-backup" -name 'entfernt-*' | wc -l | tr -d ' ')"
  done
done

# --- Englische Optionsnamen ---
H="$TMP/h-englisch"
make_home "$H"
run_install "$H" --yes --no-wallpapers --no-style
assert_eq "--yes --no-wallpapers: installiert ohne Frage und ohne Bilder" "0 nein 0" "$RC $(has "$OUT" "Fortfahren?") $(log_count "$H" "^curl")"
assert_file "$H/.config/quickshell/caelestia/shell.qml"
for L in de en; do
  OUT="$(ORCHARD_LANG=$L bash "$ROOT/install.sh" --help)"
  assert_eq "install.sh --help ($L) nennt beide Namen" "ja ja ja ja" \
    "$(has "$OUT" "--ja") $(has "$OUT" "--yes") $(has "$OUT" "--ohne-bilder") $(has "$OUT" "--no-wallpapers")"
done

# --- Manipulierte Zielliste: ., ./x, x/., a//b werden ignoriert -------------------
H="$TMP/h-safe"
make_home "$H"
run_install "$H" --ja --ohne-bilder
for b in "$H/.local/share/orchard-dots-backup"/*/; do
  printf '.\n./.config\n.config/.\n.config//caelestia\n' >>"$b.orchard-neu"
  printf '.\n./.config\n.config/.\n.config//caelestia\n' >>"$b.orchard-ziele"
done
run_uninstall "$H"
assert_eq "safe_rel: Exit 0" "0" "$RC"
assert_file "$H/.config/hypr/hyprland.lua"
assert_eq "safe_rel: hypr-vars.lua zurück" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua" 2>/dev/null)"
assert_file "$H/.config/caelestia/monitors/x.json"

# --- Leerzeile in .orchard-ziele: normale Wiederherstellung, kein Sicherungsordner im Home --
top_level() { find "$1" -mindepth 1 -maxdepth 1 | sort; }
H="$TMP/h-leer"
make_home "$H"
run_install "$H" --ja --ohne-bilder
for b in "$H/.local/share/orchard-dots-backup"/*/; do printf '\n   \n' >>"$b.orchard-ziele"; done
vorher_top="$(top_level "$H")"
run_uninstall "$H"
assert_eq "Leerzeile: Exit 0" "0" "$RC"
assert_eq "Leerzeile: hypr-vars.lua zurück" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua" 2>/dev/null)"
assert_eq "Leerzeile: keine neuen Einträge im Home" "$vorher_top" "$(top_level "$H")"
for b in "$H/.local/share/orchard-dots-backup"/*/; do
  b="${b%/}"
  assert_not_file "$H/${b##*/}"
done

# --- Symlink als Shell-Ordner: Linkziel überlebt install und uninstall ----------------
H="$TMP/h-link"
make_home "$H"
ECHT="$TMP/echt-qs"
mkdir -p "$ECHT" "$H/.config/quickshell"
echo "meins" >"$ECHT/meins.qml"
ln -s "$ECHT" "$H/.config/quickshell/caelestia"
run_install "$H" --ja --ohne-bilder
assert_eq "Link: Exit 0" "0" "$RC"
assert_eq "Link: Datei im Linkziel überlebt install" "meins" "$(cat "$ECHT/meins.qml" 2>/dev/null)"
assert_not_file "$ECHT/shell.qml"
assert_eq "Link: jetzt echter Ordner" "nein" "$([ -L "$H/.config/quickshell/caelestia" ] && echo ja || echo nein)"
assert_file "$H/.config/quickshell/caelestia/shell.qml"
run_uninstall "$H"
assert_eq "Link: nach uninstall wieder Link" "$ECHT" "$(readlink "$H/.config/quickshell/caelestia")"
assert_eq "Link: Datei im Linkziel überlebt uninstall" "meins" "$(cat "$ECHT/meins.qml" 2>/dev/null)"

# --- Vorher vorhandenes quickshell/caelestia bleibt nach uninstall ---------------
H="$TMP/h-qs"
make_home "$H"
mkdir -p "$H/.config/quickshell/caelestia"
echo alt >"$H/.config/quickshell/caelestia/shell.qml"
run_install "$H" --ja --ohne-bilder
assert_eq "qs vorhanden: ersetzt" "// shell" "$(cat "$H/.config/quickshell/caelestia/shell.qml")"
run_uninstall "$H"
assert_eq "qs vorhanden: nach uninstall wieder alt" "alt" "$(cat "$H/.config/quickshell/caelestia/shell.qml" 2>/dev/null)"
assert_not_file "$H/.config/quickshell/caelestia/modules"

# --- Live-Sync vor der Installation → uninstall gibt den Stand vor Orchard zurück ---
H="$TMP/h-sync-vorher"
make_home "$H"
ORCHARD_REPO="$REPO" ORCHARD_TARGET="$H" bash "$REPO/dev/sync.sh" >/dev/null 2>&1
assert_eq "Sync vorher: Overlay angekommen" "-- user" "$(cat "$H/.config/caelestia/hypr-user.lua")"
assert_file "$H/.config/caelestia/.orchard-erstlauf"
run_install "$H" --ja --ohne-bilder
assert_eq "Sync vorher: install Exit 0" "0" "$RC"
run_uninstall "$H"
assert_eq "Sync vorher: uninstall Exit 0" "0" "$RC"
assert_eq "Sync vorher: ursprüngliche hypr-vars.lua zurück" "-- meine vars" "$(cat "$H/.config/caelestia/hypr-vars.lua" 2>/dev/null)"
assert_eq "Sync vorher: ursprüngliche shell.json bleibt" '{"meins":1}' "$(cat "$H/.config/caelestia/shell.json" 2>/dev/null)"
assert_not_file "$H/.config/caelestia/.orchard-erstlauf"
assert_not_file "$H/.config/caelestia/hypr-vars.lua.vor-orchard"
assert_not_file "$H/.config/caelestia/orchard.json"
assert_eq "Sync vorher: monitors/ unberührt" '{"state":1}' "$(cat "$H/.config/caelestia/monitors/x.json")"

# --- Sync vorher, Shell-Ordner mit .git: wird gesichert und kommt zurück -----------------
H="$TMP/h-sync-git"
make_home "$H"
mkdir -p "$H/.config/quickshell/caelestia/.git"
echo "ref: refs/heads/main" >"$H/.config/quickshell/caelestia/.git/HEAD"
echo "meine shell" >"$H/.config/quickshell/caelestia/shell.qml"
ORCHARD_REPO="$REPO" ORCHARD_TARGET="$H" bash "$REPO/dev/sync.sh" >/dev/null 2>&1
run_install "$H" --ja --ohne-bilder
assert_eq "Sync+git: install Exit 0" "0" "$RC"
run_uninstall "$H"
assert_eq "Sync+git: uninstall Exit 0" "0" "$RC"
assert_eq "Sync+git: .git/HEAD überlebt" "ref: refs/heads/main" "$(cat "$H/.config/quickshell/caelestia/.git/HEAD" 2>/dev/null)"

# --- Sync vorher, alte shell.json.vor-orchard: jetziger Stand bleibt in der Sicherung -----
H="$TMP/h-sync-stand"
make_home "$H"
ORCHARD_REPO="$REPO" ORCHARD_TARGET="$H" bash "$REPO/dev/sync.sh" >/dev/null 2>&1
echo '{"zwischenstand":1}' >"$H/.config/caelestia/shell.json"
echo '{"alt":0}' >"$H/.config/caelestia/shell.json.vor-orchard"
run_install "$H" --ja --ohne-bilder
assert_eq "Stand: install Exit 0" "0" "$RC"
run_uninstall "$H"
assert_eq "Stand: uninstall Exit 0" "0" "$RC"
assert_eq "Stand: Original zurück" '{"alt":0}' "$(cat "$H/.config/caelestia/shell.json" 2>/dev/null)"
assert_eq "Stand: jetziger Stand als .orchard-stand gesichert" '{"zwischenstand":1}' \
  "$(cat "$H"/.local/share/orchard-dots-backup/*/.config/caelestia/shell.json.orchard-stand 2>/dev/null)"
assert_eq "Stand: uninstall nennt *.orchard-stand" "ja" "$(has "$OUT" "*.orchard-stand")"

# --- Ohne Paketliste in der Sicherung: kein Paket-Hinweis ------------------------------
H="$TMP/h-ohne-liste"
make_home "$H"
run_install "$H" --ja --ohne-bilder
rm -f "$H/.local/share/orchard-dots-backup"/*/.orchard-pakete "$H/.local/share/orchard-dots-backup"/*/.orchard-aur-pakete
run_uninstall "$H"
assert_eq "ohne Paketliste: Exit 0" "0" "$RC"
assert_eq "ohne Paketliste: kein pacman-Hinweis" "nein" "$(has "$OUT" "pacman -Rns")"
assert_eq "ohne Paketliste: kein yay-Hinweis" "nein" "$(has "$OUT" "yay -Rns")"

# --- Paketliste fehlt nur in einer späteren Sicherung: gar kein Vorschlag ------------
H="$TMP/h-teil-liste"
make_home "$H"
run_install "$H" --ja --ohne-bilder
sleep 1
run_install "$H" --ja --ohne-bilder
rm -f "$(find "$H/.local/share/orchard-dots-backup" -name .orchard-pakete | sort | tail -n1)"
run_uninstall "$H"
assert_eq "Teil-Liste: kein pacman-Hinweis" "nein" "$(has "$OUT" "pacman -Rns")"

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
