#!/usr/bin/env bash
# Prüft bin/orchard-startmenue gegen ein nachgebautes System in einem Testordner (ORCHARD_WURZEL).
# sudo, GRUB-Werkzeuge, bootctl und busctl sind Attrappen. Es wird nie etwas am echten Start geändert.
# Attrappen stehen in einfachen Anführungszeichen; Tests laufen einzeln in Unterschalen.
# shellcheck disable=SC2016,SC2329,SC2030,SC2031
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SCRIPT="$ROOT/bin/orchard-startmenue"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "${TMP:?}"' EXIT
S="$TMP/stubs"
mkdir -p "$S" "$TMP/home"

stub() { # stub <name>: Inhalt über stdin
  { echo '#!/usr/bin/env bash'; cat; } >"$S/$1"
  chmod +x "$S/$1"
}
stub id <<<'echo 1000'
stub timeout <<<'shift; exec "$@"'
stub findmnt <<<'echo "$ORCHARD_WURZEL/boot"'
stub fc-match <<<'printf %s "$STUB/schrift.ttf"'
stub sync <<<':'
stub sudo <<'X'
echo "sudo $*" >>"$STUB/log"
# STUB_BRICH=<muster>: Dieser Aufruf schlägt fehl (einmal), z. B. ein voller Datenträger.
if [ -n "${STUB_BRICH:-}" ] && [ ! -e "$STUB/gebrochen" ]; then
  case "$*" in $STUB_BRICH) touch "$STUB/gebrochen"; exit 1 ;; esac
fi
# STUB_STOPP=<muster>: Strg+C genau vor diesem Aufruf.
if [ -n "${STUB_STOPP:-}" ] && [ ! -e "$STUB/gebrochen" ]; then
  case "$*" in $STUB_STOPP) touch "$STUB/gebrochen"; kill -TERM "$PPID"; exit 1 ;; esac
fi
exec "$@"
X
stub grub-script-check <<'X'
! grep -q KAPUTT "$1"
X
stub grub-mkfont <<'X'
while [ $# -gt 0 ]; do [ "$1" = -o ] && echo PF2 >"$2"; shift; done
exit 0
X
# Wie das echte: liest die Vorgaben, schreibt Kopf und Einträge. Kernel stehen in $STUB/kernel.
stub grub-mkconfig <<'X'
[ "$1" = -o ] || exit 1
[ -e "$STUB/mkconfig-kaputt" ] && { echo "Syntaxfehler"; exit 1; }
. "$ORCHARD_WURZEL/etc/default/grub"
{
  echo "### BEGIN /etc/grub.d/00_header ###"
  [ -n "${GRUB_THEME:-}" ] && [ -f "$ORCHARD_WURZEL$GRUB_THEME" ] && echo "set theme=(\$root)$GRUB_THEME"
  echo "set timeout=$GRUB_TIMEOUT"
  echo "### END /etc/grub.d/00_header ###"
  adv="Advanced options"; case "$LC_ALL" in de*) adv="Erweiterte Optionen" ;; esac
  while read -r k; do
    echo "menuentry 'Arch Linux' --class arch \$menuentry_id_option 'gnulinux-$k' {"
    echo "	linux	/vmlinuz-$k root=UUID=0815 rw $GRUB_CMDLINE_LINUX_DEFAULT"
    echo "	initrd	/initramfs-$k.img"
    echo "}"
  done <"$STUB/kernel"
  echo "submenu '$adv' \$menuentry_id_option 'gnulinux-advanced' {"
  echo "}"
  if [ -e "$STUB/windows" ]; then
    echo "menuentry 'Windows' --class windows \$menuentry_id_option 'osprober-efi' {"
    echo "	chainloader /EFI/Microsoft/Boot/bootmgfw.efi"
    echo "}"
  fi
  [ -n "${GRUB_THEME:-}" ] && [ -e "$STUB/mit-thema-kaputt" ] && cat "$STUB/mit-thema-kaputt"
} >"$2"
exit 0
X
stub bootctl <<'X'
[ -e "$STUB/bootctl-kaputt" ] && exit 1
[ -e "$STUB/bootctl.json" ] && cat "$STUB/bootctl.json"
X
stub busctl <<'X'
case "$*" in
  *CanRebootToFirmwareSetup) echo '{"type":"s","data":["yes"]}' ;;
  *CanRebootToBootLoaderEntry) echo "{\"type\":\"s\",\"data\":[\"$(cat "$STUB/eintrag-geht" 2>/dev/null || echo na)\"]}" ;;
  *BootLoaderEntries) echo '{"type":"as","data":["arch.conf","arch-fallback.conf","debian.conf","auto-windows","auto-reboot-to-firmware-setup"]}' ;;
