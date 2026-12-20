#!/bin/bash
# Testumgebung: Arch Linux ARM in QEMU auf einem Mac mit Apple-Chip.
# Alle großen Dateien liegen in ~/.cache/orchard-vm, nie im Repo.
set -euo pipefail

hier=$(cd "$(dirname "$0")" && pwd)
lager="$HOME/.cache/orchard-vm"
basis="$lager/basis.qcow2"        # sauberer Stand, wird nach dem Anlegen nie beschrieben
arbeit="$lager/arbeit.qcow2"      # Overlay mit allen Änderungen
variablen="$lager/uefi-vars.fd"
pid_datei="$lager/qemu.pid"
monitor="$lager/monitor.sock"
ssh_konfig="$lager/ssh_config"
helfer_pid="$lager/helfer.pid"

port="${ORCHARD_VM_PORT:-2229}"
speicher="${ORCHARD_VM_RAM:-4096}"
kerne="${ORCHARD_VM_KERNE:-6}"
platte_groesse=9G
reserve_mb=4096                   # so viel muss auf dem Mac immer frei bleiben

alpine_name=alpine-virt-3.25.1-aarch64.iso
alpine_url="https://dl-cdn.alpinelinux.org/alpine/v3.25/releases/aarch64/$alpine_name"
alpine_sha256=cf1d3e11b10a910f56c09f5c72209f895ad568cc1bf05518958c3d1675bd4ebd
arch_name=ArchLinuxARM-aarch64-latest.tar.gz
arch_url="http://os.archlinuxarm.org/os/$arch_name"
# Öffentlicher Signaturschlüssel des „Arch Linux ARM Build System"
arch_schluessel=68B3537F39A313B3E574D06777193F152BDBE6A6

meldung() { printf '%s\n' "$*" >&2; }
abbruch() { meldung "Fehler: $*"; exit 1; }

hilfe() {
    cat <<'HILFE'
Benutzung: vm.sh <befehl>

  anlegen                  VM einmalig bauen (lädt etwa 1 GB plus Pakete)
  start [--fenster]        VM starten und auf SSH warten; mit Fenster zum Selbstbedienen
                           (⌥ ist die Super-Taste, Strg+⌥+G gibt die Maus frei)
  stopp                    VM sauber herunterfahren
  ssh [befehl]             Befehl in der VM ausführen oder Sitzung öffnen
  kopiere <quelle> <ziel>  Datei oder Ordner vom Mac in die VM kopieren (rsync)
  desktop                  Hyprland ohne Login auf tty3 starten
  bild <datei.png>         Bildschirmfoto der Wayland-Sitzung (grim)
  bild --roh <datei.png>   Bildschirmfoto der VM-Grafikkarte (auch Login und Konsole)
  taste <tasten>...        Tasten drücken, z. B.: taste ctrl-alt-f2 ret
  tippe <text>             Text auf deutscher Tastatur tippen
  zuruecksetzen            alle Änderungen verwerfen, zurück zum sauberen Stand
  loeschen                 VM und alle zugehörigen Dateien entfernen

Umgebung: ORCHARD_VM_PORT (2229), ORCHARD_VM_RAM (4096, Höchstwert),
          ORCHARD_VM_KERNE (6, Höchstwert)
Anmeldung in der VM: Benutzer test, Passwort test
HILFE
}

# Prüft, ob nach einem Schritt mit <MB> Bedarf noch die Reserve frei bleibt
platz_pruefen() {
    local frei
    frei=$(df -m "$HOME" | awk 'NR==2 {print $4}')
    if [ "$frei" -lt $((reserve_mb + $1)) ]; then
        abbruch "Nur $frei MB frei, gebraucht werden $1 MB plus $reserve_mb MB Reserve."
    fi
}

