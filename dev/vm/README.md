# Testumgebung: Arch Linux in einer VM

Echtes Arch Linux ARM mit Hyprland und Quickshell in QEMU, für Macs mit Apple-Chip.
Gebraucht werden nur `qemu` und `gpg` (beides über Homebrew). Alle großen Dateien
liegen in `~/.cache/orchard-vm`.

```sh
dev/vm/vm.sh anlegen                  # einmalig, braucht etwa 10,5 GB freien Platz
dev/vm/vm.sh start
dev/vm/vm.sh kopiere dev/vm/probe/ probe/
dev/vm/vm.sh ssh 'mkdir -p ~/.config/hypr && cp probe/hyprland.lua ~/.config/hypr/'
dev/vm/vm.sh desktop                  # Hyprland ohne Login starten
dev/vm/vm.sh bild /tmp/probe.png      # Wayland-Bild
dev/vm/vm.sh zuruecksetzen            # sauberer Stand, VM ist danach aus
```

Selbst ausprobieren, im eigenen Fenster mit Maus, Tastatur und Ton:

```sh
dev/vm/vm.sh start --fenster          # ⌥ ist die Super-Taste, Strg+⌥+G gibt die Maus frei
dev/vm/vm.sh stopp
```

Hyprland neu starten: `vm.sh ssh sudo systemctl stop orchard-desktop`, dann `vm.sh desktop`.

Den echten Login prüfen (Benutzer `test`, Passwort `test`):

```sh
dev/vm/vm.sh bild --roh /tmp/login.png
dev/vm/vm.sh tippe test; dev/vm/vm.sh taste ret; sleep 2
dev/vm/vm.sh tippe test; dev/vm/vm.sh taste ret
```

Programme, die über SSH in die laufende Sitzung sollen, brauchen
`XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1`; `hyprctl` zusätzlich `-i 0`.

Nicht prüfbar: echte Grafikkarte und deren Tempo (hier rechnet llvmpipe auf der CPU),
WLAN, Bluetooth, Akku, Helligkeit, Deckel und Ruhezustand sowie Pakete, die es
nur für x86_64 gibt.