esac
X
stub efibootmgr <<'X'
printf 'BootCurrent: 0001\nBootOrder: 0001,0000\nBoot0000* Windows Boot Manager\tHD(1,GPT,0)/\\EFI\\Microsoft\\Boot\\bootmgfw.efi\nBoot0001* arch\tHD(1,GPT,0)/\\EFI\\arch\\grubx64.efi\nBoot0002* UEFI: USB Stick\tPciRoot(0x0)\n'
X

A="" Z="" nr=0 TEIL=0
frisch() { # neues leeres Testsystem in einem eigenen Ordner; Z = Zustand der Attrappen
  nr=$((nr + 1))
  A="$TMP/wurzel$TEIL-$nr"
  Z="$TMP/zustand$TEIL-$nr"
  mkdir -p "$A/boot" "$A/etc/default" "$A/proc" "$Z"
  echo "linux" >"$Z/kernel"
  : >"$Z/schrift.ttf"
  : >"$Z/log"
}
lauf() { # lauf <args…>; setzt OUT, RC
  if [ -e "$Z/gebrochen" ]; then rm "$Z/gebrochen"; fi
  OUT="$(env PATH="$S:$PATH" STUB="$Z" HOME="$TMP/home" LC_ALL="${LAUF_LANG:-C}" ORCHARD_WURZEL="$A" ORCHARD_TTY="${TTY_DATEI:-$TMP/kein-tty}" \
    STUB_BRICH="${BRICH:-}" STUB_STOPP="${STOPP:-}" bash "$SCRIPT" "$@" 2>&1 </dev/null)"
  RC=$?
}
# Alles außer den Sicherungen, mit Inhalt und Rechten: Gleicher Abdruck heißt gleicher Stand.
abdruck() {
  perl -MFile::Find -MDigest::MD5 -e 'chdir shift; find({no_chdir => 1, wanted => sub {
      if ($_ eq "etc/orchard-start") { $File::Find::prune = 1; return }
      my $i = ""; if (-f $_) { open my $h, "<", $_; $i = Digest::MD5->new->addfile($h)->hexdigest }
      push @z, sprintf("%s %o %s\n", $_, (stat $_)[2] & 07777, $i) }}, "boot", "etc"); print sort @z' "$A"
}
hat() { case "$OUT" in *"$1"*) echo ja ;; *) echo nein ;; esac; }
efivar() { # efivar <name> <text>: vier Byte Merkmale, dann UTF-16
  mkdir -p "$A/sys/firmware/efi/efivars"
  perl -e 'print "\6\0\0\0", map { $_ . "\0" } split //, $ARGV[0]' "$2" >"$A/sys/firmware/efi/efivars/$1"
}
erzeuge() { env STUB="$Z" ORCHARD_WURZEL="$A" LC_ALL=C bash "$S/grub-mkconfig" -o "$A/boot/grub/grub.cfg"; }
grub_system() {
  frisch
  local p="x86_64-efi" m
  mkdir -p "$A/boot/grub/$p" "$A/usr/lib/grub/$p"
  for m in normal gfxmenu gfxterm png jpeg; do echo "$m 2.16" | tee "$A/boot/grub/$p/$m.mod" >"$A/usr/lib/grub/$p/$m.mod"; done
  mkdir "$A/boot/grub/fonts"
  echo PF2 >"$A/boot/grub/fonts/unicode.pf2"
  # ohne Zeilenumbruch am Ende
  printf 'GRUB_DEFAULT=0\nGRUB_TIMEOUT=2\nGRUB_CMDLINE_LINUX_DEFAULT="quiet"\n#GRUB_THEME="/pfad"' >"$A/etc/default/grub"
  touch "$Z/windows"
  erzeuge
  chmod 600 "$A/boot/grub/grub.cfg"
}

