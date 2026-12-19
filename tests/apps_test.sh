#!/usr/bin/env bash
# Prüft bin/orchard-programme und packages/apps.txt mit Stub-Befehlen
# (pacman, yay, sudo, id). Es wird nie etwas wirklich installiert.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SCRIPT="$ROOT/bin/orchard-programme"
LISTE="$ROOT/packages/apps.txt"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --- Stubs: PATH enthält nur sie und die nötigen Werkzeuge, nie ein echtes pacman/yay ---
STUBS="$TMP/stubs"
NOYAY="$TMP/stubs-ohne-yay"
mkdir -p "$STUBS" "$NOYAY"
cat >"$NOYAY/pacman" <<'STUB'
#!/bin/sh
echo "pacman $*" >>"$STUB_LOG"
case "$1" in
  -Q) grep -qx "$2" "$STUB_INSTALLED" 2>/dev/null ;;
  *) [ -z "${STUB_PACMAN_FAIL:-}" ] ;;
esac
STUB
cat >"$NOYAY/sudo" <<'STUB'
#!/bin/sh
echo "sudo $*" >>"$STUB_LOG"
exec "$@"
STUB
cat >"$NOYAY/id" <<'STUB'
#!/bin/sh
echo "${STUB_UID:-1000}"
STUB
cat >"$STUBS/yay" <<'STUB'
#!/bin/sh
echo "yay $*" >>"$STUB_LOG"
STUB
chmod +x "$NOYAY"/* "$STUBS"/*
for tool in bash sh cat grep sed dirname basename; do
  p="$(command -v "$tool")" && ln -s "$p" "$NOYAY/$tool"
done
for s in "$NOYAY"/*; do ln -s "$s" "$STUBS/${s##*/}"; done

H="$TMP/home"
mkdir -p "$H"
LOG="$TMP/log"
INST="$TMP/installiert"
: >"$INST"
run() { # run [args…]; setzt OUT, RC und leert vorher das Log
  : >"$LOG"
  OUT="$(env PATH="${RUN_PATH:-$STUBS}" HOME="$H" ORCHARD_TTY="${RUN_TTY:-$TMP/kein-tty}" STUB_LOG="$LOG" \
    STUB_INSTALLED="$INST" STUB_UID="${RUN_UID:-1000}" bash "${RUN_SCRIPT:-$SCRIPT}" "$@" 2>&1 </dev/null)"
  RC=$?
}
has() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac; }
installs() { grep -E '^(sudo|yay) ' "$LOG" | tr '\n' ';'; } # alle Installationsbefehle
tty_mit() { printf '%b' "$1" >"$TMP/tty"; }

# --- apps.txt ------------------------------------------------------------------------
assert_file "$LISTE"
zeilen="$(sed -e '/^#/d' -e '/^$/d' "$LISTE" 2>/dev/null)"
assert_eq "apps.txt: 19 Programme" "19" "$(printf '%s\n' "$zeilen" | grep -c .)"
assert_eq "apps.txt: jede Zeile gültig" "" \
  "$(printf '%s\n' "$zeilen" | grep -Ev '^[^|]+\|[a-z0-9-]+\|[^|]+\|(repo|aur)\|[a-z0-9@._+-]+$')"
assert_eq "apps.txt: keine doppelte id" "" "$(printf '%s\n' "$zeilen" | cut -d'|' -f2 | sort | uniq -d)"
assert_eq "apps.txt: AUR-Pakete" "google-chrome brave-bin visual-studio-code-bin" \
  "$(printf '%s\n' "$zeilen" | awk -F'|' '$4 == "aur" { print $5 }' | tr '\n' ' ' | sed 's/ $//')"
assert_eq "orchard-programme ist ausführbar" "ja" "$([ -x "$SCRIPT" ] && echo ja || echo nein)"

# --- --apps ----------------------------------------------------------------------------
run --apps chrome,firefox
assert_eq "--apps: Exit 0" "0" "$RC"
assert_eq "--apps: Repo per sudo pacman, AUR per yay ohne sudo" \
  "sudo pacman -S --needed firefox;yay -S --needed google-chrome;" "$(installs)"
run --ja --apps firefox,firefox,vlc
assert_eq "--ja: ohne Rückfrage, nichts doppelt" "sudo pacman -S --needed --noconfirm firefox vlc;" "$(installs)"
run --apps "firefox
vlc,
chrome"
assert_eq "--apps mit Zeilenumbrüchen: nichts fällt weg" \
  "sudo pacman -S --needed firefox vlc;yay -S --needed google-chrome;" "$(installs)"
run --apps "firefox
gibtsnicht"
assert_eq "--apps mit Zeilenumbruch: unbekannte id fällt auf" "2" "$RC"
echo firefox >"$INST"
run --apps firefox
assert_eq "schon installiert: Exit 0" "0" "$RC"
assert_eq "schon installiert: kein sudo" "" "$(installs)"
assert_eq "schon installiert: Meldung" "ja" "$(has "$OUT" "Schon installiert: Firefox")"
: >"$INST"