# Nur ein Prozess, der wirklich zu dieser VM gehört, zählt als laufend
prozess_laeuft() {
    local pid aufruf
    [ -f "$1" ] || return 1
    pid=$(cat "$1")
    [ -n "$pid" ] || return 1
    aufruf=$(ps -p "$pid" -o command= 2>/dev/null) || return 1
    case "$aufruf" in
        *qemu-system-aarch64*"$lager/"*) return 0 ;;
        *) return 1 ;;
    esac
}
laeuft() { prozess_laeuft "$pid_datei"; }
muss_laufen() { laeuft || abbruch "Die VM läuft nicht. Erst: vm.sh start"; }
muss_existieren() { [ -f "$basis" ] || abbruch "Es gibt noch keine VM. Erst: vm.sh anlegen"; }

# Schickt Zeilen von der Standardeingabe an den QEMU-Monitor (wartet 1 s auf Antwort)
monitor_senden() { nc -U -w 1 "$monitor" >/dev/null; }

vm_ssh() { ssh -F "$ssh_konfig" orchard-vm "$@"; }

firmware_ordner() {
    local ordner
    ordner=$(dirname "$(dirname "$(command -v qemu-system-aarch64)")")/share/qemu
    [ -f "$ordner/edk2-aarch64-code.fd" ] || abbruch "UEFI-Firmware fehlt in $ordner"
    echo "$ordner"
}

overlay_anlegen() {
    rm -f "$arbeit" "$variablen"
    qemu-img create -q -f qcow2 -b "$basis" -F qcow2 "$arbeit"
    cp "$(firmware_ordner)/edk2-arm-vars.fd" "$variablen"
    chmod 600 "$variablen"
}

arch_laden() {
    local gpg_heim="$lager/gnupg" ablage="$lager/laden" ergebnis
    curl -fL --retry 3 -sS -o "$ablage/$arch_name" "$arch_url"
    curl -fL --retry 3 -sS -o "$ablage/$arch_name.sig" "$arch_url.sig"
    mkdir -p "$gpg_heim"
    chmod 700 "$gpg_heim"
    curl -fsSL --retry 3 -o "$ablage/arch.asc" \
        "https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0x$arch_schluessel"
    gpg --homedir "$gpg_heim" --batch --quiet --import "$ablage/arch.asc"
    # VALIDSIG nennt den Fingerabdruck, damit nur genau dieser Schlüssel gilt
    ergebnis=$(gpg --homedir "$gpg_heim" --batch --status-fd 1 \
        --verify "$ablage/$arch_name.sig" "$ablage/$arch_name" 2>/dev/null) || ergebnis=''
    grep -q "^\[GNUPG:\] VALIDSIG .*$arch_schluessel" <<< "$ergebnis" \
        || abbruch "Die Signatur des Arch-Archivs stimmt nicht."
    meldung "Signatur des Arch-Archivs ist gültig."
}

# Alpine liest beim Start jedes *.apkovl.tar.gz und legt es über sein Wurzelsystem
helfer_overlay_bauen() {
    local bau="$lager/laden/overlay" ziel="$lager/laden/zugabe"
    mkdir -p "$bau/etc/local.d" "$bau/etc/runlevels/default" "$bau/etc/network" \
        "$bau/etc/orchard" "$ziel"
    cp "$hier/gast/helfer.sh" "$bau/etc/local.d/orchard.start"
    chmod 755 "$bau/etc/local.d/orchard.start"
    cp "$hier/gast/einrichten.sh" "$bau/etc/orchard/einrichten.sh"
    cp "$lager/schluessel.pub" "$bau/etc/orchard/schluessel.pub"
    touch "$bau/etc/.default_boot_services"
    echo helfer > "$bau/etc/hostname"
    printf 'auto lo\niface lo inet loopback\nauto eth0\niface eth0 inet dhcp\n' \
        > "$bau/etc/network/interfaces"
    ln -s /etc/init.d/local "$bau/etc/runlevels/default/local"
    ln -s /etc/init.d/networking "$bau/etc/runlevels/default/networking"
    COPYFILE_DISABLE=1 tar --uid 0 --gid 0 --uname root --gname root --no-xattrs \
        -czf "$ziel/helfer.apkovl.tar.gz" -C "$bau" etc
}

