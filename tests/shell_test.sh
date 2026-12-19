#!/usr/bin/env bash
# Prüft home/.local/bin/orchard-shell mit einem nachgebauten Serpantinum über file://.
# shellcheck disable=SC2016 # Die Stubs sollen ihre Variablen erst beim Aufruf auflösen.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SCRIPT="$ROOT/home/.local/bin/orchard-shell"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

sha_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}
enthaelt() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac }

# --- Nachgebautes Serpantinum -----------------------------------------------------------
B="$TMP/basis"
S="$B/serpantinum"
mkdir -p "$S/bin" "$S/src/scripts" "$S/compositors/hyprland/config" "$S/config/serpantinum" "$S/install"
cat >"$S/bin/serpantinumd" <<'ENDE'
#!/usr/bin/env bash
echo "serpantinumd $1" >>"$STUB_LOG"
case "$1" in
  start)
    command -v serpantinum-core >/dev/null || exit 1
    [ -z "${STUB_ABSTURZ:-}" ] || exit 1
    touch "$STUB_LAEUFT"
    ;;
  stop) rm -f "$STUB_LAEUFT" ;;
  status) [ -e "$STUB_LAEUFT" ] ;;
esac
ENDE
printf '#!/usr/bin/env bash\necho "serpantinum $*" >>"$STUB_LOG"\n' >"$S/bin/serpantinum"
chmod +x "$S/bin/serpantinumd" "$S/bin/serpantinum"
echo "#" >"$S/src/scripts/caching.sh"
echo "nie laden" >"$S/install/install.sh"
echo 2.7.4 >"$S/version.txt"
echo AGPL >"$S/LICENSE.md"
cat >"$S/compositors/hyprland/config/keybinds.lua" <<'ENDE'
local mainMod = _G.mainMod or "SUPER"
local terminal = _G.terminal or "kitty"
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("serpantinum lock"), { locked = true })
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("ski"))
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
ENDE
echo '{"general":{"language":"en","autoUpdate":true},"theme":{"mode":"dark"},"display":{"monitors":{"eDP-1":{"enabled":false}}}}' \
  >"$S/config/serpantinum/settings.json"
git -C "$S" init -q
git -C "$S" add -A
git -C "$S" -c user.name=test -c user.email=test@example.org -c commit.gpgsign=false commit -qm test
git -C "$S" tag v9
STAND="$(git -C "$S" rev-parse HEAD)"

HELFER=""
for n in core audio gamma; do
  d="$B/serpantinum-$n/releases/download/v1.0"
  mkdir -p "$d" "$TMP/bau/$n/usr/bin"
  printf '#!/usr/bin/env bash\necho "%s $*" >>"$STUB_LOG"\n' "serpantinum-$n" >"$TMP/bau/$n/usr/bin/serpantinum-$n"
  chmod +x "$TMP/bau/$n/usr/bin/serpantinum-$n"
  tar -czf "$d/serpantinum-$n-1.0-x86_64-linux.tar.gz" -C "$TMP/bau/$n" usr
  HELFER="$HELFER${HELFER:+
}$n 1.0 $(sha_of "$d/serpantinum-$n-1.0-x86_64-linux.tar.gz")"
done

# --- Stubs --------------------------------------------------------------------------------
STUBS="$TMP/stubs"
mkdir -p "$STUBS"
stub() { # stub <name> <rumpf>
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"$STUBS/$1"
  chmod +x "$STUBS/$1"
}
stub caelestia 'echo "caelestia $*" >>"$STUB_LOG"'
stub hyprctl 'echo "hyprctl $*" >>"$STUB_LOG"; [ "$1" != eval ] || [ -z "${STUB_EVAL_FEHLER:-}" ] || exit 7'
stub sudo 'echo "sudo $*" >>"$STUB_LOG"; exit "${STUB_SUDO_RC:-0}"'
stub pacman '[ "$1" = -T ] && [ -n "${STUB_FEHLT:-}" ] && { echo "$STUB_FEHLT"; exit 127; }; exit 0'
stub uname 'echo "${STUB_ARCH:-x86_64}"'
stub notify-send 'echo "notify-send $*" >>"$STUB_LOG"'

H=""
neu() { # neues Zuhause
  H="$TMP/$1"
  mkdir -p "$H"
  : >"$H/log"
}
lauf() { # lauf <args…>; Umgebung über EXTRA; setzt OUT, RC
  OUT="$(env -u XDG_DATA_HOME -u XDG_STATE_HOME -u XDG_CONFIG_HOME HOME="$H" PATH="$STUBS:$PATH" \
    STUB_LOG="$H/log" STUB_LAEUFT="$H/laeuft" HYPRLAND_INSTANCE_SIGNATURE=x WAYLAND_DISPLAY=w \
    ORCHARD_SERP_BASIS="file://$B" ORCHARD_SERP_VERSION=v9 ORCHARD_SERP_COMMIT="$STAND" \
    ORCHARD_SERP_HELFER="$HELFER" ORCHARD_WARTEN=1 ${EXTRA[@]+"${EXTRA[@]}"} bash "$SCRIPT" "$@" 2>&1 </dev/null)"
  RC=$?
  EXTRA=()
}
EXTRA=()
gewaehlt() { cat "$H/.local/state/orchard/shell" 2>/dev/null; }
Z=.local/share/orchard-serpantinum

