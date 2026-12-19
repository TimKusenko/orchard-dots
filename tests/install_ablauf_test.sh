#!/usr/bin/env bash
# Prüft install.sh: Ablauf, uninstall.sh und Live-Sync vor der Installation. Aufgeteilt, damit die Teile gleichzeitig laufen können.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/install-aufbau.sh
. "$ROOT/tests/install-aufbau.sh"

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

finish
