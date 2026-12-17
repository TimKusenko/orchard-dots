# Orchard

Orchard erweitert [Caelestia](https://github.com/caelestia-dots/shell) (Quickshell-Shell für Hyprland) um Teile von [Serpantinum](https://github.com/ilyamiro/serpantinum) und einen Apple-/iOS-/macOS-Look – sparsam genug für einen alten Laptop (i3, 4 Kerne, 8 GB RAM).

**Weg A:** Wir bauen keine eigene Hyprland-/QML-Schicht mehr, sondern erweitern Caelestia. `~/.config/hypr/` gehört Caelestia; Orchard schreibt dort nie.

**Status:** im Aufbau (Etappe 1+2: Caelestia-Basis).

## Installation auf dem Acer

Arch Linux und Caelestia Schritt für Schritt einrichten: [docs/ACER-INSTALLATION.md](docs/ACER-INSTALLATION.md).

## Aufbau

| Ordner | Inhalt |
|--------|--------|
| `shell/` | Caelestia-Fork (`git subtree` von `caelestia-dots/shell`, Tag v2.6.0). Hier entstehen die QML-Änderungen. |
| `overlay/` | Unsere Dateien für `~/.config/caelestia/` (`shell.json`, `hypr-vars.lua`, `hypr-user.lua`). |
| `dev/` | Entwicklungswerkzeuge: Live-Sync (`sync.sh`) und Upstream-Update (`upstream-update.sh <tag>`). |
| `docs/` | Checklisten und Spezifikation. |
| `packages/` | Zusätzliche Pakete (alles andere installiert `caelestia install`). |
| `tests/` | `bash tests/run.sh` |

Neue Caelestia-Version holen: `dev/upstream-update.sh v2.x.y` (Arbeitsbaum muss sauber sein). Das Tag muss zum AUR-Paket `caelestia-shell` auf dem Acer passen.

## Spezifikation

[docs/superpowers/specs/2026-12-17-orchard-dots-design.md](docs/superpowers/specs/2026-12-17-orchard-dots-design.md) – **Abschnitt 0 (Weg A) ist bindend** und geht allen späteren Abschnitten vor.

## Live entwickeln

Wird im nächsten Schritt (Task 3, neuer Live-Sync für `shell/` und `overlay/`) neu geschrieben.

## Tests

```
bash tests/run.sh
```

Führt alle `tests/*_test.sh` aus und – falls vorhanden – JS-Tests, `luac` und `shellcheck` (ohne `shell/`, das ist fremder Code).

Voraussetzungen auf dem Mac: `jq` ist nötig; `node`, `luac` und `shellcheck` sind optional.

## Lizenz

AGPL-3.0, siehe `LICENSE`. Übernommene Teile: `CREDITS.md`.