# --- Falsche Aufrufe → Exit 2, nichts installiert ------------------------------------------
run --apps firefox,gibtsnicht
assert_eq "unbekannte id: Exit 2" "2" "$RC"
assert_eq "unbekannte id: Meldung" "ja" "$(has "$OUT" "Unbekanntes Programm: gibtsnicht")"
assert_eq "unbekannte id: nichts installiert" "" "$(installs)"
run --apps
assert_eq "--apps ohne Wert: Exit 2" "2" "$RC"
run --apps ","
assert_eq "--apps mit leerer Liste: Exit 2" "2" "$RC"
run --quatsch
assert_eq "unbekannte Option: Exit 2" "2" "$RC"

# --- --dry-run ---------------------------------------------------------------------------
run --dry-run --apps chrome,firefox
assert_eq "--dry-run: Exit 0" "0" "$RC"
assert_eq "--dry-run: nichts installiert" "" "$(installs)"
assert_eq "--dry-run: nennt den Befehl" "ja" "$(has "$OUT" "sudo pacman -S --needed firefox")"
assert_eq "--dry-run: Meldung" "ja" "$(has "$OUT" "Probelauf – nichts installiert")"

# --- Menü (Fake-TTY) ------------------------------------------------------------------------
# 1 = firefox, 3 = chrome (AUR), 4 = brave (AUR)
tty_mit '1 3-4\nj\n'
RUN_TTY="$TMP/tty" run
assert_eq "Menü '1 3-4': Exit 0" "0" "$RC"
assert_eq "Menü '1 3-4': richtige Pakete" \
  "sudo pacman -S --needed firefox;yay -S --needed google-chrome brave-bin;" "$(installs)"
assert_eq "Menü: zeigt Kategorien" "ja" "$(has "$OUT" "Büro")"
assert_eq "Menü: Rückfrage" "ja" "$(has "$OUT" "Installieren? [j/N]")"
tty_mit '2,1\ny\n'
RUN_TTY="$TMP/tty" run
assert_eq "Menü '2,1' und y" "sudo pacman -S --needed firefox chromium;" "$(installs)"
tty_mit '1\nn\n'
RUN_TTY="$TMP/tty" run
assert_eq "Menü, Antwort n: Exit 0" "0" "$RC"
assert_eq "Menü, Antwort n: nichts installiert" "" "$(installs)"
tty_mit '\n'
RUN_TTY="$TMP/tty" run
assert_eq "leere Eingabe: Exit 0" "0" "$RC"
assert_eq "leere Eingabe: nichts installiert" "" "$(installs)"
assert_eq "leere Eingabe: Meldung" "ja" "$(has "$OUT" "Keine Programme ausgewählt")"
: >"$TMP/tty"
RUN_TTY="$TMP/tty" run
assert_eq "Eingabe endet sofort: Exit 0" "0" "$RC"
assert_eq "Eingabe endet sofort: nichts installiert" "" "$(installs)"
# Ungültiges installiert nie etwas, sondern fragt noch einmal (auch nicht den gültigen Teil).
# shellcheck disable=SC2016 # '$(id)' soll wörtlich eingegeben werden
for u in '99' '0' '1 x' '3-1' '1-99' '-2' '1-' '1-2-3' '*' '99999999999999999999' '1 $(id)'; do
  printf '%s\n' "$u" '' >"$TMP/tty"
  RUN_TTY="$TMP/tty" run
  assert_eq "ungültig '$u': Exit 0" "0" "$RC"
  assert_eq "ungültig '$u': Meldung" "ja" "$(has "$OUT" "Ungültige Eingabe")"
  assert_eq "ungültig '$u': nichts installiert" "" "$(installs)"
done
tty_mit '1 99\n08\nj\n'
RUN_TTY="$TMP/tty" run
assert_eq "nach Fehler neu gewählt, führende Null" "sudo pacman -S --needed telegram-desktop;" "$(installs)"
echo firefox >"$INST"
tty_mit '\n'
RUN_TTY="$TMP/tty" run
assert_eq "Menü markiert Installiertes" "ja" "$(printf '%s\n' "$OUT" | grep 'Firefox' | grep -q 'installiert' && echo ja || echo nein)"
assert_eq "Menü markiert nur Installiertes" "nein" "$(printf '%s\n' "$OUT" | grep 'Chromium' | grep -q 'installiert' && echo ja || echo nein)"
: >"$INST"

# --- Kein TTY, keine --apps → nichts tun -------------------------------------------------------
run
assert_eq "kein TTY: Exit 0" "0" "$RC"
assert_eq "kein TTY: Hinweis auf --apps" "ja" "$(has "$OUT" "--apps")"
assert_eq "kein TTY: nichts installiert" "" "$(installs)"

