# Orchard

[English](README.md)

Orchard ist eine Desktop-Einrichtung (Dotfiles) für Arch Linux mit [Hyprland](https://hypr.land). Es baut auf der [Caelestia-Shell](https://github.com/caelestia-dots/shell) auf und ergänzt einen ruhigen, an macOS angelehnten Stil, eine Menüleiste, ein Dock, Desktop-Symbole, eine Programm-Auswahl und Skripte zum Sichern und Zurücksetzen.

## Stand

**Frühes Stadium.** Bisher ist Orchard nur mit automatischen Tests auf macOS geprüft, nicht auf einem echten Arch-Rechner. Rechne mit Ecken und Kanten und probiere es auf einem Gerät aus, das du notfalls neu einrichten kannst.

Bekannte Grenzen:

- Das Apple-Farbschema nutzt als Schema-Namen einen absoluten Pfad. Das ist bei der Caelestia-CLI nicht dokumentiert, eine spätere Version könnte es also kaputt machen.
- Nach einer Installation aus der Text-Konsole bekommen die Fensterrahmen die neuen Farben erst, wenn du im Desktop einmal `~/.local/bin/orchard-style apple` ausführst.
- Das Deinstallieren stellt Dateien, die die Caelestia-CLI selbst erzeugt (etwa Farben für GTK, Qt und Terminals), nicht Byte für Byte wieder her.
- Menüleiste, Dock, Karussell und der Wechsel zu Serpantinum sind bisher nur mit Attrappen ausprobiert, nie in einem laufenden Hyprland.
- Screenshots gibt es noch nicht.

## Funktionen

- **Caelestia als Grundlage:** ein Fork der Caelestia-Shell v2.6.0 mit Leiste, Launcher, Dashboard und Einstellungen.
- **Apple-Stil:** Schrift Inter, runde Ecken, Glas, Animationen ohne Überschwingen, helle und dunkle Farben, drei Leistungsstufen.
- **Menüleiste und Dock:** oben eine Leiste mit Menü, Fenstertitel, Arbeitsflächen, Programmsymbolen und Uhr, unten ein Dock mit Vergrößerung.
- **Bilder-Karussell:** Hintergrundbilder im Vollbild durchblättern, mit Übergängen nach dem Vorbild von Serpantinum.
- **Serpantinum auf Wunsch:** `orchard-shell` wechselt zur originalen Serpantinum-Oberfläche und zurück.
- **Einstellungsseite:** „Orchard“ im Einstellungsfenster, für Leiste, Dock, Übergänge und Symbole.
- **Desktop-Symbole:** der Inhalt von `~/Desktop` auf dem Hintergrundbild.
- **Programm-Auswahl:** aus 19 Programmen wählen und alle auf einmal installieren.
- **Hintergrundbilder:** lädt die Serpantinum-Sammlung und prüft ihre Prüfsumme.
- **Rückweg:** eine Vollsicherung von `~/.config` vor jeder Installation und ein Skript zum Zurücksetzen, das auch in der Text-Konsole läuft.
- **Deutsch und Englisch:** Die Skripte richten sich nach der Systemsprache. `ORCHARD_LANG=de` oder `ORCHARD_LANG=en` legt sie fest. Kommentare im Code und manche Dateinamen sind deutsch.

## Voraussetzungen

- Ein laufendes Arch Linux. Du fängst bei null an? Siehe [Arch von Grund auf installieren](docs/arch-installation.md).
- Ein normaler Benutzer mit `sudo`. Als root starten die Skripte nicht.
- `git` und `curl`: `sudo pacman -S --needed git curl`
- [`yay`](https://github.com/Jguer/yay), falls Caelestia noch nicht installiert ist. Der Installer sagt dir, wie du es einrichtest.
- Eine Internetverbindung. Die Hintergrundbilder brauchen etwa 190 MB Download und zum Entpacken noch mehr freien Platz.

## Installation

Im Terminal als normaler Benutzer ausführen:

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
```

Wenn du den Code erst ansehen willst: klonen, Probelauf machen, dann installieren:

```
git clone https://github.com/TimKusenko/orchard-dots.git ~/.local/share/orchard-dots
bash ~/.local/share/orchard-dots/install.sh --dry-run
bash ~/.local/share/orchard-dots/install.sh
```

Danach abmelden und neu anmelden. Lief die Installation in der Text-Konsole, führe im Desktop einmal `~/.local/bin/orchard-style apple` aus.

### Was der Installer tut

1. Er zeigt, welche Pakete und Dateien betroffen sind, und fragt `Fortfahren? [j/N]`.
2. Er sichert `~/.config` und deine Shell-Startdateien (`~/.bashrc`, `~/.bash_profile`, `~/.profile`, `~/.zshrc`) als Archiv in `~/.local/share/orchard-dots-backup/`.
3. Er installiert fehlende Pakete: `openssh`, `rsync`, `jq` und `inter-font` mit `sudo pacman`, `caelestia-cli` und `caelestia-shell` mit `yay`.
4. Er startet `caelestia install`, falls Caelestia noch nicht eingerichtet ist oder der letzte Versuch abgebrochen wurde. Das installiert auch Firefox und passt sein Aussehen an.
5. Er kopiert Shell, Einstellungen und Werkzeuge nach `~/.config/quickshell/caelestia/`, `~/.config/caelestia/` und `~/.local/bin/`. Dateien, die er ersetzt, sichert er vorher noch einmal einzeln.
6. Er wendet beim ersten Mal den Stil `apple` an.
7. Er bietet die Programm-Auswahl an. Enter heißt: keine Programme.
8. Er lädt die Hintergrundbilder nach `~/Pictures/Wallpapers/serpantinum`.

Zu den Sicherungen:

- Die erste (`komplett-ursprung-<Zeitpunkt>.tar.gz`) enthält den Stand vor Orchard und wird nie gelöscht. Von den späteren (`komplett-<Zeitpunkt>.tar.gz`) bleiben die drei neuesten.
- Profile von Chromium, Google Chrome, Brave und Firefox in `~/.config` sowie Cache-Ordner fehlen darin, weil sie groß sind. Neuere Firefox-Versionen legen neue Profile in `~/.config/mozilla` an. Beim Zurücksetzen bleiben deine aktuellen Browserprofile erhalten. Enthält eine ältere Sicherung doch eines, kommt es zurück, und das Skript nennt den Ort deines aktuellen.
- `caelestia install` ersetzt `user.js` und `chrome/userChrome.css` in deinen Firefox-Profilen. Der Installer kopiert deine vorher nach `firefox-<Zeitpunkt>/` im Sicherungsordner. Beim Zurücksetzen kommen sie nicht von selbst zurück; kopiere sie von Hand.
- `caelestia install` legt außerdem eine eigene Kopie von `~/.config` in `~/.config.bak` an. Orchard entfernt sie nicht. Sie kann groß sein und Browserprofile enthalten.
- Ist `~/.config` ein Link, bricht der Installer ab. Von verlinkten Ordnern darin wird nur der Link gesichert; der Installer zählt sie auf.
- Die Sicherungen können Privates aus deinen Einstellungen enthalten. Nur dein Benutzer kann den Sicherungsordner lesen. Gib den Inhalt nicht weiter.

### Optionen

| Option | Bedeutung |
|--------|-----------|
| `--dry-run` | nur anzeigen, was passieren würde |
| `--ja` | nicht nachfragen; installiert Programme dann nur zusammen mit `--apps` |
| `--ohne-bilder` | Hintergrundbilder überspringen |
| `--apps firefox,chrome` | diese Programme ohne Menü installieren; bricht vor jeder Änderung ab, wenn ein Name unbekannt ist |
| `--keine-apps` | keine Programme anbieten |
| `--stil apple` | den Stil anwenden, auch wenn er schon aktiv ist oder abgewählt wurde |
| `--kein-stil` | Aussehen nicht ändern |
| `--help` | Hilfe anzeigen |

Englische Namen gibt es auch: `--yes`, `--no-wallpapers`, `--no-apps`, `--style` und `--no-style`.

Beim Ein-Befehl stehen Optionen hinter dem zusätzlichen Wort `install.sh`. Ohne dieses Wort würde bash die erste Option verschlucken:

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)" install.sh --dry-run
```

Auch dieser Probelauf lädt Orchard selbst nach `~/.local/share/orchard-dots` (oder aktualisiert es dort). Sonst ändert sich nichts.

## Apple-Stil

`orchard-style` ändert nur Einstellungen und Farben, keinen Code.

```
~/.local/bin/orchard-style apple                      # hell oder dunkel bleibt, wie eingestellt
~/.local/bin/orchard-style apple --hell               # oder --dunkel
~/.local/bin/orchard-style apple --leistung sparsam   # oder normal, schoen
~/.local/bin/orchard-style standard                   # zurück auf den Stand vor dem Stil
~/.local/bin/orchard-style --liste                    # vorhandene Stile und der aktive
```

| Stufe | Glas und Weichzeichner | Schatten | Animationen |
|-------|------------------------|----------|-------------|
| `sparsam` | aus | aus | halbe Dauer |
| `normal` (Standard) | Glas, kleiner Weichzeichner (2 Durchgänge) | klein | 0,8-fache Dauer |
| `schoen` | durchsichtiger, 3 Durchgänge | groß | 0,8-fache Dauer |

Nimm `sparsam` auf älteren Rechnern oder wenn Animationen ruckeln.

- In `shell.json` und `shell-tokens.json` setzt der Stil nur seine eigenen Schlüssel. Änderst du einen davon selbst, gilt dein Wert bis zum nächsten `orchard-style apple`.
- `hypr-vars.lua` wird nur ersetzt, wenn nichts Eigenes darin steht. Sonst sagt dir das Skript, was du von Hand ändern musst.
- `standard` stellt diese Dateien genau so wieder her, wie sie waren. Was du seitdem geändert hast, liegt danach in `~/.local/share/orchard-dots-backup/stil-<Zeitpunkt>/`.
- Ein neues Hintergrundbild ändert die Apple-Farben nicht. Farben passend zum Bild: `caelestia scheme set -n dynamic`.
- Andere Farbschemata kannst du im Launcher wählen. `apple` steht dort nicht in der Liste; zurück geht es mit `orchard-style apple`.

## Menüleiste, Dock und Einstellungen

- **Menüleiste:** Das Frucht-Symbol links öffnet ein Menü mit Einstellungen, allen Programmen, Hintergrundbild, Sperren und Abmelden. Die Symbole rechts öffnen Caelestias Bereiche. Scrollen auf dem Lautsprecher ändert die Lautstärke.
- **Dock:** Ein Klick startet das Programm oder holt sein Fenster nach vorne. Ein Rechtsklick heftet es an oder löst es und schließt Fenster. Nicht installierte Programme erscheinen nicht.
- **Einstellungen:** im Menü „Systemeinstellungen …“ wählen, dann die Seite „Orchard“. Änderungen gelten sofort und stehen in `~/.config/caelestia/orchard.json`.

```json
{
  "desktopIcons": {"enabled": true, "path": "~/Desktop", "iconSize": 56, "showHidden": false},
  "topBar": {"enabled": true, "height": 30, "showTitle": true, "showWorkspaces": true, "showTray": true, "showSeconds": false},
  "dock": {"enabled": true, "iconSize": 44, "magnification": true, "autoHide": false, "showRunning": true, "pinned": ["thunar", "firefox", "google-chrome", "chromium", "foot"]},
  "wallpaper": {"transition": "circle", "duration": 900}
}
```

Das sind die Standardwerte, sie gelten auch für fehlende Schlüssel. `transition` kann `caelestia`, `random`, `fade`, `split`, `circle`, `wipe`, `paint`, `wave`, `blinds`, `clock`, `hexagon` oder `ink` sein.

Der Apple-Stil blendet Caelestias Leiste links aus, weil die Menüleiste sie ersetzt. Siehst du nach einem Update noch beide, schalte sie auf der Einstellungsseite aus („Caelestias Leiste links“).

## Serpantinum

```
~/.local/bin/orchard-shell serpantinum   # zu Serpantinum wechseln
~/.local/bin/orchard-shell caelestia     # zurück zu Orchard
~/.local/bin/orchard-shell status
~/.local/bin/orchard-shell entfernen     # den Download löschen
```

Damit läuft das originale [Serpantinum](https://github.com/ilyamiro/serpantinum) v2.7.4 mit eigener Leiste, Dock, Launcher, Widgets, Sperrbildschirm, Einstellungen und Tasten **anstelle von** Caelestia. Es läuft immer nur eine der beiden Oberflächen, das spart Speicher. Derselbe Punkt steht auch im Menü der Menüleiste.

- Beim ersten Mal fragt es nach und lädt dann rund 100 MB (rund 280 MB auf der Platte) und fehlende Pakete aus den Arch-Quellen. Die Version ist fest, ihre Prüfsummen werden geprüft. Serpantinums eigenes Installations- und Update-Programm läuft nie. Nötig ist ein x86_64-Rechner.
- **Zurück zu Orchard: Super+Strg+Alt+O.** Aus der Text-Konsole geht auch `orchard-shell caelestia`.
- Die Wahl bleibt nach dem nächsten Anmelden. Startet Serpantinum nicht, kommt von selbst wieder Orchard. Das Protokoll ist `~/.local/state/orchard/serpantinum.log`.
- Als Terminal dient dort `foot`, als Dateimanager `thunar`. Super+H öffnet Serpantinums Einstellungen, Super+D seinen Launcher. Seine Einstellungen liegen in `~/.config/serpantinum/` und werden nie überschrieben.
- `~/.config/hypr/` bleibt unberührt. Serpantinums Tasten gelten nur, bis du zurückwechselst oder Hyprland seine Konfiguration neu lädt. Sind sie weg, noch einmal `orchard-shell serpantinum` ausführen.
- Das Wetter in Serpantinum fragt deinen ungefähren Standort über die IP-Adresse ab.

## Programme

`orchard-apps` zeigt ein Menü mit Browsern, Chat-, Medien-, Büro- und anderen Programmen und installiert deine Auswahl. Pakete aus den Arch-Repos kommen per `sudo pacman`, Pakete aus dem AUR per `yay`.

```
~/.local/bin/orchard-apps                         # Menü
~/.local/bin/orchard-apps --liste                 # alle Programme anzeigen
~/.local/bin/orchard-apps --apps firefox,chrome   # ohne Menü
~/.local/bin/orchard-apps --apps firefox --dry-run
```

Mit `--ja` fragen pacman und yay nicht nach. Die Liste steht in `packages/apps.txt`.

## Hintergrundbilder

`orchard-wallpapers` lädt die Serpantinum-Hintergrundbilder vom neuesten Release von [ilyamiro/shell-wallpapers](https://github.com/ilyamiro/shell-wallpapers), prüft die Prüfsumme und kopiert nur neue Bilder.

```
~/.local/bin/orchard-wallpapers                  # nach ~/Pictures/Wallpapers/serpantinum
~/.local/bin/orchard-wallpapers --ziel ~/Bilder  # anderer Ordner
```

Deine eigenen Bilder bleiben, wie sie sind. Die Sammlung hat keine Lizenz. Deshalb liegt sie nie in diesem Repo, und die Rechte bleiben bei den Urhebern. Ein Bild auswählen: das Karussell im Menü oder Dock öffnen oder im Launcher `>wallpaper` tippen.

Im Karussell blättern die Pfeiltasten oder das Mausrad, Tippen sucht nach dem Namen, Eingabe übernimmt, Esc schließt. Für eine eigene Taste diese Zeile in `~/.config/caelestia/hypr-user.lua` eintragen:

```lua
hl.bind("SUPER + CTRL + W", hl.dsp.global("caelestia:orchardWallpapers"))
```

## Desktop-Symbole

Orchard zeigt den Inhalt von `~/Desktop` auf dem Hintergrundbild des ersten Bildschirms, Ordner zuerst. Ein Klick markiert, ein Doppelklick öffnet die Datei mit `xdg-open`. Neue Dateien erscheinen ohne Neustart. Fenster liegen immer über den Symbolen.

Die Einstellungen stehen auf der Seite „Orchard“ und unter `desktopIcons` in der [`orchard.json`](#menüleiste-dock-und-einstellungen). `iconSize` geht von 16 bis 256. `"enabled": false` schaltet die Symbole ab.

## Anpassen

| Datei | Wofür | Bei Updates |
|-------|-------|-------------|
| `~/.config/caelestia/shell.json` | Einstellungen der Shell; ihr Einstellungsfenster schreibt auch hierhin | bleibt |
| `~/.config/caelestia/shell-tokens.json` | Maße und Animationskurven, vom Stil angelegt | bleibt |
| `~/.config/caelestia/hypr-vars.lua` | Hyprland-Werte wie Abstände, Ecken, Weichzeichner und Schatten | bleibt |
| `~/.config/caelestia/orchard.json` | Menüleiste, Dock, Übergänge, Desktop-Symbole | bleibt |
| `~/.config/caelestia/hypr-user.lua` | deine eigenen Hyprland-Anweisungen | bleibt |
| `~/.config/quickshell/caelestia/` | Code der Shell | **wird ersetzt** |
| `~/.config/hypr/` | gehört Caelestia, nicht bearbeiten | Orchard schreibt dort nicht |

„Bleibt“ heißt: Eine normale Installation legt die Datei nur an, wenn sie fehlt. Führst du `orchard-style apple` selbst aus, setzt das die Schlüssel des Stils neu.

Bevor der Installer eine Datei überschreibt, sichert er sie nach `~/.local/share/orchard-dots-backup/<Zeitpunkt>/`. Willst du den Code der Shell dauerhaft ändern, arbeite in einem eigenen Fork (`shell/`).

## Aktualisieren

```
git -C ~/.local/share/orchard-dots pull --ff-only && bash ~/.local/share/orchard-dots/install.sh
```

Der Ein-Befehl aus [Installation](#installation) macht dasselbe.

Das aktualisiert Orchard, nicht deine Pakete. Die Pakete von Caelestia aktualisiert `yay -Syu`. Orchard baut auf Caelestia 2.6.0 auf, und ein Teil davon ist ein Plugin aus dem Paket. Zeigt `pacman -Q caelestia-shell` eine andere Version, passen beide vielleicht nicht zusammen.

## Zurücksetzen und deinstallieren

| Ziel | Befehl |
|------|--------|
| Nur den Stil zurücknehmen | `~/.local/bin/orchard-style standard` |
| Orchard entfernen, Caelestia behalten | `bash ~/.local/share/orchard-dots/uninstall.sh` |
| Serpantinum löschen | `~/.local/bin/orchard-shell entfernen` (vor `uninstall.sh`) |
| Ganz `~/.config` von vor Orchard zurückholen | `bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh` |

**`uninstall.sh`** stellt die Dateien wieder her, die Orchard ersetzt hat, und entfernt die, die dazugekommen sind. Weicht eine Einstellungsdatei, der Shell-Ordner oder ein Werkzeug in `~/.local/bin/` von Orchards Fassung ab, wird es in `~/.local/share/orchard-dots-backup/entfernt-<Zeitpunkt>/` aufgehoben. Pakete, Hintergrundbilder und Sicherungen bleiben. `--dry-run` zeigt nur die Schritte.

**`zuruecksetzen.sh`** ist der Notausgang. Es läuft auch in der Text-Konsole (Strg+Alt+F3) und ohne den Orchard-Ordner. Schließe vorher deinen Browser.

- Es holt `~/.config` und die Shell-Startdateien zurück. Pakete, `~/.local/share` und die Login-Shell bleiben. Die Login-Shell zurück auf bash: `chsh -s /bin/bash`.
- Es löscht nichts. Der jetzige Stand wird umbenannt in `~/.config.vor-zuruecksetzen-<Zeitpunkt>`.
- `--dry-run` zeigt alle Sicherungen. `--neueste` nimmt statt des Ursprungs den Stand vor der letzten Installation; den gibt es ab der zweiten Installation. Du kannst auch den Pfad einer Sicherung angeben. `--ja` überspringt die Rückfrage.

## Fehlersuche

| Problem | Was hilft |
|---------|-----------|
| Schwarzer Bildschirm oder der Desktop startet nicht | Strg+Alt+F3, anmelden, `zuruecksetzen.sh` wie oben ausführen, dann `reboot` |
| Die Shell läuft nicht | `caelestia shell -d` |
| Serpantinum erscheint nicht | `~/.local/bin/orchard-shell caelestia`, auch aus der Text-Konsole |
| Etwas sieht falsch aus | `caelestia shell -l \| tail -n 50` zeigt das Log der Shell, `hyprctl configerrors` Fehler in den Hyprland-Einstellungen |
| Fensterrahmen haben die alten Farben | im Desktop `~/.local/bin/orchard-style apple` ausführen |
| Animationen ruckeln | `~/.local/bin/orchard-style apple --leistung sparsam` |
| `orchard-style: command not found` | den vollen Pfad nehmen: `~/.local/bin/orchard-style` |
| „yay fehlt“ | die Befehle aus der Meldung ausführen, dann den Installer erneut starten |
| Pakete lassen sich nicht installieren | `sudo pacman -Syu`, dann erneut versuchen |
| Die Hintergrundbilder wurden nicht geladen | später noch einmal `~/.local/bin/orchard-wallpapers` ausführen |

Hilft das nicht, öffne bitte ein [Issue](https://github.com/TimKusenko/orchard-dots/issues). Entferne vorher Privates aus Logs und Screenshots.

## Mitentwickeln

Ideen, Fehlerberichte und Tests auf echter Hardware sind willkommen. [CONTRIBUTING.md](CONTRIBUTING.md) (auf Englisch) erklärt Zweige, Tests und den Live-Sync. Die [Prüfliste](docs/testing.md) führt durch einen Test auf einem echten Rechner.

| Ordner | Inhalt |
|--------|--------|
| `shell/` | Fork der Caelestia-Shell (`git subtree`, v2.6.0) |
| `overlay/` | Dateien für `~/.config/caelestia/` |
| `styles/` | Stile für `orchard-style` |
| `home/.local/bin/` | die Werkzeuge `orchard-apps`, `orchard-shell`, `orchard-style` und `orchard-wallpapers` |
| `packages/` | Paketliste und Programmliste |
| `dev/` | Live-Sync und Upstream-Update |
| `docs/` | Arch-Installation und Prüfliste |
| `tests/` | automatische Tests: `bash tests/run.sh` |

## Fahrplan

Geplant, noch nicht vorhanden:

- Bildschirmfotos und Korrekturen aus den ersten Tests auf echter Hardware

## Lizenz und Credits

Copyright (C) 2026 TimKusenko. Orchard steht unter der [AGPL-3.0](LICENSE). Die enthaltene Caelestia-Shell in `shell/` steht unter der GPL-3.0. Alle Quellen und Lizenzen stehen in [CREDITS.md](CREDITS.md). Danke an die Autoren von [Caelestia](https://github.com/caelestia-dots/shell), [Serpantinum](https://github.com/ilyamiro/serpantinum) und [Inter](https://rsms.me/inter/).

Orchard ist ein unabhängiges Projekt. Es ist weder mit Apple Inc. verbunden noch von Apple unterstützt. Seine eigenen Dateien enthalten keine Schriften, Symbole oder Bilder von Apple. Apple und macOS sind Marken von Apple Inc.
