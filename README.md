# Orchard

## Installation

Auf einem laufenden Arch Linux (mit `yay`) im Terminal als normaler Benutzer:

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
```

**Der Ein-Befehl funktioniert erst, wenn das Repo öffentlich ist. Solange es privat ist:** bei GitHub anmelden und Orchard mit `gh` holen (falls `gh` fehlt: `sudo pacman -S github-cli`):

```
gh auth login
gh repo clone TimKusenko/orchard-dots ~/.local/share/orchard-dots && bash ~/.local/share/orchard-dots/install.sh
```

Der Befehl

- lädt Orchard nach `~/.local/share/orchard-dots` (oder aktualisiert es dort),
- zeigt vorher, welche Pakete und Dateien betroffen sind, und fragt „Fortfahren? [j/N]“,
- installiert fehlende Pakete (`sudo pacman`, Caelestia per `yay`) und richtet Caelestia mit `caelestia install` ein, falls das noch nicht passiert ist,
- sichert vorhandene Dateien nach `~/.local/share/orchard-dots-backup/<Zeitpunkt>/` und verteilt dann Shell, Einstellungen und Werkzeuge (`~/.config/hypr/` bleibt unberührt),
- wendet beim ersten Mal den Stil `apple` an (siehe [Aussehen](#aussehen)),
- bietet ein Auswahlmenü mit Programmen an (Enter = keine),
- lädt die Serpantinum-Hintergrundbilder nach `~/Pictures/Wallpapers/serpantinum`.

Optionen werden hinten angehängt, zum Beispiel der Probelauf:

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)" install.sh --dry-run
```

Das `install.sh` vor der Option gehört dazu: Bei `bash -c "…"` ist das erste Wort danach nur der Skriptname, erst dann kommen die Optionen. Ohne `install.sh` würde die Option verschluckt. Mit einem Klon (privater Fall) geht es direkt: `bash ~/.local/share/orchard-dots/install.sh --dry-run`.

- `--dry-run` – nur anzeigen, was passieren würde (nichts ändern),
- `--ohne-bilder` – Hintergrundbilder überspringen (`… install.sh --ohne-bilder`),
- `--apps firefox,chrome` – diese Programme ohne Menü mitinstallieren,
- `--keine-apps` (oder `--no-apps`) – keine Programme anbieten,
- `--kein-stil` (oder `--no-style`) – Aussehen nicht ändern; `--stil apple` (oder `--style apple`) wendet den Stil auch dann an, wenn er schon aktiv oder abgewählt ist,
- `--ja` – nicht nachfragen (Programme dann nur mit `--apps`).

Rückgängig machen: `bash ~/.local/share/orchard-dots/uninstall.sh` (stellt die Sicherung von vor Orchard wieder her; Pakete und Bilder bleiben).