aufraeumen_anlegen() {
    if prozess_laeuft "$helfer_pid"; then kill "$(cat "$helfer_pid")" 2>/dev/null || true; fi
    rm -rf "$lager/laden" "$lager/gnupg" "$helfer_pid" "$lager/basis.neu.qcow2"
}

anlegen() {
    local ablage="$lager/laden" neu="$lager/basis.neu.qcow2" firmware gewartet=0
    [ ! -f "$basis" ] || abbruch "Es gibt schon eine VM. Erst: vm.sh loeschen"
    if prozess_laeuft "$helfer_pid"; then abbruch "Das Anlegen läuft bereits."; fi
    firmware=$(firmware_ordner)
    platz_pruefen 6500
    mkdir -p "$ablage"
    chmod 700 "$lager"
    trap aufraeumen_anlegen EXIT

    if [ ! -f "$lager/schluessel" ]; then
        ssh-keygen -q -t ed25519 -N '' -C orchard-vm -f "$lager/schluessel"
    fi
    cat > "$ssh_konfig" <<KONFIG
Host orchard-vm
    HostName 127.0.0.1
    Port $port
    User test
    IdentityFile "$lager/schluessel"
    IdentitiesOnly yes
    IdentityAgent none
    UserKnownHostsFile "$lager/known_hosts"
    StrictHostKeyChecking accept-new
    ConnectTimeout 5
    LogLevel ERROR
KONFIG

    meldung "Lade den Alpine-Helfer …"
    curl -fL --retry 3 -sS -o "$ablage/$alpine_name" "$alpine_url"
    echo "$alpine_sha256  $ablage/$alpine_name" | shasum -a 256 -c - >/dev/null \
        || abbruch "Die Prüfsumme des Alpine-Abbilds stimmt nicht."
    meldung "Lade Arch Linux ARM (etwa 830 MB) …"
    arch_laden
    helfer_overlay_bauen
    platz_pruefen 5500

    qemu-img create -q -f qcow2 "$neu" "$platte_groesse"
    meldung "Richte Arch ein (Protokoll: $lager/anlegen.log) …"
    qemu-system-aarch64 -name orchard-helfer -machine virt -accel hvf -cpu host \
        -smp "$kerne" -m 2048 -display none -monitor none \
        -bios "$firmware/edk2-aarch64-code.fd" \
        -serial "file:$lager/anlegen.log" -pidfile "$helfer_pid" \
        -drive "if=none,id=platte,file=$neu,format=qcow2,discard=unmap,detect-zeroes=unmap" \
        -device virtio-blk-pci,drive=platte,serial=platte \
        -drive "if=none,id=rootfs,file=$ablage/$arch_name,format=raw,readonly=on" \
        -device virtio-blk-pci,drive=rootfs,serial=rootfs \
        -drive "if=none,id=zugabe,file=fat:$ablage/zugabe,format=raw,readonly=on" \
        -device virtio-blk-pci,drive=zugabe,serial=zugabe \
        -drive "if=none,id=iso,file=$ablage/$alpine_name,format=raw,readonly=on" \
        -device virtio-blk-pci,drive=iso,serial=iso,bootindex=0 \
        -netdev user,id=netz -device virtio-net-pci,netdev=netz \
        -device virtio-rng-pci &
    local kind=$!
    while kill -0 "$kind" 2>/dev/null; do
        sleep 5
        gewartet=$((gewartet + 5))
        [ "$gewartet" -lt 3600 ] || abbruch "Das Einrichten dauert länger als eine Stunde."
        # Während des Schreibens die Reserve überwachen
        platz_pruefen 0
    done
    wait "$kind" || abbruch "Der Helfer ist abgestürzt."
    grep -q ORCHARD_FERTIG "$lager/anlegen.log" \
        || abbruch "Einrichten fehlgeschlagen, siehe $lager/anlegen.log"
    mv "$neu" "$basis"
    chmod 400 "$basis"
    rm -f "$lager/known_hosts"
    overlay_anlegen
    meldung "Fertig. Weiter mit: vm.sh start"
}

