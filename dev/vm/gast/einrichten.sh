#!/bin/bash
# Läuft im chroot des frisch entpackten Arch Linux ARM und stellt den sauberen Stand her.
set -euo pipefail
export LC_ALL=C

pakete=(
    base-devel git openssh rsync jq sudo
    grim networkmanager pipewire wireplumber mesa
    hyprland quickshell kitty
    inter-font ttf-material-symbols-variable
    greetd greetd-tuigreet
)

# Landlock und der Download-Benutzer funktionieren im chroot des Helfers nicht
pac() { pacman --noconfirm --noprogressbar --disable-sandbox "$@"; }

echo "== Schlüsselbund"
pacman-key --init
pacman-key --populate archlinuxarm

# Firmware für echte Hardware ist in der VM nutzlos und sehr groß
mapfile -t firmware < <(pacman -Qq | grep '^linux-firmware' || true)
if [ "${#firmware[@]}" -gt 0 ]; then pac -Rdd "${firmware[@]}"; fi
sed -i '/^\[options\]/a NoExtract = boot/dtbs/* usr/share/doc/* usr/share/gtk-doc/*' /etc/pacman.conf

# Initramfs fest auf die Geräte der VM ausrichten
mkdir -p /etc/mkinitcpio.conf.d
echo 'MODULES+=(virtio_pci virtio_blk virtio_gpu ext4)' > /etc/mkinitcpio.conf.d/orchard-vm.conf
echo 'KEYMAP=de-latin1' > /etc/vconsole.conf

echo "== Pakete"
versuch=0
until pac -Syu --needed "${pakete[@]}"; do
    versuch=$((versuch + 1))
    [ "$versuch" -lt 3 ] || exit 1
    sleep 5
done

echo "== Sprache, Tastatur, Name"
sed -i 's/^#\(de_DE.UTF-8 UTF-8\)/\1/; s/^#\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen
echo 'LANG=de_DE.UTF-8' > /etc/locale.conf
# Gilt auch für SSH-Befehle ohne Login-Shell
echo 'LANG=de_DE.UTF-8' >> /etc/environment
echo 'orchard-vm' > /etc/hostname
ln -sf /usr/share/zoneinfo/Europe/Berlin /etc/localtime

echo "== Benutzer"
userdel -r alarm 2>/dev/null || true
passwd -l root
useradd -m -G wheel,video,input -s /bin/bash test
echo 'test:test' | chpasswd
echo 'test ALL=(ALL:ALL) NOPASSWD: ALL' > /etc/sudoers.d/test
chmod 440 /etc/sudoers.d/test
install -d -m 700 -o test -g test /home/test/.ssh
install -m 600 -o test -g test /tmp/schluessel.pub /home/test/.ssh/authorized_keys
ssh-keygen -A
cat > /etc/ssh/sshd_config.d/10-orchard.conf <<SSHD
PasswordAuthentication no
PermitRootLogin no
SSHD

echo "== Anmeldung"
mkdir -p /etc/greetd
cat > /etc/greetd/config.toml <<'GREETD'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd start-hyprland"
user = "greeter"
GREETD

echo "== Dienste"
systemctl disable systemd-networkd.service systemd-networkd.socket || true
systemctl mask systemd-networkd-wait-online.service
systemctl enable sshd.service NetworkManager.service systemd-resolved.service greetd.service fstrim.timer
# NetworkManager gibt seine DNS-Server an systemd-resolved weiter
ln -sf ../run/systemd/resolve/stub-resolv.conf /etc/resolv.conf

echo "== Start"
cat > /etc/fstab <<FSTAB
LABEL=orchard     /      ext4  rw,relatime,discard  0 1
LABEL=ORCHARDEFI  /boot  vfat  rw,umask=0077        0 2
FSTAB
mkinitcpio -P
bootctl --esp-path=/boot --no-variables install
mkdir -p /boot/loader/entries
printf 'default arch.conf\ntimeout 2\n' > /boot/loader/loader.conf
cat > /boot/loader/entries/arch.conf <<EINTRAG
title   Arch Linux (orchard-vm)
linux   /Image
initrd  /initramfs-linux.img
options root=LABEL=orchard rw console=ttyAMA0 console=tty0 quiet
EINTRAG
test -s /boot/Image
test -s /boot/initramfs-linux.img

# Der Schlüsseldienst hielte sonst das Dateisystem beim Aushängen offen
gpgconf --homedir /etc/pacman.d/gnupg --kill all || true
rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/*
: > /etc/machine-id
df -h /
