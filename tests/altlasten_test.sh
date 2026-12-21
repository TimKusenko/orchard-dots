#!/usr/bin/env bash
# Prüft bin/orchard-altlasten mit falschem pacman in einem Wegwerf-HOME: alte Fassung der früheren
# Oberfläche (Klon mit Verknüpfungen), neue Fassung (kopierte Dateien, deployedFiles) und das
# Nachräumen nach einer früheren Orchard-Installation.
# shellcheck disable=SC2016,SC2088 # Tilde ist erwarteter Text; die Stubs sollen $-Namen erst selbst auflösen
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
S="$T/stubs"
mkdir -p "$S"
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" >"$S/$1" && chmod +x "$S/$1"; }
cp "$ROOT/tests/attrappe_pacman.sh" "$S/pacman"
stub sudo 'exec "$@"'
stub getent 'echo "x:x:1:1::/h:/usr/bin/fish"'
stub caelestia 'echo "caelestia $*" >>"$LOG"'
stub spicetify 'echo "spicetify $*" >>"$LOG"'

neu() { # neu <name>: leeres Wegwerf-HOME
  H="$T/$1/home" W="$T/$1/wurzel" DB="$T/$1/db" LOG="$T/$1/log"
  mkdir -p "$H/.config" "$W"
  : >"$DB"
  : >"$LOG"
  export DB LOG
}
lauf() { # lauf <befehl…> → AUS, RC
  RC=0
  AUS="$(HOME="$H" ORCHARD_WURZEL="$W" ORCHARD_REPO="$ROOT" PATH="$S:$PATH" ORCHARD_TTY="${TTYDATEI:-/nichts}" python3 "$ROOT/bin/orchard-altlasten" "$@" 2>&1 </dev/null)" || RC=$?
}
hat() { case "$AUS" in *"$1"*) echo ja ;; *) echo nein ;; esac; }
paket() { grep -qx "$1" "$DB" && echo da || echo weg; }
abh() { grep -qx "$1" "$DB.abh" && echo abh || echo explizit; }
stand() { (cd "$H" && find . | sort && ls -la .config) | cksum; }
anzahl() { printf '%s' "$AUS" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(sorted(d), d["anzahl"] == len(d["pakete"]) + len(d["dateien"]), d["anzahl"])'; }

# --- Alte Fassung: Klon mit Verknüpfungen, Meta-Paket ---
neu lage_a
printf '%s\n' caelestia-meta caelestia-shell caelestia-cli quickshell-git qtengine ttf-material-symbols-variable-git \
  foot foot-terminfo btop fastfetch libcava ddcutil qt6-declarative fish starship networkmanager >"$DB"
printf '%s\n' caelestia-shell caelestia-cli quickshell-git qtengine ttf-material-symbols-variable-git foot foot-terminfo \
  btop fastfetch libcava ddcutil qt6-declarative networkmanager >"$DB.abh"
printf '%s\n' 'caelestia-meta caelestia-shell caelestia-cli foot btop fastfetch' \
  'caelestia-shell quickshell-git qtengine libcava ddcutil ttf-material-symbols-variable-git networkmanager' \
  'quickshell-git qt6-declarative' 'foot foot-terminfo' 'quickshell qt6-declarative' >"$DB.deps"
printf '%s\n' foot btop >"$DB.menue"
K="$H/.local/share/caelestia"
mkdir -p "$K/hypr" "$K/fish" "$K/foot" "$K/btop" "$K/fastfetch" "$K/uwsm" "$K/vscode"
echo 'yay -S caelestia-meta' >"$K/install.fish"
echo 'exec-once = caelestia shell' >"$K/hypr/hyprland.conf"
echo 'source caelestia' >"$K/fish/config.fish"
echo x >"$K/foot/foot.ini"
echo s >"$K/starship.toml"
echo '{}' >"$K/vscode/settings.json"
for d in hypr fish foot btop fastfetch uwsm; do ln -s "$K/$d" "$H/.config/$d"; done
ln -s "$K/starship.toml" "$H/.config/starship.toml"
mkdir -p "$H/.config/Code/User" "$H/.local/state/caelestia" "$H/.config/caelestia" "$H/.config/kitty"
ln -s "$K/vscode/settings.json" "$H/.config/Code/User/settings.json"
echo '{}' >"$H/.local/state/caelestia/scheme.json"
echo mein >"$H/.config/kitty/kitty.conf"
ln -s /gibt/es/nicht "$H/.config/mein-link"
vorher="$(stand)"
lauf zeige
assert_eq "alte Fassung: zeige geht" 0 "$RC"
assert_eq "zeige ändert nichts" "$vorher" "$(stand)"
assert_eq "zeige ruft nie sudo" 0 "$(grep -c -- '-Rns \|-D ' "$LOG")"
assert_eq "nennt Kernpakete" "ja ja ja" "$(hat caelestia-meta) $(hat quickshell-git) $(hat ttf-material-symbols-variable-git)"
assert_eq "nennt Waisen" "ja ja" "$(hat libcava) $(hat fastfetch)"
assert_eq "Programme mit Menüeintrag bleiben" "ja" "$(printf '%s\n' "$AUS" | grep -A1 '^Bleiben' | tail -1 | grep -q 'foot.*btop\|btop.*foot' && echo ja)"
assert_eq "nennt den Klon und tote Verknüpfungen nicht doppelt" 1 "$(printf '%s\n' "$AUS" | grep -c '~/.local/share/caelestia$')"
lauf zeige --json
assert_eq "JSON hat genau pakete, dateien, anzahl" "['anzahl', 'dateien', 'pakete'] True" "$(anzahl | cut -d' ' -f1-4)"
assert_eq "JSON nennt Netz, Shell, Terminal-Info nie" "nein nein nein nein" "$(hat '"networkmanager"') $(hat '"fish"') $(hat '"foot-terminfo"') $(hat '"qt6-declarative"')"
echo n >"$T/nein"
TTYDATEI="$T/nein" lauf entferne
assert_eq "Nein ändert nichts" "0 $vorher da" "$RC $(stand) $(paket caelestia-shell)"
lauf entferne
assert_eq "ohne Terminal: Fehler, nichts geändert" "1 $vorher" "$RC $(stand)"
lauf entferne --ja
assert_eq "entfernen geht" 0 "$RC"
[ "$RC" -eq 0 ] || printf '%s\n' "$AUS"
assert_eq "Entfernen fragt pacman selbst (kein --noconfirm)" 1 "$(grep -c '^pacman -Rns caelestia' "$LOG")"
assert_eq "kein --noconfirm beim Entfernen" 0 "$(grep -c -- '-Rns.*--noconfirm' "$LOG")"
assert_eq "alte Leiste wird vorher beendet" 1 "$(grep -c '^caelestia shell -k' "$LOG")"
for p in caelestia-meta caelestia-shell caelestia-cli quickshell-git qtengine ttf-material-symbols-variable-git libcava ddcutil fastfetch; do
  assert_eq "$p ist weg" weg "$(paket "$p")"
done
for p in foot foot-terminfo btop fish starship networkmanager qt6-declarative; do
  assert_eq "$p bleibt" da "$(paket "$p")"
done
assert_eq "Programme sind jetzt ausdrücklich installiert" "explizit explizit" "$(abh foot) $(abh btop)"
assert_eq "Orchards spätere Abhängigkeit bleibt nur Abhängigkeit" abh "$(abh qt6-declarative)"
assert_not_file "$K"
assert_not_file "$H/.local/state/caelestia"
assert_not_file "$H/.config/caelestia"
assert_eq "keine toten Verknüpfungen in die alte Oberfläche" "" "$(find "$H/.config" -type l ! -exec test -e {} \; -print | grep -v mein-link)"
assert_eq "eigene Verknüpfung bleibt" /gibt/es/nicht "$(readlink "$H/.config/mein-link")"
assert_eq "eigenes bleibt" mein "$(cat "$H/.config/kitty/kitty.conf")"
assert_eq "fish bekommt eine leere, eigene Einstellung" "datei # Eigene Einstellungen für fish." \
  "$([ -f "$H/.config/fish/config.fish" ] && [ ! -L "$H/.config/fish" ] && echo datei) $(cat "$H/.config/fish/config.fish")"
assert_eq "Protokoll für den Rückweg" ja "$(grep -q '^paket caelestia-shell$' "$H/.local/share/orchard-dots-backup/alte-oberflaeche-entfernt.txt" && echo ja)"
lauf zeige --json
assert_eq "danach ist nichts mehr da" 0 "$(anzahl | awk '{print $NF}')"

# --- Neue Fassung: Dateien kopiert, Liste unter deployedFiles ---
neu lage_b
printf '%s\n' caelestia-shell caelestia-cli quickshell-git darkly-bin papirus-folders papirus-icon-theme foot fish firefox >"$DB"
printf '%s\n' caelestia-shell quickshell-git darkly-bin >"$DB.abh"
printf '%s\n' firefox >"$DB.menue"
mkdir -p "$H/.config/hypr" "$H/.config/fish/functions" "$H/.config/foot" "$H/.config/btop" "$H/.config/spicetify/Themes/caelestia" \
  "$H/.mozilla/firefox/a.default-release/chrome" "$H/.local/state/caelestia/dots" "$H/.config.bak/x"
echo 'source = ~/.config/caelestia/hypr-vars.conf' >"$H/.config/hypr/hyprland.conf"
echo eigen >"$H/.config/hypr/eigene-monitore.conf"
echo cfg >"$H/.config/fish/config.fish"
echo f >"$H/.config/fish/functions/fish_greeting.fish"
echo f >"$H/.config/foot/foot.ini"
echo mein >"$H/.config/foot/eigenes.ini"
echo 'theme = "caelestia"' >"$H/.config/btop/btop.conf"
echo u >"$H/.mozilla/firefox/a.default-release/user.js"
echo c >"$H/.mozilla/firefox/a.default-release/chrome/userChrome.css"
echo passwoerter >"$H/.mozilla/firefox/a.default-release/logins.json"
printf '[Setting]\ncurrent_theme = caelestia\n' >"$H/.config/spicetify/config-xpui.ini"
jq -n --arg h "$H" '{version: 1, deployedFiles: {
  ($h + "/.config/hypr/hyprland.conf"): "hypr/hyprland.conf", ($h + "/.config/fish/config.fish"): "fish/config.fish",
  ($h + "/.config/fish/functions/fish_greeting.fish"): "fish/functions/fish_greeting.fish", ($h + "/.config/foot/foot.ini"): "foot/foot.ini",
  ($h + "/.mozilla/firefox/a.default-release/user.js"): "firefox/user.js", ($h + "/../../etc/passwd"): "x", "/etc/passwd": "x",
  ($h + "/.mozilla/firefox/a.default-release/chrome/userChrome.css"): "firefox/userChrome.css"}}' >"$H/.local/state/caelestia/dots-state.json"
