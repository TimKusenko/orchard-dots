#!/usr/bin/env bash
# Prüft bin/orchard-cyber mit Attrappen (podman, distrobox, curl, gpg …). Es wird nichts geladen.
# Die Zeichen sollen wörtlich ankommen.
# shellcheck disable=SC2016
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SCRIPT="$ROOT/bin/orchard-cyber"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "${TMP:?}"' EXIT
S="$TMP/stubs"
mkdir -p "$S" "$TMP/ohne"
stub() {
  { echo '#!/usr/bin/env bash'; cat; } >"$S/$1"
  chmod +x "$S/$1"
}
stub id <<'X'
if [ "$1" = -un ]; then echo test; else echo "${STUB_UID:-1000}"; fi
X
stub uname <<<'echo x86_64'
stub df <<'X'
printf 'Filesystem M Used Avail Cap Mount\nx 1 1 %s 1%% /\n' "$(cat "$Z/frei")"
X
stub curl <<'X'
echo "curl $*" >>"$Z/log"
while [ $# -gt 1 ]; do [ "$1" = --output ] && echo daten >"$2"; shift; done
[ ! -e "$Z/kein-netz" ]
X
stub bsdtar <<'X'
case "$*" in *desc*) printf '%%FILENAME%%\n%s\n' "$(cat "$Z/paketname")" ;; *) echo schluessel ;; esac
X
stub gpgconf <<<':'
stub gpg <<'X'
case "$*" in *--verify*) cat "$Z/unterschrift" ;; esac
X
stub podman <<'X'
echo "podman $*" >>"$Z/log"
case "$1" in
  container) [ -e "$Z/container" ] ;;
  info) echo "$Z/gibt/es/nicht" ;;
  rmi) : ;;
  exec)
    shift 7
    case "$*" in
      "bash -c"*schluessel.pkg*) cat >/dev/null; [ ! -e "$Z/quelle-kaputt" ] ;;
      "bash -c command"*) [ "${!#}" != fehlt ] ;;
      "pacman -Sp"*gibtesnicht*) exit 1 ;;
      "pacman -Sp"*) [ -e "$Z/alles-da" ] || printf 'nmap 5242880\nlua 1048576\n' ;;
      "pacman -Si"*) printf 'Installed Size  : 20.50 MiB\nInstalled Size  : 512.00 KiB\n' ;;
      "test -f /usr/share/applications/wireshark.desktop") ;;
      "test -f"*) exit 1 ;;
    esac ;;
esac
X
stub distrobox <<'X'
echo "distrobox $*" >>"$Z/log"
case "$1" in
  create) touch "$Z/container" ;;
  rm) rm "$Z/container" ;;
esac
X
frisch() {
  Z="$TMP/zustand$((nr = ${nr:-0} + 1))"
  H="$Z/home"
  ORT="$H/.local/share/orchard/cyber"
  mkdir -p "$H" "$Z/wurzel/etc"
  echo 50000 >"$Z/frei"
  echo "test:100000:65536" | tee "$Z/wurzel/etc/subuid" >"$Z/wurzel/etc/subgid"
  echo blackarch-keyring-20251011-2-any.pkg.tar.zst >"$Z/paketname"
  signiert GOODSIG F9A6E68A711354D84A9B91637533BAFE69A25079
  : >"$Z/log"
}
signiert() { printf '[GNUPG:] %s 7533BAFE69A25079 Wer\n[GNUPG:] VALIDSIG 11 2025-10-12 1 0 4 0 1 10 00 %s\n' "$1" "$2" >"$Z/unterschrift"; }
lauf() {
  : >"$Z/log"
  OUT="$(env -u XDG_DATA_HOME PATH="${PFAD:-$S:$PATH}" Z="$Z" HOME="$H" ORCHARD_WURZEL="$Z/wurzel" ORCHARD_TTY="${TTY_DATEI:-$TMP/kein-tty}" bash "$SCRIPT" "$@" 2>&1 </dev/null)"
  RC=$?
}
hat() { case "$OUT" in *"$1"*) echo ja ;; *) echo nein ;; esac; }
rief() { grep -c -- "$1" "$Z/log"; }
rechte() { perl -e 'printf "%o", (stat $ARGV[0])[2] & 07777' "$1"; }