# --- Ohne yay: Repo-Teil trotzdem; pacman-Fehler: AUR-Teil trotzdem -----------------------------
RUN_PATH="$NOYAY" run --apps chrome,firefox
assert_eq "ohne yay: Exit 1 (nicht alles installiert)" "1" "$RC"
assert_eq "ohne yay: Repo-Teil installiert" "sudo pacman -S --needed firefox;" "$(installs)"
assert_eq "ohne yay: Hinweis nennt Paket" "ja" "$(has "$OUT" "yay fehlt, deshalb nicht installiert: google-chrome")"
RUN_PATH="$NOYAY" run --apps firefox
assert_eq "ohne yay, nur Repo: Exit 0" "0" "$RC"
export STUB_PACMAN_FAIL=1
run --apps chrome,firefox
unset STUB_PACMAN_FAIL
assert_eq "pacman scheitert: Exit 1" "1" "$RC"
assert_eq "pacman scheitert: Meldung" "ja" "$(has "$OUT" "fehlgeschlagen")"
assert_eq "pacman scheitert: AUR trotzdem" "ja" "$(has "$(installs)" "yay -S --needed google-chrome")"

# --- root → Exit 1 -----------------------------------------------------------------------------
RUN_UID=0 run --apps firefox
assert_eq "root: Exit 1" "1" "$RC"
assert_eq "root: nichts installiert" "" "$(installs)"

# --- --liste / --list ---------------------------------------------------------------------------
run --liste
assert_eq "--liste: Exit 0" "0" "$RC"
fehlt=""
while IFS='|' read -r _ id name _ _; do
  if [ "$(has "$OUT" "$name")" = nein ] || [ "$(has "$OUT" "$id")" = nein ]; then fehlt="$fehlt $id"; fi
done <<<"$zeilen"
assert_eq "--liste: alle Einträge" "" "$fehlt"
deutsch="$OUT"
run --list
assert_eq "--list: wie --liste" "$deutsch" "$OUT"

# --- Englisch --------------------------------------------------------------------------------------
tty_mit '99\n1\ny\n'
ORCHARD_LANG=en RUN_TTY="$TMP/tty" run
assert_eq "en: Rückfrage" "ja" "$(has "$OUT" "Install? [y/N]")"
assert_eq "en: Kategorie übersetzt" "ja" "$(has "$OUT" "Office")"
assert_eq "en: keine deutschen Reste" "" "$(printf '%s\n' "$OUT" | grep -E 'ä|ö|ü|ß|Ä|Ö|Ü|„')"
assert_eq "en: installiert" "sudo pacman -S --needed firefox;" "$(installs)"
ORCHARD_LANG=en run --apps gibtsnicht
assert_eq "en: unbekannte id" "ja" "$(has "$OUT" "Unknown app: gibtsnicht")"

# --- Findet apps.txt: installiert in ~/.local/bin, über ORCHARD_REPO, sonst klare Meldung --------
mkdir -p "$H/.local/bin"
cp "$SCRIPT" "$H/.local/bin/orchard-programme" 2>/dev/null
RUN_SCRIPT="$H/.local/bin/orchard-programme" run --liste
assert_eq "installiert, Liste fehlt: Exit 1" "1" "$RC"
assert_eq "installiert, Liste fehlt: nennt den Pfad" "ja" "$(has "$OUT" "$H/.local/share/orchard-dots/packages/apps.txt")"
mkdir -p "$H/.local/share/orchard-dots/packages" "$TMP/repo/packages"
cp "$LISTE" "$H/.local/share/orchard-dots/packages/" 2>/dev/null
RUN_SCRIPT="$H/.local/bin/orchard-programme" run --liste
assert_eq "installiert: Liste aus ~/.local/share/orchard-dots" "$deutsch" "$OUT"
# Kaputte Zeilen werden übersprungen, die letzte Zeile darf ohne Zeilenumbruch enden.
printf '# k\n\nA|eins|Eins|repo|paket-eins\nA|boese|Böse|repo|--overwrite\nA|quelle|Q|flatpak|q\nA|kurz\nB|zwei|Zwei|aur|paket-zwei' >"$TMP/repo/packages/apps.txt"
ORCHARD_REPO="$TMP/repo" run --apps eins,zwei
assert_eq "ORCHARD_REPO: eigene Liste, letzte Zeile ohne Umbruch" "sudo pacman -S --needed paket-eins;yay -S --needed paket-zwei;" "$(installs)"
ORCHARD_REPO="$TMP/repo" run --apps boese
assert_eq "Paketname mit Bindestrich am Anfang: nie übernommen" "2" "$RC"

# --- Englischer Name --yes ---
: >"$INST"
run --apps firefox --yes
assert_eq "--yes wie --ja" "0 1" "$RC $(installs | grep -c -- '--noconfirm')"
for L in de en; do
  OUT="$(ORCHARD_LANG=$L bash "$SCRIPT" --help)"
  assert_eq "orchard-programme --help ($L) nennt beide Namen" "ja ja" "$(has "$OUT" "--ja") $(has "$OUT" "--yes")"
done

finish
