# Start-Auswahl

`orchard-startmenue` gibt der Auswahl, die beim Einschalten erscheint, Orchards Aussehen. Dein Bootloader bleibt derselbe.

*This guide is in German. `orchard-startmenue --help` is available in English (`ORCHARD_LANG=en`).*

```
orchard-startmenue zeige                     # ansehen, ändert nichts
orchard-startmenue einrichten [--zeit 5]     # fragt vorher, sichert, prüft
orchard-startmenue zurueck                   # alles wie vorher
```

Mit `--dry-run` siehst du nur, was passieren würde.

## Was möglich ist

| Bootloader | Was sich ändert |
|---|---|
| GRUB | Bild, Schrift, runde Auswahl, Wartezeit |
| systemd-boot | Wartezeit und, falls nicht gesetzt, `console-mode auto`. Bilder und Farben kann es nicht. |
| Limine | Bild, Farben, Wartezeit. Die eingebaute Pixelschrift bleibt. |
| rEFInd und andere | nichts, nur ein Hinweis |

Sind mehrere Bootloader da und die Firmware sagt nicht, welcher gestartet hat, ändert Orchard nichts.

## Was nie angefasst wird

Bootloader-Programme (`grub-install` und ähnliche), EFI-Einträge, Kernel, Initramfs und Partitionen.

## So bleibt der Laptop startfähig

1. **Vorher probieren (GRUB):** Orchard erzeugt die `grub.cfg` erst ohne jede Änderung in eine Testdatei. Weichen Einträge oder Startzeilen vom laufenden Stand ab, hört es auf.
2. **Sichern:** Kopien liegen in `/etc/orchard-start/sicherung-<Zeit>/`.
3. **Daneben schreiben, dann tauschen:** Bei Stromausfall gilt die alte oder die neue Datei, nie eine halbe.
4. **Prüfen:** `grub-script-check`, und alle Einträge müssen genau gleich sein.
5. **Von selbst zurück:** Stimmt etwas nicht oder drückst du Strg+C, kommt der alte Stand wieder.

Halte trotzdem einen Arch-USB-Stick bereit.

`zurueck` legt die alten Dateien genau so wieder hin. Hast du seither etwas geändert, etwa den Kernel gewechselt, würde die alte `grub.cfg` vielleicht nicht mehr starten. Dann nimmt Orchard nur seine eigenen Zeilen heraus und erzeugt die Datei neu, mit denselben Prüfungen. Die Sicherungen bleiben liegen, bis du sie löschst.

## Wenn Orchard ablehnt

- **„Beim Neuerzeugen würde sich das oben ändern oder fehlen":** Deine `grub.cfg` ist nicht auf dem Stand deines Systems. Erzeuge sie selbst neu und starte einmal neu:
  ```
  $ sudo cp /boot/grub/grub.cfg /boot/grub/grub.cfg.alt
  $ sudo grub-mkconfig -o /boot/grub/grub.cfg
  ```
  Steht Windows in der Liste der fehlenden Einträge: vorher `sudo pacman -S os-prober` und in `/etc/default/grub` die Zeile `GRUB_DISABLE_OS_PROBER=false`.
- **„Das GRUB, das startet, ist älter als die GRUB-Werkzeuge":** Das Paket wurde aktualisiert, der Bootloader auf der Platte nicht. Wie man ihn erneuert, hängt vom Gerät ab: [ArchWiki zu GRUB](https://wiki.archlinux.org/title/GRUB). Orchard macht das bewusst nicht.
- **„Secure Boot ist an":** GRUB lädt dann keine zusätzlichen Bilder und Schriften.
- **„Limine prüft seine Einstellungen mit einer Prüfsumme":** Jede Änderung könnte dort den Start verhindern.

## Notfall: Es startet nicht

**Das Menü erscheint noch (GRUB):** Drücke `C` und tippe (auf der Konsole gilt die amerikanische Tastatur):

```
configfile $prefix/grub.cfg.vor-orchard
```

Das öffnet die alte Auswahl. Nach dem Start: `orchard-startmenue zurueck`.

**Es erscheint nichts mehr:** Vom Arch-USB-Stick starten, die Partitionen wie bei der Installation unter `/mnt` einhängen, dann:

```
# arch-chroot /mnt
# cat /etc/orchard-start/aktiv
# cat /etc/orchard-start/sicherung-<Zeit>/dateien
```

`aktiv` nennt die Sicherung vom Stand vor Orchard. In `dateien` steht pro Zeile `Name|Ziel|1`: Die Datei `Name` gehört nach `Ziel`. Steht am Ende `0`, gab es das Ziel vorher nicht und du kannst es löschen. Für GRUB also:

```
# cp /etc/orchard-start/sicherung-<Zeit>/grub.cfg /boot/grub/grub.cfg
# cp /etc/orchard-start/sicherung-<Zeit>/default-grub /etc/default/grub
```

## Neu starten in ein anderes System

Die Ausschalten-Fläche zeigt andere Systeme, wenn der Bootloader das direkte Starten unterstützt (systemd-boot). Bei GRUB und Limine steht dort nur, dass es ein weiteres System gibt; ausgewählt wird es beim Start. Die Firmware-Einstellungen (BIOS) erreichst du darüber auf den meisten UEFI-Geräten.

## Bild oder Farben ändern

Das Aussehen liegt in `start/grub/`. Die Flächen zeichnet `python3 start/grub/formen.py` neu. Die Schrift entsteht beim Einrichten auf deinem Gerät aus Inter.