lehnt_ab() { # lehnt_ab <text> <stück der Meldung>
  local v
  v="$(abdruck)"
  lauf einrichten --ja
  assert_eq "$1: Exit 1" "1" "$RC"
  assert_eq "$1: Meldung ($OUT)" "ja" "$(hat "$2")"
  assert_eq "$1: nichts geändert" "$v" "$(abdruck)"
  assert_not_file "$A/etc/orchard-start/aktiv"
}
# Die Teile laufen nebeneinander, jeder mit eigenen Testsystemen.
starte() {
  TEIL=$((TEIL + 1))
  (
    PASSES=0 FAILS=0
    "$1"
    echo "$PASSES $FAILS" >"$TMP/ergebnis$TEIL"
  ) >"$TMP/ausgabe$TEIL" 2>&1 &
}

# --- Allgemein -----------------------------------------------------------------------------
t_allgemein() {
frisch
assert_eq "ausführbar" "ja" "$([ -x "$SCRIPT" ] && echo ja || echo nein)"
assert_eq "Hilfe deutsch" "Aufruf:" "$(ORCHARD_LANG=de bash "$SCRIPT" --help | sed -n 1p | cut -d' ' -f1)"
assert_eq "Hilfe englisch" "Usage:" "$(ORCHARD_LANG=en bash "$SCRIPT" --help | sed -n 1p | cut -d' ' -f1)"
lauf unsinn
assert_eq "unbekannter Befehl: Exit 64" "64" "$RC"
for z in 0 61 abc "5; rm" ""; do
  lauf einrichten --zeit "$z"
  assert_eq "--zeit '$z' wird abgelehnt" "64" "$RC"
done
assert_eq "nie grub-install, EFI-Einträge oder Partitionen" "" \
  "$(grep -nE 'grub-install|efibootmgr +-|bootctl +(install|update|remove|set-)|mkinitcpio|parted|sfdisk|limine +(bios-)?install' "$SCRIPT" | grep -vE 'msg |"Note|"Hinweis' || true)"
}