mkdir -p "$W/usr/share/icons/Papirus/48x48/places"
ln -s folder-violet.svg "$W/usr/share/icons/Papirus/48x48/places/folder.svg"
lauf zeige
assert_eq "neue Fassung: zeigt ihre Dateien" "ja ja ja" "$(hat '~/.config/foot/foot.ini') $(hat 'userChrome.css') $(hat '~/.config/hypr')"
assert_eq "neue Fassung: zeigt Aussehen und alte Vollkopie" "ja ja ja" "$(hat 'Ordnerfarben') $(hat 'spicetify restore') $(hat 'rm -rf ~/.config.bak')"
assert_eq "fremde Pfade aus der Liste nie" nein "$(hat passwd)"
lauf entferne --ja
assert_eq "neue Fassung: entfernen geht" 0 "$RC"
for f in .config/hypr .config/foot/foot.ini .config/fish/functions .config/btop .config/spicetify/Themes/caelestia \
  .mozilla/firefox/a.default-release/user.js .mozilla/firefox/a.default-release/chrome .local/state/caelestia; do
  assert_not_file "$H/$f"
done
assert_eq "eigene Dateien bleiben" "mein passwoerter" "$(cat "$H/.config/foot/eigenes.ini" "$H/.mozilla/firefox/a.default-release/logins.json" | tr '\n' ' ' | sed 's/ $//')"
assert_eq "alte Vollkopie bleibt" ja "$([ -d "$H/.config.bak/x" ] && echo ja)"
assert_eq "Spotify zurückgesetzt" 1 "$(grep -c '^spicetify restore' "$LOG")"
assert_eq "Ordnerfarben: Symbolpaket neu eingespielt" 1 "$(grep -c '^pacman -S --noconfirm papirus-icon-theme' "$LOG")"
assert_eq "Pakete: alt weg, Programme da" "weg weg weg da da" "$(paket caelestia-shell) $(paket darkly-bin) $(paket papirus-folders) $(paket firefox) $(paket papirus-icon-theme)"
assert_eq "fish: wieder eine leere Einstellung" "# Eigene Einstellungen für fish." "$(cat "$H/.config/fish/config.fish")"