Vor jeder Änderung sichert der Installer außerdem `~/.config` und die Shell-Startdateien komplett nach `~/.local/share/orchard-dots-backup/`. Die erste Sicherung (`komplett-ursprung-<Zeitpunkt>.tar.gz`, Stand vor Orchard) wird nie gelöscht. Geht etwas kaputt, holt `bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh` diesen Stand zurück – auch aus der Text-Konsole (Strg+Alt+F3); Pakete, `~/.local/share` und die Login-Shell bleiben dabei (Login-Shell zurück: `chsh -s /bin/bash`). Schritt für Schritt: [docs/ACER-TEST.md, Abschnitt 0](docs/ACER-TEST.md#0-sicher-testen-zuerst-lesen).

Orchard erweitert [Caelestia](https://github.com/caelestia-dots/shell) (Quickshell-Shell für Hyprland) um Teile von [Serpantinum](https://github.com/ilyamiro/serpantinum) und einen Apple-/iOS-/macOS-Look – sparsam genug für einen alten Laptop (i3, 4 Kerne, 8 GB RAM).

**Weg A:** Wir bauen keine eigene Hyprland-/QML-Schicht mehr, sondern erweitern Caelestia. `~/.config/hypr/` gehört Caelestia; Orchard schreibt dort nie.

**Status:** im Aufbau (Etappe 1+2: Caelestia-Basis).

## Neuinstallation (Arch von Grund auf)

Nur nötig, wenn Arch neu aufgesetzt wird; auf einem laufenden Arch reicht der Befehl oben.

Arch Linux und Caelestia Schritt für Schritt einrichten: [docs/ACER-INSTALLATION.md](docs/ACER-INSTALLATION.md).

Wünsche und Fehler laufen über GitHub-Issues: [docs/WUNSCH-SCHLEIFE.md](docs/WUNSCH-SCHLEIFE.md).

## Aufbau

| Ordner | Inhalt |
|--------|--------|
| `shell/` | Caelestia-Fork (`git subtree` von `caelestia-dots/shell`, Tag v2.6.0). Hier entstehen die QML-Änderungen. |
| `overlay/` | Unsere Dateien für `~/.config/caelestia/`: `hypr-user.lua` (wird überschrieben) sowie die Startdateien `shell.json`, `orchard.json` und `hypr-vars.lua` (nur angelegt, wenn sie fehlen). |
| `styles/` | Stile für `orchard-style`, bisher `apple` (Einstellungen, Leistungsstufen, Farbschema). |
| `home/.local/bin/` | Werkzeuge für `~/.local/bin/` (z. B. `orchard-wallpapers`). |
| `dev/` | Entwicklungswerkzeuge: Live-Sync (`sync.sh`) und Upstream-Update (`upstream-update.sh <tag>`). |
| `docs/` | Checklisten und Spezifikation. |
| `packages/` | Zusätzliche Pakete (alles andere installiert `caelestia install`). |
| `tests/` | `bash tests/run.sh` |

Neue Caelestia-Version holen: `dev/upstream-update.sh v2.x.y` (Arbeitsbaum muss sauber sein). Das Tag muss zum AUR-Paket `caelestia-shell` auf dem Acer passen.

## Spezifikation

[docs/superpowers/specs/2026-12-17-orchard-dots-design.md](docs/superpowers/specs/2026-12-17-orchard-dots-design.md) – **Abschnitt 0 (Weg A) ist bindend** und geht allen späteren Abschnitten vor.

## Live entwickeln

Vom Mac aus gelangen Änderungen live auf den Acer (SSH-Alias `acer`, siehe `docs/`):

```
dev/sync.sh            # einmal synchronisieren
dev/sync.sh --watch    # bei jeder Änderung automatisch (braucht fswatch)
dev/sync.sh --dry-run  # nur anzeigen, was passieren würde
```

- `shell/` → `~/.config/quickshell/caelestia/` (mit Löschen; `build/` und `.git*` bleiben außen vor).
- `overlay/caelestia/` → `~/.config/caelestia/` (ohne Löschen). `hypr-user.lua` wird überschrieben – Änderungen daran gehören also ins Repo.
- Existiert eine abweichende Datei schon, sichert der erste Sync sie einmalig als `<name>.vor-orchard`.
- Ausnahme `shell.json`, `orchard.json` und `hypr-vars.lua`: Das sind deine Einstellungsdateien (die Einstellungs-App von Caelestia schreibt in `shell.json`, `orchard-style` in `shell.json` und `hypr-vars.lua`). Sie werden nur angelegt, wenn sie fehlen, und nie überschrieben oder gesichert.
- `home/.local/bin/` → `~/.local/bin/` (ohne Löschen).
- Gesichert wird nur beim allerersten Sync; später neu hinzugefügte Overlay-Dateien überschreiben vorhandene Dateien ohne Sicherung.
- `~/.config/hypr/` wird **nie** angefasst – das gehört Caelestia.
- Ändert sich eine `hypr-*.lua`, lädt der Sync Hyprland per `hyprctl reload` neu; Quickshell lädt selbst neu.

## Aussehen

`orchard-style` stellt Orchard auf einen ruhigen, an macOS angelehnten Stil um: Schrift Inter, runde Ecken, Glas, Animationen ohne Überschwingen, Farben hell oder dunkel. Es ändert nur Einstellungen, keinen Code.

```
~/.local/bin/orchard-style apple                      # Farben hell/dunkel bleiben, wie eingestellt
~/.local/bin/orchard-style apple --hell               # oder --dunkel
~/.local/bin/orchard-style apple --leistung sparsam   # oder normal, schoen
~/.local/bin/orchard-style standard                   # zurück auf den Stand davor
~/.local/bin/orchard-style --liste                    # was es gibt und was aktiv ist
```

**Nach einer Installation aus der Text-Konsole** einmal im Desktop `~/.local/bin/orchard-style apple` ausführen. Erst dann bekommen die Fensterrahmen die neuen Farben.

| Leistung | Glas und Weichzeichner | Schatten | Animationen |
|----------|------------------------|----------|-------------|
| `sparsam` | aus | aus | halbe Dauer |
| `normal` (Standard) | Glas, kleiner Weichzeichner (2 Durchgänge) | klein | 0,8-fache Dauer |
| `schoen` | durchsichtiger, 3 Durchgänge | groß | 0,8-fache Dauer |

- In `shell.json` und `shell-tokens.json` setzt der Stil nur seine eigenen Schlüssel, der Rest bleibt. Hast du einen dieser Schlüssel selbst geändert, gilt das bis zum nächsten `orchard-style apple`.
- `hypr-vars.lua` wird nur ersetzt, wenn nichts Eigenes darin steht. Sonst sagt das Skript, wo die Vorlage liegt oder welche Zeile du für eine andere Leistung ändern musst.
- `standard` stellt die Dateien genau so wieder her, wie sie vor dem Stil waren. Was du seitdem geändert hast, liegt danach in `~/.local/share/orchard-dots-backup/stil-<Zeitpunkt>/` (`shell.json.1`, `.2` … sind Fassungen, die ein erneutes `orchard-style apple` überschrieben hat).
- Eine erneute Installation oder ein Sync überschreibt den Stil und deine Änderungen daran nicht.
- **Neues Hintergrundbild:** Das Bild wechselt, die Apple-Farben bleiben. Farben passend zum Bild: `caelestia scheme set -n dynamic`.
- **Anderes Farbschema über den Launcher:** geht wie gewohnt. „apple“ steht dort nicht in der Liste; zurück kommst du mit `orchard-style apple`. Hell und dunkel lassen sich weiter in der Shell umschalten.

## Programme

`orchard-apps` zeigt Programme wie Firefox, Chrome oder LibreOffice zur Auswahl und installiert sie (Arch-Repos per `sudo pacman`, AUR per `yay`). Der Installer öffnet das Menü einmal, später geht es jederzeit mit `~/.local/bin/orchard-apps`. Ohne Menü: `orchard-apps --apps firefox,chrome`; alle Programme zeigt `orchard-apps --liste`. Die Liste steht in `packages/apps.txt`.

Alle Skripte sprechen Deutsch oder Englisch, je nach Systemsprache; `ORCHARD_LANG=de` oder `ORCHARD_LANG=en` legt sie fest.

## Hintergrundbilder

`orchard-wallpapers` lädt die Serpantinum-Hintergrundbilder (ca. 190 MB) vom neuesten Release von `ilyamiro/shell-wallpapers`, prüft die Prüfsumme und kopiert nur neue Bilder nach `~/Pictures/Wallpapers/serpantinum` (Caelestia liest diesen Ordner samt Unterordnern).

```
~/.local/bin/orchard-wallpapers                 # Standardziel
~/.local/bin/orchard-wallpapers --ziel ~/Bilder # anderes Ziel
```

- Läuft als normaler Benutzer (nie als root); Installer und `dev/sync.sh` legen das Skript nach `~/.local/bin/`. Mit vollem Pfad startet es auch, wenn `~/.local/bin` nicht im Suchpfad steht.
- Bei Netz- oder Prüfsummenfehler bleibt das Ziel unverändert. Mehrfaches Ausführen lädt nichts doppelt, eigene Bilder bleiben unberührt.
- Die Bildrechte bleiben bei den Urhebern; die Bilder liegen nie in diesem Repo.

## Desktop-Symbole

Orchard zeigt den Inhalt von `~/Desktop` als Symbole auf dem Hintergrund (Ordner zuerst, alphabetisch). Einfachklick markiert, Doppelklick öffnet mit `xdg-open`. Neue Dateien erscheinen ohne Neustart. Die Symbole liegen im Hintergrundfenster, normale Fenster liegen also immer darüber.

Einstellungen in `~/.config/caelestia/orchard.json` (wird mit `overlay/caelestia/` verteilt):

```json
{"desktopIcons": {"enabled": true, "path": "~/Desktop", "iconSize": 56, "showHidden": false}}
```

Fehlt die Datei oder ein Schlüssel, gelten genau diese Werte. `orchard.json` ist deine Einstellungsdatei: Sync und Installer legen sie nur an, wenn sie fehlt, und überschreiben sie nie. `"enabled": false` schaltet die Symbole ab (dann wird nichts geladen). Prüfschritte für den Acer: [`docs/ACER-TEST.md`](docs/ACER-TEST.md).

## Tests

```
bash tests/run.sh
```

Führt alle `tests/*_test.sh` aus und – falls installiert – `shellcheck` (ohne `shell/`, das ist fremder Code).

Voraussetzungen auf dem Mac: `jq` ist nötig; `shellcheck` und `qmllint` sind optional.

## Lizenz

AGPL-3.0, siehe `LICENSE`. Übernommene Teile: `CREDITS.md`.