# --- Aufruf ---------------------------------------------------------------------------------
neu aufruf
lauf
assert_eq "ohne Befehl: Exit 2" 2 "$RC"
lauf quatsch
assert_eq "unbekannter Befehl: Exit 2" 2 "$RC"
lauf status serpantinum
assert_eq "zwei Befehle: Exit 2" 2 "$RC"
lauf status
assert_eq "status ohne alles" "0 ja" "$RC $(enthaelt "$OUT" "Gewählt: caelestia")"
EXTRA=(HYPRLAND_INSTANCE_SIGNATURE=)
lauf serpantinum --ja
assert_eq "Textkonsole: nicht wechseln" "1 ja" "$RC $(enthaelt "$OUT" Textkonsole)"
lauf serpantinum
assert_eq "ohne Terminal nicht ungefragt laden" "1 ja" "$RC $(enthaelt "$OUT" "im Terminal starten")"
assert_eq "Fehler aus dem Menü als Benachrichtigung" ja "$(enthaelt "$(cat "$H/log")" notify-send)"
EXTRA=(STUB_ARCH=aarch64)
lauf serpantinum --ja
assert_eq "andere Architektur: Abbruch" "1 ja" "$RC $(enthaelt "$OUT" aarch64)"
assert_not_file "$H/$Z"
assert_eq "bis hier Caelestia nie beendet" nein "$(enthaelt "$(cat "$H/log")" "caelestia shell -k")"

# --- Einrichten und wechseln -------------------------------------------------------------------
neu gut
EXTRA=(STUB_FEHLT=satty)
lauf serpantinum --ja
assert_eq "einrichten und wechseln" 0 "$RC"
L="$(cat "$H/log")"
assert_eq "nur fehlende Pakete, ohne -y" ja "$(enthaelt "$L" "sudo pacman -S --needed satty")"
assert_eq "Merker" "$STAND" "$(cat "$H/$Z/.fertig")"
assert_eq "gewählt" serpantinum "$(gewaehlt)"
assert_file "$H/laeuft"
assert_file "$H/$Z/serpantinum/package-managed"
assert_not_file "$H/$Z/serpantinum/install"
assert_not_file "$H/$Z.neu"
assert_not_file "$H/$Z/tmp"
assert_eq "drei Hilfsprogramme" 3 "$(find "$H/$Z/helfer" -type f -perm -100 | wc -l | tr -d ' ')"
assert_eq "Reihenfolge: erst Caelestia beenden, dann starten, dann Tasten" \
  "caelestia shell -k|serpantinumd start|hyprctl eval" \
  "$(grep -oE 'caelestia shell -k|serpantinumd start|hyprctl eval' "$H/log" | tr '\n' '|' | sed 's/|$//')"
assert_not_file "$H/.config/hypr"
T="$(cat "$H/$Z/tasten.lua")"
assert_eq "Taste ruft den Aufruf mit vollem Pfad" ja "$(enthaelt "$T" "exec_cmd(\"$H/$Z/aufruf lock\")")"
assert_eq "thunar statt ski" "ja nein" "$(enthaelt "$T" '"thunar"') $(enthaelt "$T" '"ski"')"
assert_eq "foot statt kitty" "ja nein" "$(enthaelt "$T" '"foot"') $(enthaelt "$T" kitty)"
assert_eq "keine doppelte Geste" nein "$(enthaelt "$T" hl.gesture)"
assert_eq "Taste für den Rückweg" ja "$(enthaelt "$T" "SUPER + CTRL + ALT + O\", hl.dsp.exec_cmd(\"$SCRIPT caelestia\")")"
STUB_LOG="$H/log" "$H/$Z/aufruf" msg toggle launcher
assert_eq "Aufruf gibt alles weiter" "serpantinum msg toggle launcher" "$(tail -1 "$H/log")"
C="$H/.config/serpantinum/settings.json"
assert_eq "erste Einstellungen" "$H/Pictures/Wallpapers/serpantinum de false [] null dark" \
  "$(jq -r '[.wallpaperDir,.general.language,.general.autoUpdate,(.theme.apps|tojson),(.display.monitors|tojson),.theme.mode]|join(" ")' "$C")"

echo '{"meins":1}' >"$C"
: >"$H/log"
lauf serpantinum
assert_eq "noch einmal: nichts laden, nicht doppelt starten" "0 nein nein" \
  "$RC $(enthaelt "$OUT" Lade) $(enthaelt "$(cat "$H/log")" "serpantinumd start")"