# --- Nachräumen nach einer früheren Orchard-Installation (Pakete schon ohne -s entfernt) ---
neu zweiter
printf '%s\n' libcava fastfetch foot fish hyprland >"$DB"
printf '%s\n' libcava fastfetch foot >"$DB.abh"
printf '%s\n' foot >"$DB.menue"
A="$H/.local/share/orchard-dots-backup/alt-20200101-000000"
mkdir -p "$A/.local/state/caelestia" "$H/.config/btop" "$H/.config/fish" "$H/.config/hypr"
echo b >"$H/.config/btop/btop.conf"
echo 'meins' >"$H/.config/fish/config.fish"
printf '%s\n' '-- Orchard – Hyprland-Einrichtung' >"$H/.config/hypr/hyprland.lua"
touch -t 201901010000 "$H/.config/btop/btop.conf" "$H/.config/hypr/hyprland.lua"
ln -s "$H/.local/share/caelestia/foot" "$H/.config/foot"
jq -n --arg h "$H" '{deployedFiles: {($h + "/.config/btop/btop.conf"): "b", ($h + "/.config/fish/config.fish"): "f", ($h + "/.config/hypr/hyprland.lua"): "h"}}' \
  >"$A/.local/state/caelestia/dots-state.json"
lauf zeige --json
assert_eq "zweiter Lauf: findet Waisen aus der Ablage-Spur" "ja ja nein" "$(hat '"libcava"') $(hat '"fastfetch"') $(hat '"foot"')"
assert_eq "zweiter Lauf: findet Datei aus der Ablage-Liste und tote Verknüpfung" "ja ja" "$(hat '/.config/btop/btop.conf') $(hat '/.config/foot"')"
assert_eq "zweiter Lauf: seitdem geänderte Datei bleibt" nein "$(hat 'fish/config.fish')"
assert_eq "zweiter Lauf: Orchards Hyprland nie" nein "$(hat 'hypr')"
lauf entferne --ja
assert_eq "zweiter Lauf: entfernen geht" "0 weg weg da" "$RC $(paket libcava) $(paket fastfetch) $(paket foot)"
assert_eq "zweiter Lauf: Orchard und Eigenes bleiben" "ja meins" "$([ -f "$H/.config/hypr/hyprland.lua" ] && echo ja) $(cat "$H/.config/fish/config.fish")"
assert_not_file "$H/.config/foot"
assert_not_file "$H/.config/btop"
assert_eq "zweiter Lauf: Ablage bleibt als Sicherung" ja "$([ -f "$A/.local/state/caelestia/dots-state.json" ] && echo ja)"

