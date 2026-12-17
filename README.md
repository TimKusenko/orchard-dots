# Orchard

Eigene Dotfiles für Arch Linux mit Hyprland und Quickshell – ein macOS-/iOS-inspirierter Look, sparsam genug für einen alten Laptop (i3, 4 Kerne, 8 GB RAM).

**Status:** im Aufbau.

Inspiriert von [Serpantinum](https://github.com/ilyamiro/serpantinum) und [Caelestia](https://github.com/caelestia-dots/shell). Siehe `CREDITS.md`.

## Installation auf dem Acer

Arch Linux und Caelestia Schritt für Schritt einrichten: [docs/ACER-INSTALLATION.md](docs/ACER-INSTALLATION.md).

## Leistungsstufen

`sparsam`, `ausgewogen` (Standard) und `voll`.

Umschalten:

```
orchard-profile sparsam|ausgewogen|voll
```

**Die Stufe nur mit `orchard-profile` ändern** – das Skript setzt den Animations-Link und `config.json` gemeinsam. Von Hand in `config.json` zu ändern lässt beides auseinanderlaufen.

`orchard-profile` liegt in `~/.local/bin`. Das ist auf einem frischen Arch **nicht** im `PATH`. Einmalig eintragen:

```
# bash (~/.bashrc)
export PATH="$HOME/.local/bin:$PATH"

# fish (einmalig, bleibt dauerhaft)
fish_add_path ~/.local/bin
```

Das Skript lässt sich nicht als root ausführen.

## Entwicklungsablauf

Entwickelt wird auf dem Mac, getestet wird auf dem Acer. Der Live-Sync (`dev/sync.sh`) kopiert die Dateien per `rsync` über SSH auf den Acer.

## Live entwickeln

1. Auf dem Mac in `~/.ssh/config` den Alias `acer` anlegen (beide Geräte im selben WLAN):

   ```
   Host acer
     HostName <IP-oder-Hostname-des-Acer>
     User <dein-Benutzer>
   ```

2. Einmal synchronisieren oder dauerhaft beobachten:

   ```
   dev/sync.sh             # einmal kopieren
   dev/sync.sh --dry-run   # nur anzeigen, nichts ändern
   dev/sync.sh --watch     # bei jeder Änderung neu kopieren (braucht: brew install fswatch)
   ```

   Quickshell lädt auf dem Acer selbst neu; bei Hyprland-Änderungen wird `hyprctl reload` ausgelöst.

3. Anderes Ziel: `ORCHARD_TARGET` setzen, z. B. `ORCHARD_TARGET=meinhost: dev/sync.sh`.
   Ein Wert mit `/` am Anfang gilt als lokales Verzeichnis.

Hinweise:

- Mit `--delete` gespiegelt werden nur `quickshell/orchard/` und `hypr/orchard/`; eigene Dateien daneben bleiben unberührt.
- **Der Sync überschreibt diese Dateien in `~/.config/hypr/`:** `hyprland.lua`, `hyprlock.conf` und `hypridle.conf`. Beim allerersten Sync wird eine vorhandene, abweichende Version einmalig als `<name>.vor-orchard` gesichert (eine vorhandene Sicherung wird nie überschrieben).
- **Eigene Hyprland-Einstellungen gehören in `~/.config/hypr/eigene.lua`.** Die Datei liegt nie im Repo und wird nie synchronisiert; `hyprland.lua` lädt sie zuletzt, falls sie existiert. Ein Fehler darin zeigt Hyprland an.
- Das gewählte Animationsprofil (`~/.config/hypr/orchard-animations.lua`) wird nur beim ersten Mal angelegt (Stufe aus `config.json`, sonst „ausgewogen“) und danach nie überschrieben.
- `hyprctl reload` läuft nur, wenn sich eine Hyprland-Datei wirklich geändert hat. Der Sync meldet „Hyprland neu geladen“ oder „Hyprland unverändert“.
- `--dry-run` listet die geplanten Änderungen auf und schließt mit „Probelauf – nichts geändert“.

## Notfall: Sperrbildschirm hängt

Stürzt `hyprlock` ab, bleibt die Sitzung gesperrt (Hyprland hält sie aus Sicherheitsgründen gesperrt). Orchard setzt `misc.allow_session_lock_restore = true`, damit `hyprlock` neu gestartet werden darf:

1. Mit Strg+Alt+F3 auf eine TTY wechseln und einloggen.
2. `hyprlock` für die laufende Sitzung neu starten:

   ```
   hyprctl --instance 0 dispatch "hl.dsp.exec_cmd('hyprlock')"
   ```

3. Zurück mit Strg+Alt+F2 (oder der TTY, auf der Hyprland läuft).

Quellen: `misc:allow_session_lock_restore` steht in Hyprland 0.57.2 (`src/config/values/ConfigValues.cpp`); `--instance` und `dispatch "hl.dsp.exec_cmd(…)"` stehen in `hyprctl --help` bzw. `docs/hyprctl.1.rst` (v0.57.2). Dieser Befehl wurde auf echter Hardware noch **nicht** ausprobiert. Zusätzlich gibt es seit 0.56.0 `hl.clear_crashed_lockscreen()` (`hyprctl --instance 0 eval 'hl.clear_crashed_lockscreen()'`): Das entsperrt die Sitzung ohne Passwort, aber nur, wenn kein Sperr-Client mehr läuft – als letzter Ausweg.

## Tests

```
bash tests/run.sh
```

Führt alle `tests/*_test.sh`, die JS-Tests und – falls installiert – `shellcheck` aus.

Voraussetzungen auf dem Mac: `node` und `jq` sind nötig; `lua`, `luac` und `shellcheck` sind optional (fehlen sie, werden die jeweiligen Prüfungen übersprungen).

## Lizenz

AGPL-3.0, siehe `LICENSE`.
