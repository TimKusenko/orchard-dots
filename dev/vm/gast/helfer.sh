#!/bin/sh
# Läuft automatisch im Alpine-Helfersystem: teilt die Platte auf, entpackt das
# Arch-Rootfs und startet darin einrichten.sh. Ausgabe geht auf die serielle Konsole.
exec >/dev/ttyAMA0 2>&1
set -eu

ende() {
    status=$?
    trap - EXIT
    if [ "$status" -eq 0 ]; then echo "ORCHARD_FERTIG"; else echo "ORCHARD_FEHLER $status"; fi
    sync
    poweroff -f
}
trap ende EXIT

# Gerät anhand der in QEMU vergebenen Seriennummer finden
geraet() {
    for pfad in /sys/block/vd*; do
        if [ "$(cat "$pfad/serial" 2>/dev/null)" = "$1" ]; then
            echo "/dev/${pfad##*/}"
            return 0
        fi
    done
    echo "Gerät $1 fehlt" >&2
    return 1
}

platte=$(geraet platte)
rootfs=$(geraet rootfs)

echo "== Helferpakete"
cat > /etc/apk/repositories <<REPO
https://dl-cdn.alpinelinux.org/alpine/v3.25/main
https://dl-cdn.alpinelinux.org/alpine/v3.25/community
REPO
versuch=0
until apk add --no-cache sfdisk e2fsprogs dosfstools libarchive-tools; do
    versuch=$((versuch + 1))
    [ "$versuch" -lt 5 ] || exit 1
    sleep 3
done

echo "== Platte aufteilen"
sfdisk "$platte" <<TABELLE
label: gpt
size=512M, type=uefi
type=linux
TABELLE
mdev -s
modprobe ext4
modprobe vfat
mkfs.vfat -F 32 -n ORCHARDEFI "${platte}1"
mkfs.ext4 -q -L orchard "${platte}2"
mkdir -p /mnt/arch
mount "${platte}2" /mnt/arch

echo "== Rootfs entpacken"
bsdtar -xpf "$rootfs" -C /mnt/arch

# /boot wird die EFI-Partition. FAT kennt keine Besitzer, deshalb ohne Rechte kopieren.
# Die Gerätebäume (dtbs) braucht eine UEFI-VM nicht.
rm -rf /mnt/arch/boot/dtbs
mkdir /tmp/efi
mount "${platte}1" /tmp/efi
cp -R /mnt/arch/boot/. /tmp/efi/
umount /tmp/efi
rm -rf /mnt/arch/boot/*
mount "${platte}1" /mnt/arch/boot

mount -t proc proc /mnt/arch/proc
mount -t sysfs sys /mnt/arch/sys
mount --rbind /dev /mnt/arch/dev
mount -t tmpfs tmpfs /mnt/arch/run
mount -t tmpfs tmpfs /mnt/arch/tmp
rm -f /mnt/arch/etc/resolv.conf
cp /etc/resolv.conf /mnt/arch/etc/resolv.conf
cp /etc/orchard/einrichten.sh /etc/orchard/schluessel.pub /mnt/arch/tmp/

echo "== Arch einrichten"
chroot /mnt/arch /bin/bash /tmp/einrichten.sh

# Freie Blöcke an den Mac zurückgeben, damit das Abbild klein bleibt
fstrim -v /mnt/arch || true
umount /mnt/arch/boot
sync
mount -o remount,ro /mnt/arch || true