# --- GRUB: einrichten und zurück --------------------------------------------------------------
t_grub() {
grub_system
vorher="$(abdruck)"
lauf einrichten --dry-run
assert_eq "Probelauf: Exit 0" "0" "$RC"
assert_eq "Probelauf ändert nichts" "$vorher" "$(abdruck)"
assert_not_file "$A/etc/orchard-start"
lauf einrichten
assert_eq "ohne Antwort: nichts geändert" "$vorher" "$(abdruck)"
printf 'n\n' >"$TMP/tty"
TTY_DATEI="$TMP/tty"
lauf einrichten
assert_eq "Nein: nichts geändert" "$vorher" "$(abdruck)"
printf 'j\n' >"$TMP/tty"
lauf einrichten --zeit 7
TTY_DATEI=""
assert_eq "GRUB einrichten: Exit 0 ($OUT)" "0" "$RC"
assert_eq "grub.cfg nutzt das Aussehen" "1" "$(grep -c '^set theme=.*/boot/grub/themes/orchard/theme.txt$' "$A/boot/grub/grub.cfg")"
assert_eq "Wartezeit übernommen" "1" "$(grep -c '^set timeout=7$' "$A/boot/grub/grub.cfg")"
assert_eq "Windows ist noch da" "1" "$(grep -c "^menuentry 'Windows'" "$A/boot/grub/grub.cfg")"
assert_eq "Rechte der grub.cfg bleiben" "600" "$(perl -e 'printf "%o", (stat $ARGV[0])[2] & 07777' "$A/boot/grub/grub.cfg")"
for f in theme.txt hintergrund.jpg orchard-16.pf2 orchard-20.pf2 orchard-28.pf2 auswahl_c.png flaeche_nw.png; do assert_file "$A/boot/grub/themes/orchard/$f"; done
assert_eq "theme.txt ohne Platzhalter" "" "$(grep -E '^[^#]*@[A-Z]+@' "$A/boot/grub/themes/orchard/theme.txt")"
assert_eq "alte Zeilen in den Vorgaben bleiben" "1" "$(grep -c '^#GRUB_THEME="/pfad"$' "$A/etc/default/grub")"
assert_file "$A/boot/grub/grub.cfg.vor-orchard"
assert_eq "keine Baureste" "" "$(find "$A" -name '*.orchard-*')"
lauf zeige
assert_eq "zeige: GRUB, Windows, eingerichtet" "ja ja ja" "$(hat "Start-Auswahl: GRUB") $(hat "– Windows") $(hat "ist eingerichtet")"
lauf einrichten --ja --zeit 9
assert_eq "zweimal einrichten: Exit 0 ($OUT)" "0" "$RC"
assert_eq "zweimal einrichten: ein Block" "1" "$(grep -c '^# >>> Orchard' "$A/etc/default/grub")"
lauf zurueck --dry-run
assert_eq "zurueck Probelauf ändert nichts" "1" "$(grep -c '^set theme=' "$A/boot/grub/grub.cfg")"
lauf zurueck --ja
assert_eq "GRUB zurück: Exit 0 ($OUT)" "0" "$RC"
assert_eq "GRUB zurück: genau wie vorher" "$vorher" "$(abdruck)"
lauf zurueck --ja
assert_eq "nochmal zurück: nichts zu tun" "0 ja" "$RC $(hat "nichts zurückzunehmen")"
}

# Kernel gewechselt und Vorgaben geändert: Die alte grub.cfg würde nicht mehr starten, also neu erzeugen.
t_grub_spaeter() {
grub_system
lauf einrichten --ja
echo "linux-lts" >"$Z/kernel"
echo 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"' >>"$A/etc/default/grub"
erzeuge
lauf zurueck --ja
assert_eq "Kernelwechsel: zurück klappt ($OUT)" "0" "$RC"
assert_eq "Kernelwechsel: neuer Kernel bleibt, Aussehen weg" "1 0 0" \
  "$(grep -c 'linux	/vmlinuz-linux-lts .* quiet splash$' "$A/boot/grub/grub.cfg") $(grep -c 'vmlinuz-linux ' "$A/boot/grub/grub.cfg") $(grep -c 'theme=' "$A/boot/grub/grub.cfg")"
assert_eq "eigene Änderung an den Vorgaben bleibt" "1 0" "$(grep -c 'quiet splash' "$A/etc/default/grub") $(grep -c Orchard "$A/etc/default/grub")"
assert_not_file "$A/boot/grub/themes"
assert_not_file "$A/boot/grub/grub.cfg.vor-orchard"

# Vorgaben zwischen zwei Läufen geändert: Die erste Sicherung gilt dann nicht mehr wörtlich.
grub_system
lauf einrichten --ja
echo 'GRUB_DISABLE_RECOVERY=true' >>"$A/etc/default/grub"
erzeuge
lauf einrichten --ja
lauf zurueck --ja
assert_eq "Änderung zwischen zwei Läufen geht nicht verloren" "0 1 0" "$RC $(grep -c DISABLE_RECOVERY "$A/etc/default/grub") $(grep -c Orchard "$A/etc/default/grub")"

# Ein schon vorhandener Ordner mit unserem Namen kommt zurück.
grub_system
mkdir -p "$A/boot/grub/themes/orchard"
echo eigenes >"$A/boot/grub/themes/orchard/meins.txt"
vorher="$(abdruck)"
lauf einrichten --ja
lauf zurueck --ja
assert_eq "früherer Ordner kommt zurück" "$vorher" "$(abdruck)"
}