start() {
    local firmware versuch=0 fenster=0 anzeige=(-display none -daemonize)
    case "${1:-}" in
        --fenster) fenster=1 ;;
        "") ;;
        *) abbruch "Unbekannte Option: $1" ;;
    esac
    muss_existieren
    if laeuft; then meldung "Die VM läuft schon. Für ein Fenster erst: vm.sh stopp"; return 0; fi
    [ "$speicher" -le 4096 ] || abbruch "Höchstens 4096 MB Arbeitsspeicher erlaubt."
    [ "$kerne" -le 6 ] || abbruch "Höchstens 6 Kerne erlaubt."
    platz_pruefen 0
    firmware=$(firmware_ordner)
    rm -f "$monitor" "$pid_datei"
    sed -i '' "s/^    Port .*/    Port $port/" "$ssh_konfig"
    if [ "$fenster" -eq 1 ]; then
        # shellcheck disable=SC2054 # das Komma gehört zu QEMU
        # ⌘ und ⌥ getauscht: ⌘+Leertaste gehört auf dem Mac schon der Suche.
        anzeige=(-display 'cocoa,zoom-to-fit=on,swap-opt-cmd=on'
            -audiodev coreaudio,id=ton -device intel-hda -device hda-output,audiodev=ton)
    fi
    qemu_starten() {
        qemu-system-aarch64 "${anzeige[@]}" -name orchard-vm -machine virt -accel hvf -cpu host \
        -smp "$kerne" -m "$speicher" \
        -pidfile "$pid_datei" -serial "file:$lager/konsole.log" \
        -monitor "unix:$monitor,server=on,wait=off" \
        -drive "if=pflash,format=raw,readonly=on,file=$firmware/edk2-aarch64-code.fd" \
        -drive "if=pflash,format=raw,file=$variablen" \
        -drive "if=none,id=platte,file=$arbeit,format=qcow2,discard=unmap,detect-zeroes=unmap" \
        -device virtio-blk-pci,drive=platte,serial=platte,bootindex=0 \
        -device virtio-gpu-pci,xres=1920,yres=1080 \
        -device qemu-xhci -device usb-kbd -device usb-tablet \
        -netdev "user,id=netz,hostfwd=tcp:127.0.0.1:$port-:22" \
        -device virtio-net-pci,netdev=netz -device virtio-rng-pci
    }
    if [ "$fenster" -eq 1 ]; then
        # Fenster und -daemonize vertragen sich auf dem Mac nicht.
        (trap '' HUP; qemu_starten </dev/null >"$lager/qemu.log" 2>&1 &)
        sleep 2
    else
        qemu_starten
    fi
    meldung "VM startet, warte auf SSH …"
    until vm_ssh true 2>/dev/null; do
        versuch=$((versuch + 1))
        laeuft || abbruch "Die VM ist abgestürzt, siehe $lager/konsole.log"
        [ "$versuch" -lt 45 ] || abbruch "SSH antwortet nicht, siehe $lager/konsole.log"
        sleep 2
    done
    meldung "VM läuft (SSH auf 127.0.0.1:$port)."
}

stopp() {
    local sekunden=0
    if ! laeuft; then meldung "Die VM läuft nicht."; return 0; fi
    vm_ssh sudo systemctl poweroff >/dev/null 2>&1 \
        || echo system_powerdown | monitor_senden || true
    while laeuft; do
        sleep 1
        sekunden=$((sekunden + 1))
        if [ "$sekunden" -eq 40 ]; then
            meldung "Sauberes Herunterfahren klappt nicht, schalte hart aus."
            kill "$(cat "$pid_datei")"
        fi
        [ "$sekunden" -lt 50 ] || abbruch "QEMU lässt sich nicht beenden."
    done
    rm -f "$pid_datei" "$monitor"
    meldung "VM ist aus."
}

