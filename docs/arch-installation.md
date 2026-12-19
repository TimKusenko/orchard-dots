# Arch Linux und Orchard von Grund auf installieren

Diese Checkliste führt dich Schritt für Schritt durch eine Neuinstallation auf einem 64-Bit-PC oder -Laptop mit UEFI. Am Ende laufen Arch Linux und Orchard. Läuft bei dir schon Arch, reicht der Befehl aus der [README](../README.de.md).

*This guide is in German. In English, see the [ArchWiki installation guide](https://wiki.archlinux.org/title/Installation_guide) and the [README](../README.md).*

**So benutzt du sie:** Hake jeden Schritt ab (`- [x]`), erst wenn die Zeile „So prüfst du, ob es geklappt hat" stimmt. Wenn eine Prüfung nicht stimmt, geh nicht weiter. Hilfe findest du im ArchWiki (Links unten unter „Quellen“) oder über ein [Issue](https://github.com/TimKusenko/orchard-dots/issues) mit der genauen Ausgabe.

**Schreibweise:** Zeilen mit `#` am Anfang laufen als root (im Installer), Zeilen mit `$` als dein normaler Nutzer. Das `#` bzw. `$` tippst du nicht mit.

**Wichtig vorab:** Die Installation löscht alles auf dem gewählten Laufwerk. Für den Ablauf brauchst du Internet am neuen Rechner (WLAN oder Kabel). Vor jedem Schritt, der Netz braucht, steht deshalb eine Netz-Prüfung.

---

## 1. Vorbereitung (an einem anderen Rechner)

- [ ] Alle Daten vom Zielrechner sind gesichert (Fotos, Dokumente, Passwörter).
- [ ] Aktuelles Arch-ISO von <https://archlinux.org/download/> geladen.
- [ ] ISO auf einen USB-Stick geschrieben (Achtung: der Stick wird gelöscht). Zwei Wege; für Windows und Linux beschreibt das ArchWiki weitere ([USB-Stick](https://wiki.archlinux.org/title/USB_flash_installation_medium)):
  - **Ventoy:** Ventoy auf den Stick installieren und die ISO-Datei einfach auf den Stick kopieren.
  - **`dd` (hier für macOS):** Die ISO liegt meist im Ordner Downloads, der Dateiname enthält das Datum (`archlinux-YYYY.MM.DD-x86_64.iso`). Den Stick findest du so sicher: Stick **abziehen**, `diskutil list` tippen, Stick **einstecken**, `diskutil list` nochmal tippen. Der Eintrag, der neu dazukommt (z. B. `/dev/disk4`), ist der Stick. Prüfe zusätzlich **Größe und Name** (z. B. „16 GB, Name deines Sticks"). `external, physical` allein reicht nicht, denn auch externe SSDs und Backup-Platten sehen so aus. **Achtung:** `dd` überschreibt die gewählte Platte ohne Rückfrage, alles darauf ist danach unwiederbringlich weg. Dann:
    ```
    $ cd ~/Downloads
    $ diskutil unmountDisk /dev/disk4
    $ sudo dd if=archlinux-YYYY.MM.DD-x86_64.iso of=/dev/rdisk4 bs=4m status=progress
    ```
    Ersetze `YYYY.MM.DD` durch das echte Datum aus dem Dateinamen und `disk4` durch die Nummer deines Sticks (mit `r` davor bei `dd`). Prüfe die Nummer dreimal. Die falsche Nummer löscht die falsche Platte. Nach dem Schreiben meldet macOS „Datenträger nicht lesbar": auf **„Ignorieren"** oder **„Auswerfen"** klicken, **niemals** auf „Initialisieren…" (das löscht den Stick). Der Stick ist trotzdem korrekt.
- [ ] Am Zielrechner ins BIOS (je nach Gerät beim Einschalten `F2`, `Entf` oder `F12` drücken): **UEFI-Modus** an, **Secure Boot aus**. Das Arch-ISO startet nicht mit Secure Boot.
  - Manche Geräte haben Eigenheiten. Bei manchen Acer-Laptops zum Beispiel lässt sich Secure Boot erst ausschalten, wenn im BIOS unter „Security" ein **Supervisor-Passwort** gesetzt ist. Setze es, schalte Secure Boot aus (merke dir das Passwort).
  - Funktioniert `F12` nicht, schalte im BIOS unter „Main" das **F12 Boot Menu** auf „Enabled".
  - Findet der Installer später keine Festplatte/SSD, stelle im BIOS den **SATA-Modus auf AHCI** (statt RST/Optane).
- [ ] Vom USB-Stick booten (Bootmenü meist `F12`), im Menü „Arch Linux install medium" wählen.

**So prüfst du, ob es geklappt hat:** Du siehst eine Eingabezeile mit `root@archiso ~ #`. Dann tippst du:

```
# cat /sys/firmware/efi/fw_platform_size
```

Die Ausgabe ist `64`. Steht dort `32` oder die Datei fehlt, ist der Rechner nicht im 64-Bit-UEFI-Modus. Dann zurück ins BIOS.

Falls die Tasten falsch belegt sind (z. B. `z` und `y` vertauscht): `# loadkeys de-latin1`.

---

## 2. Netz im Installer

Alle späteren Schritte brauchen Internet. Erst wenn hier die Prüfung stimmt, geht es weiter.

- [ ] **Per LAN-Kabel:** Kabel einstecken, meist läuft es sofort. Weiter bei „So prüfst du".
- [ ] **Per WLAN mit `iwctl`:**
  ```
  # rfkill list
  # iwctl
  ```
  `rfkill list` zeigt, ob das WLAN blockiert ist (`Soft blocked: yes`). Dann `# rfkill unblock wifi`. Im Programm `iwctl` (Eingabezeile `[iwd]#`) tippst du nacheinander:
  ```
  device list
  station wlan0 scan
  station wlan0 get-networks
  station wlan0 connect "NAME-DEINES-WLANS"
  ```
  Ersetze `wlan0` durch den Namen aus `device list`. Das Passwort wird abgefragt. Mit `Strg+D` verlässt du `iwctl`. Mit der Tab-Taste vervollständigt `iwctl` Namen.
- [ ] **Fallback, wenn kein WLAN-Gerät erscheint** (`device list` ist leer, der WLAN-Treiber fehlt im Installer): Handy per **USB-Kabel** anschließen und am Handy **USB-Tethering** (Internet über USB) einschalten. Das Handy erscheint als Netzwerkkarte, meist ohne weitere Einstellung. Alternativ ein LAN-Kabel oder ein USB-LAN-Adapter.

**So prüfst du, ob es geklappt hat:**

```
# ping -c 3 archlinux.org
```

Du siehst drei Antwortzeilen mit `time=…` und `0% packet loss`. Bei `Name or service not known` hast du kein Netz: Schritt 2 wiederholen oder den Fallback nehmen. Ohne Netz nicht weitermachen.

---

## 3. Arch installieren mit `archinstall`

**Netz-Prüfung vorab:** `# ping -c 3 archlinux.org` muss antworten (siehe Schritt 2).

- [ ] Installer starten:
  ```
  # archinstall
  ```
  Du bedienst ihn mit Pfeiltasten, Enter und Leertaste (auswählen). Die Menünamen können sich je nach Version leicht unterscheiden. Die Empfehlungen unten sagen dir, was du wählst.
- [ ] **Sprache/Tastatur:** Tastaturlayout, Region und Spiegelserver (Mirrors) passend zu deinem Land, z. B. deutsch und Deutschland.
- [ ] **Laufwerk:** das interne Laufwerk wählen, bei der Aufteilung die **automatische Partitionierung** („best-effort"). Als Dateisystem `ext4` (einfach) oder `btrfs`. Die Root-Partition (`/`) muss **mindestens 40 GB** haben. Das ist bei einem normal großen Laufwerk automatisch der Fall. Falls der Installer weniger vorschlägt, lege die Aufteilung selbst fest. Auf die Frage nach einer **separaten /home-Partition** antworte **Nein** (so bleibt alles einfach).
- [ ] **Swap:** die Option **zram** einschalten (komprimierter Arbeitsspeicher statt Swap-Datei, gut bei wenig Arbeitsspeicher, z. B. 8 GB).
- [ ] **Bootloader:** `systemd-boot`.
- [ ] **Kernel:** **beide** auswählen: `linux` **und** `linux-lts`. Beide erscheinen später im Startmenü. Der LTS-Kernel ist dein Notausgang, falls ein Update den normalen Kernel kaputt macht.
- [ ] **Hostname:** z. B. `mein-pc`.
- [ ] **Root-Passwort:** setzen und merken (ein leeres Root-Passwort sperrt das Root-Konto, dann gehst du nur mit `sudo`).
- [ ] **Nutzerkonto:** deinen Nutzernamen anlegen und **als Administrator (sudo)** markieren.
- [ ] **Profil:** „Minimal" (Typ: Minimal). Keinen Desktop und keinen Display-Manager wählen, das macht Orchard später.
- [ ] **Audio:** `pipewire`.
- [ ] **Netzwerk:** `NetworkManager`. Die Option heißt in der Regel „Use NetworkManager" und gilt auch fürs WLAN.
- [ ] **Zusätzliche Pakete** („Write additional packages to install"), mit Leerzeichen getrennt:
  ```
  git base-devel openssh rsync jq
  ```
- [ ] **Zeitzone:** deine Zeitzone, z. B. `Europe/Berlin`.
- [ ] Alles bis zum Ende bestätigen („Install"). Am Ende erscheint grüner Text, dass du neu starten kannst. Dann Stick abziehen und:
  ```
  # reboot
  ```

**So prüfst du, ob es geklappt hat:** Nach dem Neustart erscheint das systemd-boot-Menü (zwei Einträge: `Arch Linux (linux)` und `Arch Linux (linux-lts)`), dann eine Anmeldezeile `mein-pc login:`. Mit deinem Nutzernamen und Passwort kommst du hinein.

**WLAN auf dem installierten System (immer erledigen):** Die WLAN-Verbindung aus dem Installer wird mit „NetworkManager" **nicht** übernommen. Verbinde dich nach dem ersten Start neu (bei LAN-Kabel entfällt das):

```
$ nmcli device wifi connect "NAME-DEINES-WLANS" password "DEIN-PASSWORT"
```

Statt `password …` kannst du auch `--ask` schreiben, dann wird das Passwort abgefragt. Zeigt `nmcli device wifi list` nichts an, ist das WLAN aus: `$ nmcli radio wifi on`.

**So prüfst du das:** `$ ping -c 3 archlinux.org` antwortet. Ohne Netz geht es nicht weiter. Gleicher Fallback wie in Schritt 2 (USB-Tethering oder LAN).

---

## 4. Erster Start: LTS-Kernel testen

Der LTS-Kernel muss einmal nachweislich laufen, **bevor** du darauf angewiesen bist.

- [ ] Neu starten (`$ reboot`). Im systemd-boot-Menü den Eintrag mit `linux-lts` wählen. Erscheint das Menü nicht, beim Start mehrmals die **Leertaste** drücken.
- [ ] Anmelden und prüfen:
  ```
  $ uname -r
  ```
- [ ] Wieder neu starten und diesmal den normalen Eintrag (`linux`) wählen (meist der erste, Standard).

**So prüfst du, ob es geklappt hat:** Im LTS-Kernel steht in der `uname -r`-Ausgabe `lts` (z. B. `6.12.10-1-lts`), im normalen Kernel nicht (z. B. `6.14.2-arch1-1`). Außerdem zeigt `$ free -h` bei „Swap" einen Wert größer als 0: das ist zram (die Hälfte des Arbeitsspeichers, höchstens 4 GiB).

---

## 5. Orchard installieren

- [ ] Als normaler Nutzer anmelden, Netz prüfen (`$ ping -c 3 archlinux.org`) und starten:
  ```
  $ bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
  ```
- [ ] Der Befehl zeigt zuerst, was er tun wird, und fragt „Loslegen?“. Mit `j` geht es los. Alles kommt als fertiges Paket aus den Arch-Repos, es wird nichts selbst gebaut.
- [ ] Am Ende „Jetzt neu starten?“ mit `j` beantworten.

Nur schauen, ohne etwas zu ändern: dieselbe Zeile mit ` install.sh --dry-run` am Ende.

**So prüfst du, ob es geklappt hat:** Nach dem Neustart kommt der Login-Bildschirm, danach der Desktop mit Leiste, Dock und Hintergrundbild. Im Terminal (`Super + Enter`) zeigt `$ orchard-pruefen` lauter Haken. Genauer prüfst du mit [testing.md](testing.md).

---

## 6. Notfall

- **Der normale Kernel startet nicht:** Im Boot-Menü den Eintrag mit `linux-lts` wählen (beim Start Leertaste oder Pfeiltasten drücken, falls das Menü nicht erscheint).
- **Schwarzer Bildschirm oder Desktop startet nicht:** Mit `Strg+Alt+F3` in eine Text-Konsole (TTY) wechseln, dort anmelden. Zurück zum Desktop mit `Strg+Alt+F1` (oder `F2`).
- **Hyprland zeigt einen Fehler an:** `Strg+Alt+T` öffnet auch ohne Oberfläche ein Terminal. Dort `$ hyprctl configerrors` tippen, aus der TTY `$ hyprctl -i 0 configerrors`.
- **Du hast etwas geändert und nichts geht mehr:** In der TTY die eigene Datei umbenennen, z. B. `$ mv ~/.config/orchard ~/.config/orchard.kaputt`, dann `$ reboot`. Den Stand vor Orchard holt `$ bash ~/.local/share/orchard-dots-backup/uninstall.sh` zurück.
- **Kein Netz mehr:** Siehe Schritt 2 (LAN-Kabel oder USB-Tethering), für das installierte System `nmcli` aus Schritt 3.
- **Der Login-Bildschirm macht Probleme:** In der TTY `$ sudo touch /etc/orchard-login/text` tippen, dann `$ reboot`. Danach kommt der einfache Text-Login.
- **Gar nichts geht:** Mach ein Foto der Fehlermeldung und öffne ein [Issue](https://github.com/TimKusenko/orchard-dots/issues).

---

## Quellen

Die Befehle für Arch stammen aus diesen offiziellen Quellen (abgerufen am 2026-12-17):

- ArchWiki, Installationsanleitung: <https://wiki.archlinux.org/title/Installation_guide> (Boot-Modus-Prüfung, `loadkeys`, `rfkill`, `ping`, Secure Boot)
- ArchWiki, archinstall: <https://wiki.archlinux.org/title/Archinstall> (zusätzliche Pakete, Profile, Root-Passwort)
- ArchWiki, iwd (`iwctl`): <https://wiki.archlinux.org/title/Iwd#iwctl>
- ArchWiki, USB-Stick (macOS `dd`): <https://wiki.archlinux.org/title/USB_flash_installation_medium>
- ArchWiki, zram: <https://wiki.archlinux.org/title/Zram> (Standardgröße: halber RAM, höchstens 4 GiB)
- ArchWiki, greetd: <https://wiki.archlinux.org/title/Greetd> (`command = "tuigreet --cmd …"`)
- tuigreet: <https://github.com/tuigreet/tuigreet> (Optionen `--time`, `--remember`, `--cmd`, Paket `greetd-tuigreet`)
- Hyprland 0.57.2, hyprctl-Handbuch: <https://raw.githubusercontent.com/hyprwm/Hyprland/v0.57.2/docs/hyprctl.1.rst> (unvollständig; `hyprctl configerrors` existiert trotzdem in 0.57.2, belegt durch `hyprctl/src/Strings.hpp` und `src/ipc/s1/Commands.cpp`)