# --- Aufruf ---------------------------------------------------------------------------------
frisch
assert_eq "Hilfe deutsch" "Aufruf:" "$(ORCHARD_LANG=de bash "$SCRIPT" --help | sed -n 1p | cut -d' ' -f1)"
assert_eq "Hilfe englisch" "Usage:" "$(ORCHARD_LANG=en bash "$SCRIPT" --help | sed -n 1p | cut -d' ' -f1)"
for a in "" "unsinn" "installiere" "zeige" "zeige a b" "entfernen --unsinn"; do
  # shellcheck disable=SC2086
  lauf $a
  assert_eq "falscher Aufruf '$a': Exit 64" "64" "$RC"
done
for a in 'nmap;id' '$(id)' '-Rns' '../x' 'a b'; do
  lauf installiere "$a"
  assert_eq "ungültiger Name '$a' wird abgelehnt" "64" "$RC"
done
STUB_UID=0
export STUB_UID
lauf gruppen
assert_eq "nicht als root" "1" "$RC"
unset STUB_UID
for p in bash env cat sed grep awk dirname; do ln -s "$(command -v $p)" "$TMP/ohne/$p"; done
ln -s "$S/id" "$TMP/ohne/id"
PFAD="$TMP/ohne"
lauf einrichten --ja
PFAD=""
assert_eq "ohne podman: freundlicher Hinweis" "1 ja" "$RC $(hat "sudo pacman -S --needed podman distrobox")"

# --- einrichten -------------------------------------------------------------------------------
lauf einrichten --dry-run
assert_eq "Probelauf: legt nichts an" "0 0 nein" "$RC $(rief 'distrobox create') $([ -e "$ORT" ] && echo ja || echo nein)"
assert_eq "Größe und Erlaubnis stehen da" "ja ja" "$(hat "3 GB") $(hat "ausdrücklicher Erlaubnis")"
lauf einrichten
assert_eq "ohne Antwort: nichts angelegt" "0 nein" "$(rief 'distrobox create') $([ -e "$ORT" ] && echo ja || echo nein)"
echo 4000 >"$Z/frei"
lauf einrichten --ja
assert_eq "zu wenig Platz: Abbruch" "1 ja 0" "$RC $(hat "Zu wenig Platz") $(rief 'distrobox create')"
echo 50000 >"$Z/frei"
: >"$Z/wurzel/etc/subuid"
lauf einrichten --ja
assert_eq "ohne subuid: Anleitung" "1 ja" "$RC $(hat "usermod --add-subuids")"
echo "test:100000:65536" >"$Z/wurzel/etc/subuid"
lehnt_ab() {
  lauf einrichten --ja
  assert_eq "$1: Abbruch vor dem Container" "1 0 0" "$RC $(rief 'distrobox create') $(rief 'podman exec')"
}
signiert GOODSIG 1111111111111111111111111111111111111111
lehnt_ab "fremder Schlüssel"
signiert BADSIG F9A6E68A711354D84A9B91637533BAFE69A25079
lehnt_ab "falsche Unterschrift"
signiert REVKEYSIG F9A6E68A711354D84A9B91637533BAFE69A25079
lehnt_ab "widerrufener Schlüssel"
: >"$Z/unterschrift"
lehnt_ab "keine Unterschrift"
signiert GOODSIG F9A6E68A711354D84A9B91637533BAFE69A25079
echo "../../böse.pkg.tar.zst" >"$Z/paketname"
lehnt_ab "seltsamer Paketname"
echo blackarch-keyring-20251011-2-any.pkg.tar.zst >"$Z/paketname"
touch "$Z/kein-netz"
lehnt_ab "kein Netz"
rm "$Z/kein-netz"
touch "$Z/quelle-kaputt"
lauf einrichten --ja
assert_eq "Paketquelle scheitert: nicht als bereit gemerkt" "1 nein" "$RC $([ -e "$ORT/bereit" ] && echo ja || echo nein)"
lauf installiere nmap --ja
assert_eq "halb eingerichtet: installiere verweigert" "1" "$RC"
rm "$Z/quelle-kaputt"
lauf einrichten --ja
assert_eq "zweiter Versuch macht weiter, ohne neuen Container" "0 0" "$RC $(rief 'distrobox create')"
frisch
lauf einrichten --ja
assert_eq "einrichten klappt ($OUT)" "0" "$RC"
assert_eq "eigenes HOME, nicht das echte" "1" "$(rief "distrobox create .*--home $ORT/heim\$")"
assert_eq "Ordner nur für mich" "700 700" "$(rechte "$ORT") $(rechte "$ORT/heim")"
assert_eq "alles über https" "0" "$(grep '^curl' "$Z/log" | grep -vc -- "--proto =https .*https://blackarch.org/")"
assert_eq "nie sudo, nie strap.sh laden" "" "$(grep -nE '^[^#]*(strap\.sh|\bsudo )' "$SCRIPT" | grep -vE 'fehler|"Missing|"Container|"Updating|"Containers' || true)"
lauf einrichten --ja
assert_eq "nochmal einrichten: nichts zu tun" "0 ja 0" "$RC $(hat "schon eingerichtet") $(rief 'podman exec')"