kopiere() {
    [ $# -eq 2 ] || abbruch "Benutzung: vm.sh kopiere <quelle> <ziel>"
    muss_laufen
    rsync -a -e "ssh -F '$ssh_konfig'" "$1" "orchard-vm:$2"
}

# Startet Hyprland als echte Sitzung (PAM, logind, Seat) auf tty3, ohne Login-Bildschirm
desktop() {
    muss_laufen
    vm_ssh bash -s <<'GAST'
set -euo pipefail
export XDG_RUNTIME_DIR=/run/user/$(id -u)
sudo systemctl reset-failed orchard-desktop.service 2>/dev/null || true
if systemctl is-active -q orchard-desktop.service; then
    echo "Hyprland läuft schon." >&2
    exit 0
fi
sudo systemd-run --quiet --collect --unit=orchard-desktop \
    -p User=test -p PAMName=login -p WorkingDirectory=/home/test \
    -p TTYPath=/dev/tty3 -p StandardInput=tty -p StandardOutput=journal \
    -p TTYReset=yes -p TTYVHangup=yes -p UtmpIdentifier=tty3 \
    -E XDG_SESSION_TYPE=wayland -E XDG_SEAT=seat0 -E XDG_VTNR=3 \
    bash -lc start-hyprland
sudo chvt 3
for _ in $(seq 20); do
    if [[ "$(hyprctl instances 2>/dev/null)" == *"wl socket"* ]]; then exit 0; fi
    systemctl is-active -q orchard-desktop.service || break
    sleep 1
done
echo "Hyprland startet nicht:" >&2
sudo journalctl -u orchard-desktop -n 40 --no-pager >&2
exit 1
GAST
}

# Bild von der Grafikkarte der VM: zeigt auch Startmenü, Login und Textkonsole
bild_roh() {
    local zwischen="$lager/bild.png" versuch=0
    rm -f "$zwischen"
    echo "screendump \"$zwischen\" -f png" | monitor_senden
    until [ -s "$zwischen" ]; do
        versuch=$((versuch + 1))
        [ "$versuch" -lt 20 ] || abbruch "QEMU hat kein Bild geliefert."
        sleep 0.2
    done
    mv "$zwischen" "$1"
}

bild() {
    local roh=nein
    if [ "${1:-}" = --roh ]; then roh=ja; shift; fi
    [ $# -eq 1 ] || abbruch "Benutzung: vm.sh bild [--roh] <datei.png>"
    muss_laufen
    if [ "$roh" = ja ]; then bild_roh "$1"; return; fi
    # Erst in eine Zwischendatei, damit bei Fehlern kein leeres Bild liegen bleibt
    if ! vm_ssh bash -s > "$lager/bild.png" <<'GAST'
export XDG_RUNTIME_DIR=/run/user/$(id -u)
for socket in $(ls -t "$XDG_RUNTIME_DIR" | grep -E '^wayland-[0-9]+$'); do
    if WAYLAND_DISPLAY=$socket timeout 20 grim -; then exit 0; fi
done
echo "Keine sichtbare Wayland-Sitzung gefunden." >&2
exit 1
GAST
    then
        rm -f "$lager/bild.png"
        abbruch "Kein Bild. Läuft ein Desktop und ist er gerade sichtbar? (vm.sh desktop oder Login)"
    fi
    mv "$lager/bild.png" "$1"
}

# QEMU reiht Tastendrücke ein und spielt sie erst danach ab. Hier wird gewartet,
# bis die Schlange leer ist, damit das nächste Bild oder Kommando nicht zu früh kommt.
tasten_senden() {
    local befehle=$1 haltezeit=$2 einzeln
    printf '%s' "$befehle" | monitor_senden
    # Einzelne Tasten = Zeilen plus Bindestriche zwischen den Kombinationen
    einzeln=$(printf '%s' "$befehle" | tr -cd '\n-' | wc -c)
    sleep "$(awk -v n="$einzeln" -v h="$haltezeit" 'BEGIN { print n * h * 3 / 1000 }')"
}

taste() {
    local kombination befehle=''
    [ $# -ge 1 ] || abbruch "Benutzung: vm.sh taste <tasten>..."
    muss_laufen
    for kombination in "$@"; do
        [[ "$kombination" =~ ^[a-z0-9_-]+$ ]] || abbruch "Ungültige Taste: $kombination"
        befehle="${befehle}sendkey $kombination 40"$'\n'
    done
    tasten_senden "$befehle" 40
}

# QEMU kennt nur Tastenpositionen der US-Tastatur; hier steht, was darauf im
# deutschen Layout liegt.
zeichen_zu_taste() {
    case "$1" in
        y) echo z ;;  z) echo y ;;  Y) echo shift-z ;;  Z) echo shift-y ;;
        [abcdefghijklmnopqrstuvwx0123456789]) echo "$1" ;;
        [ABCDEFGHIJKLMNOPQRSTUVWX]) echo "shift-$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" ;;
        ' ') echo spc ;;             $'\n') echo ret ;;         $'\t') echo tab ;;
        .) echo dot ;;               :) echo shift-dot ;;
        ,) echo comma ;;             \;) echo shift-comma ;;
        -) echo slash ;;             _) echo shift-slash ;;
        +) echo bracket_right ;;     \*) echo shift-bracket_right ;;
        \#) echo backslash ;;        \') echo shift-backslash ;;
        '<') echo less ;;            '>') echo shift-less ;;    '|') echo alt_r-less ;;
        '!') echo shift-1 ;;         '"') echo shift-2 ;;       '$') echo shift-4 ;;
        %) echo shift-5 ;;           '&') echo shift-6 ;;       /) echo shift-7 ;;
        '(') echo shift-8 ;;         ')') echo shift-9 ;;       =) echo shift-0 ;;
        '?') echo shift-minus ;;     \\) echo alt_r-minus ;;
        '{') echo alt_r-7 ;;         '[') echo alt_r-8 ;;
        ']') echo alt_r-9 ;;         '}') echo alt_r-0 ;;
        '@') echo alt_r-q ;;         '~') echo alt_r-bracket_right ;;
        ä) echo apostrophe ;;        ö) echo semicolon ;;       ü) echo bracket_left ;;
        Ä) echo shift-apostrophe ;;  Ö) echo shift-semicolon ;; Ü) echo shift-bracket_left ;;
        ß) echo minus ;;
        *) return 1 ;;
    esac
}

