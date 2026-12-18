# Credits

Orchard ist unter der AGPL-3.0 lizenziert. Übernommene Teile werden hier mit Repo und Pfad aufgeführt.

## Caelestia

- Repo: https://github.com/caelestia-dots/shell
- Lizenz: GPL-3.0
- Übernommen: die komplette Caelestia-Shell **v2.6.0** als `git subtree` in `shell/` (Fork-Basis; Updates mit `dev/upstream-update.sh <tag>`)
- Das Original-Plugin (AUR `caelestia-shell 2.6.0`) bleibt systemweit installiert; `shell/` überlagert nur die QML-Dateien.
- Orchard-Ergänzungen in `shell/` (eigener Code, AGPL-3.0, auf Caelestia aufbauend): `shell/modules/background/DesktopIcons.qml`, `shell/services/OrchardConfig.qml` und der Loader in `shell/modules/background/Background.qml`.
- `tests/farbschema-schluessel.txt`: die Schlüsselnamen (ohne Farbwerte) aus `caelestia-dots/cli` **v1.1.4**, `src/caelestia/data/schemes/caelestia/default/dark.txt` (GPL-3.0). Die Farbwerte in `styles/apple/schemes/` sind eigene.

## Inter

- Schrift von Rasmus Andersson, https://rsms.me/inter/, SIL Open Font License 1.1. Kommt als Arch-Paket `inter-font`, liegt nicht in diesem Repo. Orchard enthält keine Schriften, Symbole oder Bilder von Apple.

## Serpantinum

- Repo: https://github.com/ilyamiro/serpantinum
- Lizenz: AGPL-3.0
- Übernommene Dateien: bisher keine

## Serpantinum-Wallpaper

- Repo: https://github.com/ilyamiro/shell-wallpapers
- Lizenz: keine angegeben – deshalb **nur Download** auf das Gerät, die Bilder liegen nie in diesem Repo. Das Skript `orchard-wallpapers` lädt sie vom Release und prüft die SHA-256-Summe; die Rechte bleiben bei den Urhebern.