assert_eq "eigene Einstellungen bleiben" '{"meins":1}' "$(cat "$C")"

# --- Zurück ---------------------------------------------------------------------------------------
: >"$H/log"
lauf caelestia
assert_eq "zurück" "0 caelestia" "$RC $(gewaehlt)"
assert_not_file "$H/laeuft"
assert_eq "zurück: stoppen, Tasten, Caelestia" "serpantinumd stop|hyprctl reload|caelestia shell -d" "$(tr '\n' '|' <"$H/log" | sed 's/|$//')"
: >"$H/log"
lauf boot
assert_eq "boot mit Caelestia: nichts tun" "0 " "$RC $(cat "$H/log")"

# --- Anmelden ------------------------------------------------------------------------------------------
echo serpantinum >"$H/.local/state/orchard/shell"
lauf boot
assert_eq "boot startet Serpantinum" "0 serpantinum ja" "$RC $(gewaehlt) $([ -e "$H/laeuft" ] && echo ja)"
rm -f "$H/laeuft"
: >"$H/log"
EXTRA=(STUB_ABSTURZ=1)
lauf boot
assert_eq "Absturz beim Anmelden: zurück, ohne Schleife" "1 caelestia ja" "$RC $(gewaehlt) $(enthaelt "$(cat "$H/log")" "caelestia shell -d")"
EXTRA=(STUB_EVAL_FEHLER=1)
lauf serpantinum
assert_eq "Tasten scheitern: zurück" "1 caelestia" "$RC $(gewaehlt)"
assert_not_file "$H/laeuft"

# Textkonsole: Rückweg muss auch ohne Desktop gehen
lauf serpantinum
: >"$H/log"
EXTRA=(HYPRLAND_INSTANCE_SIGNATURE= WAYLAND_DISPLAY=)
lauf caelestia
assert_eq "Rückweg aus der Textkonsole" "0 caelestia nein" "$RC $(gewaehlt) $(enthaelt "$(cat "$H/log")" "caelestia shell")"
assert_not_file "$H/laeuft"

# --- Entfernen --------------------------------------------------------------------------------------------
lauf serpantinum
lauf entfernen
assert_eq "entfernen wechselt vorher zurück" "0 caelestia" "$RC $(gewaehlt)"
assert_not_file "$H/$Z"
assert_file "$C"
echo serpantinum >"$H/.local/state/orchard/shell"
: >"$H/log"
lauf boot
assert_eq "gewählt, aber gelöscht: Caelestia bleibt" "0 caelestia " "$RC $(gewaehlt) $(cat "$H/log")"

# --- Laden scheitert ------------------------------------------------------------------------------------------
neu schlecht
EXTRA=(ORCHARD_SERP_COMMIT=0000000000000000000000000000000000000000)
lauf serpantinum --ja
assert_eq "anderer Stand: Abbruch" "1 ja" "$RC $(enthaelt "$OUT" "anderen Stand")"
assert_not_file "$H/$Z"
EXTRA=("ORCHARD_SERP_HELFER=core 1.0 0000")
lauf serpantinum --ja
assert_eq "falsche Prüfsumme: Abbruch" "1 ja" "$RC $(enthaelt "$OUT" "Prüfsumme")"
assert_not_file "$H/$Z"
assert_not_file "$H/$Z.neu"
EXTRA=(STUB_FEHLT=satty STUB_SUDO_RC=1)
lauf serpantinum --ja
assert_eq "Pakete scheitern: Abbruch vor dem Laden" "1 nein" "$RC $(enthaelt "$OUT" "Lade ")"
assert_eq "Caelestia lief immer weiter" nein "$(enthaelt "$(cat "$H/log")" "caelestia shell -k")"

# Ein unterbrochenes oder veraltetes Laden ersetzt den alten Stand erst, wenn alles stimmt.
neu alt
mkdir -p "$H/$Z"
echo alt >"$H/$Z/.fertig"
EXTRA=("ORCHARD_SERP_HELFER=core 1.0 0000")
lauf serpantinum --ja
assert_eq "alter Stand bleibt bei Fehler" alt "$(cat "$H/$Z/.fertig")"
lauf serpantinum --ja
assert_eq "alter Stand wird ersetzt" "0 $STAND" "$RC $(cat "$H/$Z/.fertig")"

# --- Feste Werte im Skript ---------------------------------------------------------------------------------------
assert_eq "Stand ist ein voller Commit" 1 "$(grep -cE 'ORCHARD_SERP_COMMIT:-[0-9a-f]{40}\}' "$SCRIPT")"
assert_eq "drei feste Prüfsummen" 3 "$(grep -cE '(core|audio|gamma) [0-9.]+ [0-9a-f]{64}' "$SCRIPT")"
finish