# --- Gefährliche Einträge in ihrer Liste: große Ordner werden nie gelöscht ---
neu gross
printf '%s\n' caelestia-shell >"$DB"
mkdir -p "$H/.config/caelestia" "$H/.local/state/caelestia" "$H/Bilder/urlaub" "$H/.config/firefox-eigen" "$H/.local/share/eigen"
echo foto >"$H/Bilder/urlaub/a.jpg"
jq -n --arg h "$H" '{deployedFiles: {($h): "x", ($h + "/.config"): "x", ($h + "/.local"): "x", ($h + "/.local/share"): "x",
  ($h + "/Bilder"): "x", ($h + "/.mozilla"): "x", ($h + "/.config/caelestia"): "x"}}' >"$H/.local/state/caelestia/dots-state.json"
lauf entferne --ja
assert_eq "große Ordner bleiben" "ja ja ja ja ja" "$([ -f "$H/Bilder/urlaub/a.jpg" ] && echo ja) $([ -d "$H/.config/firefox-eigen" ] && echo ja) $([ -d "$H/.local/share/eigen" ] && echo ja) $([ -d "$H/.config" ] && echo ja) $([ -d "$H" ] && echo ja)"
assert_eq "ihr eigener Ordner geht trotzdem" "weg" "$([ -e "$H/.config/caelestia" ] && echo da || echo weg)"

# --- Ohne alte Oberfläche ---
neu sauber
printf '%s\n' hyprland quickshell fish foot >"$DB"
lauf zeige
assert_eq "sauber: nichts da" "0 ja" "$RC $(hat 'nichts mehr da')"
lauf zeige --json
assert_eq "sauber: JSON" '{"pakete": [], "dateien": [], "anzahl": 0}' "$AUS"
lauf entferne --ja
assert_eq "sauber: entfernen ruft pacman nie zum Entfernen" "0 0" "$RC $(grep -c -- '-R' "$LOG")"
lauf zeige --falsch
assert_eq "unbekannte Option" 64 "$RC"
finish