# --- GRUB: ablehnen, ohne etwas zu ändern ------------------------------------------------------
t_ablehnen() {
grub_system
rm "$Z/windows"
lehnt_ab "Windows ginge verloren" "osprober-efi"
grub_system
echo "linux-lts" >"$Z/kernel"
lehnt_ab "grub.cfg veraltet" "auf den neuesten Stand"
grub_system
echo "neuer" >"$A/usr/lib/grub/x86_64-efi/normal.mod"
echo "# älterer Kopf" | cat - "$A/boot/grub/grub.cfg" >"$Z/alt.cfg"
cp "$Z/alt.cfg" "$A/boot/grub/grub.cfg"
lehnt_ab "Werkzeuge neuer als das gestartete GRUB" "älter als die GRUB-Werkzeuge"
grub_system
mkdir -p "$A/sys/firmware/efi/efivars"
printf '\6\0\0\0\1' >"$A/sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
lehnt_ab "Secure Boot" "Secure Boot"
grub_system
rm "$A/boot/grub/x86_64-efi/jpeg.mod"
lehnt_ab "Modul fehlt" "jpeg"
grub_system
printf '\nGRUB_TERMINAL=console\n' >>"$A/etc/default/grub"
lehnt_ab "Textausgabe" "Textausgabe"
grub_system
printf 'menuentry "Meins" {\n}\n' >"$A/boot/grub/grub.cfg"
lehnt_ab "von Hand geschrieben" "von Hand"
grub_system
touch "$Z/mkconfig-kaputt"
lehnt_ab "grub-mkconfig bricht ab" "läuft auf diesem Gerät nicht durch"
}

# --- GRUB: Fehler mittendrin, der alte Stand kommt von selbst zurück -------------------------------
t_abbruch() {
grub_system
echo "KAPUTT" >"$Z/mit-thema-kaputt"
lehnt_ab "neue grub.cfg fehlerhaft" "wiederhergestellt"
grub_system
echo "menuentry 'Fremd' {" >"$Z/mit-thema-kaputt"
lehnt_ab "neue grub.cfg mit anderen Einträgen" "stimmen nicht"
n=0
for m in 'mkdir -p */themes/orchard' 'cp */theme.txt *' 'mv -f */default/grub.orchard-neu *' 'mv -f */grub.cfg.orchard-neu *' 'cp -p */grub.cfg *.neu'; do
  n=$((n + 1))
  grub_system
  BRICH="$m"
  lehnt_ab "Abbruch $n" "wiederhergestellt"
  BRICH=""
  assert_file "$Z/gebrochen"
  grub_system
  v="$(abdruck)"
  STOPP="$m"
  lauf einrichten --ja
  STOPP=""
  assert_file "$Z/gebrochen"
  assert_eq "Abgewürgt $n: Stand wie vorher ($OUT)" "$v" "$(abdruck)"
  assert_eq "Abgewürgt $n: nicht als erfolgreich gemeldet" "ja" "$([ "$RC" -ne 0 ] && echo ja || echo nein)"
done
}

