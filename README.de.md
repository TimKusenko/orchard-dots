# Orchard

[English](README.md)

Orchard ist ein kompletter Desktop für Arch Linux: eine eigene Oberfläche, von Grund auf mit [Quickshell](https://quickshell.org) geschrieben, auf [Hyprland](https://hypr.land). Er soll ruhig aussehen, schnell reagieren und auch auf alten Laptops gut laufen.

<p align="center"><img src="docs/bilder/desktop.jpg" alt="Desktop mit Schnellzugriff" width="49%"> <img src="docs/bilder/suche.jpg" alt="Suche" width="49%"></p>
<p align="center"><img src="docs/bilder/einstellungen.jpg" alt="Einstellungen" width="49%"> <img src="docs/bilder/sperre.jpg" alt="Sperre" width="49%"></p>

## Was dabei ist

- **Leiste** oben mit Arbeitsflächen, Fenstertitel, Uhr, Programm-Symbolen, WLAN, Ton und Akku
- **Dock** mit Vergrößerung, angehefteten und laufenden Programmen
- **Schnellzugriff** für WLAN mit Passworteingabe, Bluetooth, Ton, Helligkeit, Nachtlicht, Nicht stören, Wach bleiben und Musik
- **Suche** für Programme, offene Fenster, Dateien, Emojis und Rechnungen
- **Bildauswahl** mit zehn Übergängen; die Akzentfarbe kommt aus dem Bild
- **Login und Sperre** im gleichen Aussehen, mit Text-Login als Rückfall
- **Mitteilungen**, Anzeige für Lautstärke und Helligkeit, Menü zum Ausschalten und Passwort-Abfrage für Admin-Rechte
- **Einstellungen**, in denen sich all das ändern oder abschalten lässt, auch Tastenkürzel und vier Arten von Flächen: Schlicht, Weich, Glas und Glas Plus

Deutsch und Englisch richten sich nach der Sprache des Systems.

## Installation

Du brauchst ein laufendes Arch Linux (64 Bit) und einen normalen Benutzer mit `sudo`. Fängst du bei null an? Dann hilft [Arch von Grund auf installieren](docs/arch-installation.md).

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
```

Der Installer zeigt zuerst, was er tun wird, und fragt. Dann

1. sichert er `~/.config` komplett (ohne Browserprofile und Zwischenspeicher),
2. aktualisiert er Arch mit `pacman -Syu` und ergänzt die Pakete aus [packages/pacman.txt](packages/pacman.txt), alle aus den offiziellen Repos,
3. prüft er die neue Hyprland-Einrichtung, bevor sie die alte ersetzt,
4. legt er ein vorhandenes `~/.config/hypr` zur Seite und entfernt einen Caelestia-Desktop, falls es einen gibt; Programme, Dateien, Browserdaten und WLAN-Netze bleiben,
5. richtet er den Login-Bildschirm ein und bietet Bilder und Programme an.

Bricht er vor Schritt 4 ab, ist dein alter Desktop unverändert. Derselbe Befehl macht weiter, und später aktualisiert er.

| Option | Wirkung |
|--------|---------|
| `--dry-run` | nur anzeigen, nichts ändern |
| `--ja` | nicht nachfragen |
| `--ohne-bilder` | ohne die Bildersammlung (190 MB) |
| `--ohne-login` | den Login nicht anfassen |
| `--apps firefox,chrome` | diese Programme mitinstallieren |
| `--keine-apps` | keine Programme anbieten |

Beim Einzeiler gehört `install.sh` vor die Optionen: `bash -c "$(curl …)" install.sh --dry-run`.

## Tasten

| Taste | Wirkung |
|-------|---------|
| `Super + Leertaste` | Suche |
| `Super + A` | Schnellzugriff |
| `Super + W` | Hintergrundbilder |
| `Super + I` | Einstellungen |
| `Super + L` | Sperren |
| `Super + Enter` | Terminal |
| `Super + E` / `Super + B` | Dateien / Browser |
| `Super + Q` / `F` / `V` | Schließen / Vollbild / schweben |
| `Super + 1` … `9` | Arbeitsfläche |
| `Druck` | Bildschirmfoto eines Bereichs |
| `Strg + Alt + Entf` | Ausschalten |
| `Strg + Alt + T` | Terminal, geht auch ohne Oberfläche |

Alle bis auf die letzte lassen sich unter Einstellungen → Tasten ändern.

## Anpassen

Die Einstellungen stehen in `~/.config/orchard/einstellungen.json`. Du kannst die Datei auch selbst bearbeiten; Änderungen wirken sofort. Eigene Hyprland-Befehle gehören in `~/.config/orchard/eigene.lua`. Beide Dateien werden beim Aktualisieren nie angefasst.

## Wenn etwas nicht klappt

- `orchard-pruefen` zeigt, was fehlt.
- `Strg + Alt + F3` öffnet eine Text-Konsole.
- `bash ~/.local/share/orchard-dots-backup/uninstall.sh` holt deine frühere Einrichtung und den alten Login zurück.

## Stand

Neu und noch jung. Installation, Umstieg, Login, Sperre und alle Flächen sind in einer virtuellen Maschine mit aktuellem Arch getestet. WLAN, Bluetooth, Akku, Helligkeit, Ton und Schlafen brauchen echte Geräte und sind noch nicht geprüft. In der virtuellen Maschine belegt das ganze System nach dem Anmelden rund 600 MB Arbeitsspeicher.

Als Nächstes geplant: eine Übersicht mit Widgets, eine Ansicht aller Programme, ein eigener Dateimanager, ein Assistent und ein Blick auf die eigenen Server.

## Mitmachen

Siehe [CONTRIBUTING.md](CONTRIBUTING.md) und die [Test-Checkliste](docs/testing.md).

## Lizenz

AGPL-3.0, siehe [LICENSE](LICENSE). Herkunft und Arbeiten anderer stehen in [CREDITS.md](CREDITS.md).