tippe() {
    local text i zeichen kombination befehle=''
    [ $# -eq 1 ] || abbruch "Benutzung: vm.sh tippe <text>"
    muss_laufen
    text=$1
    # Ohne UTF-8 zerlegt bash Umlaute in einzelne Bytes
    local LC_ALL=de_DE.UTF-8
    for ((i = 0; i < ${#text}; i++)); do
        zeichen=${text:i:1}
        kombination=$(zeichen_zu_taste "$zeichen") || abbruch "Zeichen nicht unterstützt: $zeichen"
        befehle="${befehle}sendkey $kombination 20"$'\n'
    done
    tasten_senden "$befehle" 20
}

zuruecksetzen() {
    muss_existieren
    stopp
    overlay_anlegen
    meldung "Sauberer Stand ist wiederhergestellt."
}

loeschen() {
    [ -d "$lager" ] || { meldung "Nichts zu löschen."; return 0; }
    if prozess_laeuft "$helfer_pid"; then abbruch "Das Anlegen läuft noch."; fi
    stopp
    rm -rf "$lager"
    meldung "VM ist gelöscht."
}

befehl="${1:-hilfe}"
[ $# -eq 0 ] || shift
case "$befehl" in
    start) start "$@" ;;
    anlegen | stopp | desktop | zuruecksetzen | loeschen) "$befehl" ;;
    kopiere | bild | taste | tippe) "$befehl" "$@" ;;
    ssh) muss_laufen; vm_ssh "$@" ;;
    hilfe | -h | --help) hilfe ;;
    *) hilfe >&2; exit 1 ;;
esac