# Auch das Zurücknehmen rollt bei einem Fehler zurück und lässt sich wiederholen.
t_abbruch_zurueck() {
grub_system
vorher="$(abdruck)"
lauf einrichten --ja
mitte="$(abdruck)"
BRICH='mv -f */grub.cfg.orchard-neu *'
lauf zurueck --ja
BRICH=""
assert_eq "Fehler beim Zurücknehmen: gemeldet" "1" "$RC"
assert_eq "Fehler beim Zurücknehmen: nichts halb" "$mitte" "$(abdruck)"
lauf zurueck --ja
assert_eq "danach klappt es" "$vorher" "$(abdruck)"
# Stromausfall mitten im Einrichten: Es gibt keinen Trap. „zurueck“ muss trotzdem aufräumen können.
grub_system
vorher="$(abdruck)"
lauf einrichten --ja
for f in "$A"/etc/orchard-start/sicherung-*/*.neu; do rm "$f"; done
lauf zurueck --ja
assert_eq "nach Stromausfall: Aussehen weg, Einträge da" "0 0 1" "$RC $(grep -c 'theme=' "$A/boot/grub/grub.cfg") $(grep -c "'Windows'" "$A/boot/grub/grub.cfg")"

# Andere Sprache als beim Erzeugen: Einträge heißen anders, sind aber dieselben.
grub_system
LAUF_LANG=de_DE.UTF-8
lauf einrichten --ja
LAUF_LANG=""
assert_eq "andere Sprache: klappt, Titel bleiben wie sie waren" "0 1" "$RC $(grep -c "^submenu 'Advanced options'" "$A/boot/grub/grub.cfg")"
}

# --- systemd-boot -------------------------------------------------------------------------
t_andere_lader() {
sd_system() {
  frisch
  mkdir -p "$A/boot/loader/entries" "$A/boot/EFI/systemd"
}
sd_system
printf 'default arch.conf\n#timeout 9\ntimeout 0\neditor no' >"$A/boot/loader/loader.conf"
vorher="$(abdruck)"
lauf einrichten --ja
assert_eq "systemd-boot: nur Wartezeit und console-mode ($OUT)" "default arch.conf|#timeout 9|timeout 5|editor no|console-mode auto|" "$(tr '\n' '|' <"$A/boot/loader/loader.conf")"
lauf zurueck --ja
assert_eq "systemd-boot zurück: wie vorher" "$vorher" "$(abdruck)"
lauf einrichten --ja
printf 'default andere.conf\n' >>"$A/boot/loader/loader.conf"
lauf zurueck --ja
assert_eq "systemd-boot: eigene Änderung bleibt" "default arch.conf|#timeout 9|editor no|default andere.conf|timeout 0|" "$(tr '\n' '|' <"$A/boot/loader/loader.conf")"
sd_system
vorher="$(abdruck)"
lauf einrichten --ja
assert_eq "systemd-boot ohne loader.conf ($OUT)" "0 timeout 5|console-mode auto|" "$RC $(tr '\n' '|' <"$A/boot/loader/loader.conf")"
lauf zurueck --ja
assert_eq "systemd-boot ohne loader.conf: wieder weg" "$vorher" "$(abdruck)"

# --- Limine ---------------------------------------------------------------------------------
limine_system() {
  frisch
  mkdir -p "$A/boot/EFI/limine"
  printf 'timeout: 3\nwallpaper: boot():/alt.png\n\n/Arch Linux\n  protocol: linux\n  path: boot():/vmlinuz-linux\n\n/Windows\n  protocol: efi\n' >"$A/boot/limine.conf"
  printf 'MZ++CONFIG_B2SUM_SIGNATURE++%0128d\0rest' 0 >"$A/boot/EFI/limine/limine_x64.efi"
}
limine_system
vorher="$(abdruck)"
lauf einrichten --ja
assert_eq "Limine einrichten: Exit 0 ($OUT)" "0" "$RC"
assert_eq "Limine: unsere Angabe zuerst" "timeout: 5" "$(grep '^timeout:' "$A/boot/limine.conf" | sed -n 1p)"
assert_eq "Limine: nur ein Bild aktiv" "wallpaper: boot():/orchard-start/hintergrund.jpg" "$(grep '^wallpaper:' "$A/boot/limine.conf")"
assert_eq "Limine: Einträge bleiben" "/Arch Linux /Windows " "$(grep '^/' "$A/boot/limine.conf" | tr '\n' ' ')"
assert_file "$A/boot/orchard-start/hintergrund.jpg"
lauf zurueck --ja
assert_eq "Limine zurück: wie vorher" "$vorher" "$(abdruck)"
lauf einrichten --ja
printf '/Neu\n  protocol: linux\n' >>"$A/boot/limine.conf"
lauf zurueck --ja
assert_eq "Limine: neuer Eintrag bleibt, altes Bild kommt zurück" "timeout: 3|wallpaper: boot():/alt.png|/Arch Linux|/Windows|/Neu|" \
  "$(grep -vE '^  |^$' "$A/boot/limine.conf" | tr '\n' '|')"
limine_system
printf 'MZ++CONFIG_B2SUM_SIGNATURE++ab12ab12ab12ab12ab12ab12\0rest' >"$A/boot/EFI/limine/limine_x64.efi"
lehnt_ab "Limine mit eingebauter Prüfsumme" "Prüfsumme"
}

# --- Erkennen -----------------------------------------------------------------------------
t_erkennen() {
grub_system
mkdir -p "$A/boot/loader"
echo "timeout 1" >"$A/boot/loader/loader.conf"
lehnt_ab "zwei Bootloader, unklar welcher" "nicht eindeutig"
efivar LoaderInfo-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f "systemd-boot 262"
lauf zeige
assert_eq "die Firmware sagt, wer gestartet hat" "ja" "$(hat "Start-Auswahl: systemd-boot")"
efivar LoaderInfo-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f "Limine 12.12.0"
lehnt_ab "gestartet von Limine, Datei nicht zu finden" "nicht eindeutig"
frisch
mkdir -p "$A/boot/EFI/refind"
echo "timeout 20" >"$A/boot/EFI/refind/refind.conf"
lehnt_ab "rEFInd: nur Anleitung" "rEFInd richtest du selbst ein"
frisch
lehnt_ab "nichts gefunden" "nicht eindeutig"

# --- Andere Systeme --------------------------------------------------------------------------
if command -v jq >/dev/null 2>&1; then
  zeilen() { printf '%s\n' "$OUT" | tr '\n' '|'; }
  frisch
  echo "root=UUID=1 rw rootflags=subvol=@" >"$A/proc/cmdline"
  lauf systeme
  assert_eq "ohne Hilfe des Bootloaders: nur ein Hinweis" '{"art":"hinweis","titel":"Windows"}|{"art": "firmware"}|' "$(zeilen)"
  echo yes >"$Z/eintrag-geht"
  cat >"$Z/bootctl.json" <<'X'
[{"id":"arch.conf","title":"Arch Linux","options":"root=UUID=1 rootflags=subvol=@ rw","isSelected":true},
{"id":"arch-lts.conf","title":"Arch Linux LTS","options":"rootflags=subvol=@ root=UUID=1 rw"},
{"id":"debian.conf","title":"Debian","showTitle":"Debian \"13\"","options":"root=UUID=2 ro"},
{"id":"auto-windows","title":"Windows 11"},
{"id":"auto-reboot-to-firmware-setup","title":"Reboot Into Firmware Interface"}]
X
  lauf systeme
  assert_eq "andere Systeme mit Titel, das eigene nicht" \
    '{"art":"eintrag","id":"debian.conf","titel":"Debian \"13\""}|{"art":"eintrag","id":"auto-windows","titel":"Windows 11"}|{"art": "firmware"}|' "$(zeilen)"
  touch "$Z/bootctl-kaputt"
  lauf systeme
  assert_eq "Startpartition nicht lesbar: Kennungen vom Anmeldedienst" \
    '{"art":"eintrag","id":"debian.conf","titel":"debian"}|{"art":"eintrag","id":"auto-windows","titel":"Windows"}|{"art": "firmware"}|' "$(zeilen)"
  assert_eq "systeme fragt nie nach sudo" "" "$(cat "$Z/log")"
fi
}

for t in t_allgemein t_grub t_grub_spaeter t_ablehnen t_abbruch t_abbruch_zurueck t_andere_lader t_erkennen; do starte "$t"; done
wait
for i in $(seq "$TEIL"); do
  cat "$TMP/ausgabe$i"
  if read -r gut schlecht <"$TMP/ergebnis$i"; then
    PASSES=$((PASSES + gut)) FAILS=$((FAILS + schlecht))
  else
    assert_eq "Teil $i lief durch" "ja" "nein"
  fi
done
finish
