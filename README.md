# Orchard

Eigene Dotfiles für Arch Linux mit Hyprland und Quickshell – ein macOS-/iOS-inspirierter Look, sparsam genug für einen alten Laptop (i3, 4 Kerne, 8 GB RAM).

**Status:** im Aufbau.

Inspiriert von [Serpantinum](https://github.com/ilyamiro/serpantinum) und [Caelestia](https://github.com/caelestia-dots/shell). Siehe `CREDITS.md`.

## Leistungsstufen

`sparsam`, `ausgewogen` (Standard) und `voll`.

## Entwicklungsablauf

Entwickelt wird auf dem Mac, getestet wird auf dem Acer. Der Live-Sync (`dev/sync.sh`, folgt) kopiert die Dateien per `rsync` über SSH auf den Acer. Ausführliche Anleitung folgt mit dem Sync-Skript.

## Tests

```
bash tests/run.sh
```

Führt alle `tests/*_test.sh`, die JS-Tests (`node --test tests/js/`) und – falls installiert – `shellcheck` aus.

## Lizenz

AGPL-3.0, siehe `LICENSE`.
