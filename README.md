# Orchard

Eigene Dotfiles für Arch Linux mit Hyprland und Quickshell – ein macOS-/iOS-inspirierter Look, sparsam genug für einen alten Laptop (i3, 4 Kerne, 8 GB RAM).

**Status:** im Aufbau.

Inspiriert von [Serpantinum](https://github.com/ilyamiro/serpantinum) und [Caelestia](https://github.com/caelestia-dots/shell). Siehe `CREDITS.md`.

## Leistungsstufen

`sparsam`, `ausgewogen` (Standard) und `voll`.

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

Hinweise: Nur `quickshell/orchard/` und `hypr/orchard/` werden mit `--delete` gespiegelt; eigene Dateien daneben bleiben unberührt. Das gewählte Animationsprofil (`~/.config/hypr/orchard-animations.conf`) wird nur beim ersten Mal angelegt und danach nie überschrieben.

## Tests

```
bash tests/run.sh
```

Führt alle `tests/*_test.sh`, die JS-Tests (`node --test tests/js/`) und – falls installiert – `shellcheck` aus.

## Lizenz

AGPL-3.0, siehe `LICENSE`.