# --- gruppen, installiere ----------------------------------------------------------------------
lauf gruppen
assert_eq "gruppen: alle sechs mit Größe" "0 6" "$RC $(printf '%s\n' "$OUT" | grep -c 'lädt 7 MB, belegt 22 MB (2 Pakete')"
lauf installiere netzwerk --dry-run
assert_eq "installiere Probelauf: zeigt Größe, lädt nichts" "0 ja 0" "$RC $(hat "lädt 7 MB, belegt 22 MB") $(rief 'pacman -Syu')"
lauf installiere netzwerk
assert_eq "installiere ohne Antwort: lädt nichts" "0" "$(rief 'pacman -Syu')"
lauf installiere netzwerk ghidra --ja
assert_eq "installiere Gruppe und Paket" "0 1" "$RC $(rief 'pacman -Syu --needed --noconfirm nmap tcpdump wireshark-cli bind whois openbsd-netcat rustscan ghidra$')"
lauf installiere gibtesnicht --ja
assert_eq "unbekanntes Paket" "1 ja 0" "$RC $(hat "Nicht alles davon gibt es") $(rief 'pacman -Syu')"
echo 900 >"$Z/frei"
lauf installiere nmap --ja
assert_eq "installiere: Platz reicht nicht" "1 0" "$RC $(rief 'pacman -Syu')"
echo 50000 >"$Z/frei"
touch "$Z/alles-da"
lauf installiere nmap --ja
assert_eq "schon da" "0 ja 0" "$RC $(hat "schon alles da") $(rief 'pacman -Syu')"
lauf aktualisiere
assert_eq "aktualisiere" "0 1" "$RC $(rief 'pacman -Syu --noconfirm$')"

# --- terminal, zeige ------------------------------------------------------------------------------
lauf terminal nmap
assert_eq "terminal mit Programm" "1" "$(rief 'distrobox enter --name orchard-cyber .* bash nmap$')"
lauf zeige fehlt
assert_eq "zeige: Programm fehlt" "1 nein" "$RC $([ -e "$H/.local/share/applications" ] && echo ja || echo nein)"
lauf zeige nmap
E="$H/.local/share/applications/orchard-cyber-nmap.desktop"
assert_eq "zeige: eigener Eintrag" "0 1 1 644" "$RC $(grep -c '^Exec=orchard-cyber terminal nmap$' "$E") $(grep -c '^Terminal=true$' "$E") $(rechte "$E")"
lauf zeige wireshark
assert_eq "zeige: Programm mit Fenster über distrobox-export" "0 1" "$RC $(rief 'distrobox-export --app /usr/share/applications/wireshark.desktop$')"

# --- entfernen ------------------------------------------------------------------------------------
echo wichtig >"$ORT/heim/notiz.txt"
lauf entfernen --dry-run
assert_eq "entfernen Probelauf: zeigt alles, löscht nichts" "0 ja ja 0" "$RC $(hat "orchard-cyber-nmap.desktop") $(hat "Es bleibt: $ORT/heim") $(rief 'distrobox rm')"
printf 'n\n' >"$TMP/tty"
TTY_DATEI="$TMP/tty"
lauf entfernen
TTY_DATEI=""
assert_eq "entfernen, Nein: löscht nichts" "0 0" "$RC $(rief 'distrobox rm')"
lauf entfernen --ja
assert_eq "entfernen: Container weg, Dateien bleiben" "0 1" "$RC $(rief 'distrobox rm --force orchard-cyber$')"
assert_file "$ORT/heim/notiz.txt"
assert_not_file "$E"
assert_not_file "$ORT/bereit"
lauf entfernen --ja --mit-heim
assert_eq "entfernen mit Dateien" "0" "$RC"
assert_not_file "$ORT"
lauf entfernen --ja
assert_eq "nochmal entfernen: nichts da" "0 ja" "$RC $(hat "keinen Cyber-Container")"
finish
