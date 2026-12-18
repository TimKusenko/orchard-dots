# Acer: Arch Linux + Caelestia installieren

Diese Checkliste führt dich Schritt für Schritt durch die Neuinstallation des Acer (Intel i3, 4 Kerne, 8 GB RAM). Am Ende läuft Arch Linux mit dem Original-Caelestia, und dein Mac kann per Live-Sync Dateien auf den Acer schicken.

**So benutzt du sie:** Hake jeden Schritt ab (`- [x]`), erst wenn die Zeile „So prüfst du, ob es geklappt hat" stimmt. Wenn eine Prüfung nicht stimmt, geh nicht weiter, sondern schick Claude die Ausgabe.

**Schreibweise:** Zeilen mit `#` am Anfang laufen als root (im Installer), Zeilen mit `$` als dein normaler Nutzer. Das `#` bzw. `$` tippst du nicht mit.

**Wichtig vorab:** Die Installation löscht alles auf dem gewählten Laufwerk. Für den Ablauf brauchst du Internet am Acer (WLAN oder Kabel). Vor jedem Schritt, der Netz braucht, steht deshalb eine Netz-Prüfung.

---

## 1. Vorbereitung (am Mac)

- [ ] Alle Daten vom Acer sind gesichert (Fotos, Dokumente, Passwörter).
- [ ] Aktuelles Arch-ISO von <https://archlinux.org/download/> geladen.
- [ ] ISO auf einen USB-Stick geschrieben (Achtung: der Stick wird gelöscht). Zwei Wege:
  - **Ventoy:** Ventoy auf den Stick installieren und die ISO-Datei einfach auf den Stick kopieren.
  - **`dd`:** Die ISO liegt meist im Ordner Downloads, der Dateiname enthält das Datum (`archlinux-YYYY.MM.DD-x86_64.iso`). Den Stick findest du so sicher: Stick **abziehen**, `diskutil list` tippen, Stick **einstecken**, `diskutil list` nochmal tippen. Der Eintrag, der neu dazukommt (z. B. `/dev/disk4`), ist der Stick. Prüfe zusätzlich **Größe und Name** (z. B. „16 GB, Name deines Sticks"). `external, physical` allein reicht nicht, denn auch externe SSDs und Backup-Platten sehen so aus. **Achtung:** `dd` überschreibt die gewählte Platte ohne Rückfrage, alles darauf ist danach unwiederbringlich weg. Dann:
    ```
    $ cd ~/Downloads
    $ diskutil unmountDisk /dev/disk4
    $ sudo dd if=archlinux-YYYY.MM.DD-x86_64.iso of=/dev/rdisk4 bs=4m status=progress
    ```
    Ersetze `YYYY.MM.DD` durch das echte Datum aus dem Dateinamen und `disk4` durch die Nummer deines Sticks (mit `r` davor bei `dd`). Prüfe die Nummer dreimal. Die falsche Nummer löscht die falsche Platte. Nach dem Schreiben meldet macOS „Datenträger nicht lesbar": auf **„Ignorieren"** oder **„Auswerfen"** klicken, **niemals** auf „Initialisieren…" (das löscht den Stick). Der Stick ist trotzdem korrekt.
- [ ] Am Acer ins BIOS (je nach Gerät beim Einschalten `F2`, `Entf` oder `F12` drücken): **UEFI-Modus** an, **Secure Boot aus**. Das Arch-ISO startet nicht mit Secure Boot.
  - Bei vielen Acer-Geräten lässt sich Secure Boot erst ausschalten, wenn im BIOS unter „Security" ein **Supervisor-Passwort** gesetzt ist. Setze es, schalte Secure Boot aus (Merke dir das Passwort).
  - Funktioniert `F12` nicht, schalte im BIOS unter „Main" das **F12 Boot Menu** auf „Enabled".
  - Findet der Installer später keine Festplatte/SSD, stelle im BIOS den **SATA-Modus auf AHCI** (statt RST/Optane).
- [ ] Vom USB-Stick booten (Bootmenü meist `F12`), im Menü „Arch Linux install medium" wählen.

**So prüfst du, ob es geklappt hat:** Du siehst eine Eingabezeile mit `root@archiso ~ #`. Dann tippst du:

```
# cat /sys/firmware/efi/fw_platform_size
```

Die Ausgabe ist `64`. Steht dort `32` oder die Datei fehlt, ist der Acer nicht im 64-Bit-UEFI-Modus. Dann zurück ins BIOS.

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
- [ ] **Sprache/Tastatur:** Tastaturlayout deutsch, Region Deutschland, Spiegelserver (Mirrors) aus Deutschland.
- [ ] **Laufwerk:** das interne Laufwerk des Acer wählen, bei der Aufteilung die **automatische Partitionierung** („best-effort"). Als Dateisystem `ext4` (einfach) oder `btrfs`. Die Root-Partition (`/`) muss **mindestens 40 GB** haben. Das ist bei einem normal großen Laufwerk automatisch der Fall. Falls der Installer weniger vorschlägt, lege die Aufteilung selbst fest. Auf die Frage nach einer **separaten /home-Partition** antworte **Nein** (so bleibt alles einfach).
- [ ] **Swap:** die Option **zram** einschalten (komprimierter Arbeitsspeicher statt Swap-Datei, gut für 8 GB RAM).
- [ ] **Bootloader:** `systemd-boot`.
- [ ] **Kernel:** **beide** auswählen: `linux` **und** `linux-lts`. Beide erscheinen später im Startmenü. Der LTS-Kernel ist dein Notausgang, falls ein Update den normalen Kernel kaputt macht.
- [ ] **Hostname:** z. B. `acer`.
- [ ] **Root-Passwort:** setzen und merken (ein leeres Root-Passwort sperrt das Root-Konto, dann gehst du nur mit `sudo`).
- [ ] **Nutzerkonto:** deinen Nutzernamen anlegen und **als Administrator (sudo)** markieren.
- [ ] **Profil:** „Minimal" (Typ: Minimal). Keinen Desktop und keinen Display-Manager wählen, das macht Caelestia später.
- [ ] **Audio:** `pipewire`.
- [ ] **Netzwerk:** `NetworkManager`. Die Option heißt in der Regel „Use NetworkManager" und gilt auch fürs WLAN.
- [ ] **Zusätzliche Pakete** („Write additional packages to install"), mit Leerzeichen getrennt:
  ```
  git base-devel openssh rsync jq
  ```
- [ ] **Zeitzone:** `Europe/Berlin`.
- [ ] Alles bis zum Ende bestätigen („Install"). Am Ende erscheint grüner Text, dass du neu starten kannst. Dann Stick abziehen und:
  ```
  # reboot
  ```

**So prüfst du, ob es geklappt hat:** Nach dem Neustart erscheint das systemd-boot-Menü (zwei Einträge: `Arch Linux (linux)` und `Arch Linux (linux-lts)`), dann eine Anmeldezeile `acer login:`. Mit deinem Nutzernamen und Passwort kommst du hinein.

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

**So prüfst du, ob es geklappt hat:** Im LTS-Kernel steht in der `uname -r`-Ausgabe `lts` (z. B. `6.12.10-1-lts`), im normalen Kernel nicht (z. B. `6.14.2-arch1-1`). Außerdem zeigt `$ free -h` bei „Swap" etwa 4 Gi: das ist zram (bei 8 GB RAM die Hälfte, höchstens 4 GiB).

---

## 5. AUR-Helfer `yay` installieren

Das AUR ist die Nutzer-Paketsammlung von Arch. `yay` holt Pakete von dort. Es wird als **normaler Nutzer** gebaut, **nie** mit `sudo` davor (nur `makepkg` fragt selbst nach deinem Passwort).

**Netz-Prüfung vorab:** `$ ping -c 3 archlinux.org`.

- [ ] Befehle (aus der yay-Anleitung):
  ```
  $ sudo pacman -S --needed git base-devel
  $ git clone https://aur.archlinux.org/yay.git
  $ cd yay
  $ makepkg -si
  $ cd ..
  ```
  Das Bauen dauert auf dem i3 ein paar Minuten. Bei Rückfragen mit `Enter` bestätigen.

**So prüfst du, ob es geklappt hat:**

```
$ yay --version
```

Es erscheint eine Zeile wie `yay v…` (mit deiner Versionsnummer).

---

## 6. Caelestia installieren

Caelestia ist die Desktop-Umgebung (Hyprland + Quickshell). Die Anleitung von Caelestia: erst die CLI aus dem AUR installieren, dann `caelestia install`.

**Einfachster Weg – ein Befehl für Caelestia und Orchard zusammen:**

```
$ bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
```

**Der Ein-Befehl funktioniert erst, wenn das Repo öffentlich ist. Solange es privat ist:** erst bei GitHub anmelden, dann Orchard mit `gh` holen und starten:

```
$ sudo pacman -S --needed github-cli
$ gh auth login
$ gh repo clone TimKusenko/orchard-dots ~/.local/share/orchard-dots && bash ~/.local/share/orchard-dots/install.sh
```

(`sudo pacman -S --needed github-cli` installiert `gh`; ist es schon da, passiert nichts. `gh auth login` fragt ein paar Dinge ab, die Standardantworten passen.)

Der Befehl zeigt erst, was er tun wird, und fragt „Fortfahren? [j/N]“. Mit `j` installiert er die fehlenden Pakete, `caelestia-cli` und `caelestia-shell` per `yay` und startet `caelestia install` (siehe unten). Danach verteilt er Orchard und lädt die Hintergrundbilder. Vorhandene Dateien sichert er nach `~/.local/share/orchard-dots-backup/`. Rückweg: `bash ~/.local/share/orchard-dots/uninstall.sh`.

Nur schauen, ohne etwas zu ändern (Probelauf):

```
$ bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)" install.sh --dry-run
```

Das `install.sh` vor `--dry-run` gehört dazu: Bei `bash -c "…"` ist das erste Wort danach nur der Name des Skripts, erst danach kommen die Optionen. Ohne `install.sh` würde `--dry-run` verschluckt. Genauso ohne Hintergrundbilder: `… install.sh --ohne-bilder`. Im privaten Fall hängst du die Option direkt an: `bash ~/.local/share/orchard-dots/install.sh --dry-run`.

Die Prüfungen unten gelten genauso. Wer lieber Schritt für Schritt vorgeht, macht es von Hand:

**Netz-Prüfung vorab:** `$ ping -c 3 archlinux.org`. Der Schritt lädt viele Pakete und braucht sicher Netz. Plane viel Zeit ein und **sei geduldig**: `quickshell-git` wird gebaut und das dauert auf dem i3 lange (ein bis zwei Stunden sind möglich). Das ist normal, der Bildschirm sieht dabei oft lange gleich aus.

- [ ] CLI installieren:
  ```
  $ yay -S caelestia-cli
  ```
- [ ] Caelestia einrichten:
  ```
  $ caelestia install
  ```
  Die Installation bringt **Hyprland**, **Quickshell** und `caelestia-shell` mit. Du musst sie nicht einzeln installieren. Bei Rückfragen („Back up the config directory?", optionale Komponenten) ist die **Standardantwort** richtig (Enter). Warnungen zu `hyprctl reload` oder `caelestia shell`, weil du in der TTY und nicht im Desktop bist, sind **harmlos**.

**So prüfst du, ob es geklappt hat:**

```
$ pacman -Q caelestia-shell
```

Erwartet: `caelestia-shell 2.6.0-…`. **Bei einer anderen Version:** nicht selbst etwas ändern. Du meldest Claude die genaue Ausgabe, und Claude passt den Fork an diese Version an.

Außerdem existieren jetzt die Ordner `~/.config/hypr/` und `~/.config/caelestia/`:

```
$ ls ~/.config/hypr ~/.config/caelestia
```

Danach Orchard mit dem Befehl aus der README installieren.

**Wichtig:** Dateien in `~/.config/hypr/` fasst du **nie** an. Änderungen an `hypr-vars.lua` und `hypr-user.lua` gehören ins Repo nach `overlay/caelestia/`, denn Sync und Installer überschreiben diese Dateien in `~/.config/caelestia/`. `shell.json` (die Einstellungs-App von Caelestia schreibt hinein) und `orchard.json` gehören dir: Sync und Installer legen sie nur an, wenn sie fehlen, und überschreiben sie nie.

---

## 7. Anmeldebildschirm: `greetd` + `tuigreet`

Caelestia bringt keinen Anmeldebildschirm mit. Die Caelestia-Anleitung empfiehlt `greetd` mit `tuigreet`. Beides kommt aus den offiziellen Arch-Paketen.

**Netz-Prüfung vorab:** `$ ping -c 3 archlinux.org`.

- [ ] **Erst testen, dann aktivieren.** Starte den Desktop einmal ohne Anmeldebildschirm aus der TTY (Textanmeldung):
  ```
  $ start-hyprland
  ```
  Du solltest den Caelestia-Desktop sehen. Zurück zur TTY kommst du mit `Strg+Alt+Entf` (öffnet das Sitzungsmenü, dort Abmelden/Logout wählen). `Strg+Alt+F3` wechselt außerdem jederzeit in eine Text-Konsole. Klappt es nicht, probiere `$ Hyprland` und melde Claude die Fehlermeldung. Gehe erst weiter, wenn der Desktop erscheint.
- [ ] Installieren:
  ```
  $ sudo pacman -S greetd greetd-tuigreet
  ```
- [ ] Konfiguration öffnen:
  ```
  $ sudo nano /etc/greetd/config.toml
  ```
  Im Abschnitt `[default_session]` ersetzt du die Zeile `command = …` durch die folgende. Die Zeile `user = "greeter"` bleibt stehen. Der Abschnitt sieht dann so aus (nimm `Hyprland` statt `start-hyprland`, falls nur das im Test klappte):
  ```
  [default_session]
  command = "tuigreet --time --remember --cmd start-hyprland"
  user = "greeter"
  ```
  Speichern in `nano`: `Strg+O`, `Enter`, dann `Strg+X`.
- [ ] Anmeldebildschirm beim Start aktivieren:
  ```
  $ sudo systemctl enable greetd.service
  ```
- [ ] Neu starten: `$ reboot`.

**So prüfst du, ob es geklappt hat:** Nach dem Boot erscheint der `tuigreet`-Bildschirm mit Nutzernamen-Abfrage. Nach der Anmeldung startet der Caelestia-Desktop mit Leiste und Hintergrundbild.

Kommt nur ein schwarzer Bildschirm oder der Anmeldebildschirm sofort wieder: Notfall, Schritt 10 (Weg zurück zur Textanmeldung).

---

## 8. SSH für den Live-Sync einrichten

Damit dein Mac Dateien direkt auf den Acer schicken kann (`dev/sync.sh`).

**Netz-Prüfung vorab:** Mac und Acer müssen **im selben WLAN/Netz** sein.

**Auf dem Acer:**

- [ ] SSH-Dienst starten und dauerhaft aktivieren:
  ```
  $ sudo systemctl enable --now sshd
  ```
- [ ] IP-Adresse herausfinden:
  ```
  $ ip -4 a
  ```
  Suche beim WLAN-Gerät (meist `wlan0` oder `wlp…`) die Zeile `inet 192.168.x.x/24`. Die Zahlen vor dem `/24` sind die IP.

**Auf dem Mac:**

- [ ] Schlüssel hinterlegen (falls du noch keinen hast, vorher `$ ssh-keygen -t ed25519`). Ersetze Nutzer und IP:
  ```
  $ ssh-copy-id DEIN-NUTZER@192.168.x.x
  ```
  Beim allerersten Mal fragt SSH hier, ob du dem Rechner traust: `yes` tippen. Dann das Passwort des Acer-Nutzers.
- [ ] In `~/.ssh/config` (Datei anlegen, falls sie fehlt) diesen Block ergänzen:
  ```
  Host acer
    HostName 192.168.x.x
    User DEIN-NUTZER
  ```
  Eine feste IP erreichst du über die Router-Einstellungen („DHCP-Reservierung"). Sonst ändert sie sich gelegentlich, und du trägst die neue IP ein.

**So prüfst du, ob es geklappt hat:** Auf dem Mac:

```
$ ssh acer true && echo OK
```

Es erscheint `OK` ohne Passwort-Abfrage.

---

## 9. Rückmeldung an Claude

- [ ] Auf dem Acer in einem Terminal (in Caelestia öffnest du es mit der Terminal-Taste, Standard `Super + T`; sonst über den Launcher mit `Super`) diese Ausgaben holen:
  ```
  $ pacman -Q hyprland quickshell-git caelestia-shell caelestia-cli
  $ uname -r
  $ free -h
  ```
- [ ] Ein **Foto oder Screenshot** des Desktops dazu.
- [ ] Alles an Claude schicken.

**So prüfst du, ob es geklappt hat:** Die Ausgabe zeigt vier Pakete (`quickshell-git` ist das Quickshell, das Caelestia braucht) mit Versionen. Erwartet sind `hyprland 0.57.x` und `caelestia-shell 2.6.0`. `caelestia-cli` steht aktuell bei `1.1.4`. Weicht etwas ab, meldest du es einfach mit, Claude kümmert sich darum.

---

## 10. Notfall

- **Der normale Kernel startet nicht:** Im Boot-Menü den Eintrag mit `linux-lts` wählen (beim Start Leertaste oder Pfeiltasten drücken, falls das Menü nicht erscheint).
- **Schwarzer Bildschirm oder Desktop startet nicht:** Mit `Strg+Alt+F3` in eine Text-Konsole (TTY) wechseln, dort anmelden. Zurück zum Desktop mit `Strg+Alt+F1` (oder `F2`).
- **Hyprland zeigt einen Fehler an:** Öffne in Caelestia ein Terminal (`Super + T`) und tippe `$ hyprctl configerrors`. Aus der TTY (`Strg+Alt+F3`) geht es mit `$ hyprctl -i 0 configerrors`. Alternativ: Lies die **Fehlerleiste oben** im Bild und schick Claude einen Screenshot oder ein Foto.
- **Du hast an `~/.config/caelestia/` etwas geändert und nichts geht mehr:** In der TTY die Datei umbenennen, z. B. `$ mv ~/.config/caelestia/hypr-user.lua ~/.config/caelestia/hypr-user.lua.kaputt`, dann `$ reboot`. Denk daran: `hypr-*.lua` ändert man dauerhaft im Repo unter `overlay/caelestia/` (Sync und Installer überschreiben sie); `shell.json` und `orchard.json` gehören dir und werden nie überschrieben.
- **Kein Netz mehr:** Siehe Schritt 2 (LAN-Kabel oder USB-Tethering), für das installierte System `nmcli` aus Schritt 3.
- **Der Anmeldebildschirm (`greetd`) macht Probleme:** In die TTY wechseln (`Strg+Alt+F3`), anmelden und `$ sudo systemctl disable greetd`, dann `$ reboot`. Danach landest du wieder in der Textanmeldung.
- **Gar nichts geht:** Mach ein Foto der Fehlermeldung und schick es Claude.

---

## Quellen

Alle Befehle stammen aus diesen offiziellen Quellen (abgerufen am 2026-12-17):

- ArchWiki, Installationsanleitung: <https://wiki.archlinux.org/title/Installation_guide> (Boot-Modus-Prüfung, `loadkeys`, `rfkill`, `ping`, Secure Boot)
- ArchWiki, archinstall: <https://wiki.archlinux.org/title/Archinstall> (zusätzliche Pakete, Profile, Root-Passwort)
- ArchWiki, iwd (`iwctl`): <https://wiki.archlinux.org/title/Iwd#iwctl>
- ArchWiki, USB-Stick (macOS `dd`): <https://wiki.archlinux.org/title/USB_flash_installation_medium>
- ArchWiki, zram: <https://wiki.archlinux.org/title/Zram> (Standardgröße: halber RAM, höchstens 4 GiB)
- ArchWiki, greetd: <https://wiki.archlinux.org/title/Greetd> (`command = "tuigreet --cmd …"`)
- Caelestia dots, README: <https://raw.githubusercontent.com/caelestia-dots/caelestia/main/README.md> (`caelestia install`, `greetd` mit `tuigreet`, `~/.config/hypr/` nie ändern)
- Caelestia CLI, README: <https://raw.githubusercontent.com/caelestia-dots/cli/main/README.md> (`caelestia-cli` im AUR)
- yay: <https://github.com/Jguer/yay> (Installation per `makepkg -si`)
- tuigreet: <https://github.com/tuigreet/tuigreet> (Optionen `--time`, `--remember`, `--cmd`, Paket `greetd-tuigreet`)
- Hyprland 0.57.2, hyprctl-Handbuch: <https://raw.githubusercontent.com/hyprwm/Hyprland/v0.57.2/docs/hyprctl.1.rst> (unvollständig; `hyprctl configerrors` existiert trotzdem in 0.57.2, belegt durch `hyprctl/src/Strings.hpp` und `src/ipc/s1/Commands.cpp`)
