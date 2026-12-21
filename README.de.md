<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/schriftzug-hell.svg">
    <img src="docs/logo/schriftzug-dunkel.svg" alt="Orchard" height="64">
  </picture>
</h1>

[English](README.md)

Orchard ist ein kompletter Desktop für Arch Linux: eine eigene Oberfläche, von Grund auf mit [Quickshell](https://quickshell.org) geschrieben, auf [Hyprland](https://hypr.land). Er soll ruhig aussehen, schnell reagieren und auch auf alten Laptops gut laufen.

<p align="center"><img src="docs/bilder/desktop.jpg" alt="Übersicht am oberen Rand" width="49%"> <img src="docs/bilder/schnellzugriff.jpg" alt="Schnellzugriff" width="49%"></p>
<p align="center"><img src="docs/bilder/wetter.jpg" alt="Wetter" width="49%"> <img src="docs/bilder/suche.jpg" alt="Suche" width="49%"></p>
<p align="center"><img src="docs/bilder/einstellungen.jpg" alt="Einstellungen mit Leisten-Baukasten" width="49%"> <img src="docs/bilder/sperre.jpg" alt="Sperre" width="49%"></p>

## Was dabei ist

- **Leiste** als Baukasten: 30 Bausteine zum Ziehen, vier Formen, vier Vorlagen, oben oder unten, kleine Infos beim Überfahren
- **Übersicht**: Maus an den oberen Rand, ohne Klick. Vier Reiter: Dashboard, Medien, Wetter und Auslastung
- **Seitenränder**: links Uhr, Auslastung und Mitteilungen, rechts Akku, WLAN, Bluetooth und Ton. Die Karten wählst du selbst
- **Schnellzugriff** mit 32 Kacheln zum Anordnen und eigenen Seiten für WLAN, Bluetooth, Ton, Bildschirm, Energie und Timer
- **Suche** für Programme, offene Fenster, Dateien, Einstellungen, Emojis, Rechnungen und Einheiten, mit Vorschau
- **Assistent** am Rand: beantwortet Fragen zu Speicher, Platz oder langsamen Programmen ohne KI. Für alles andere wählst du einen Anbieter; vorher wird nichts gesendet
- **Dock** mit Vergrößerung, angehefteten und laufenden Programmen, unten, links oder rechts
- **Bildauswahl** als schräger Streifen mit Farbfiltern, Favoriten und zehn Übergängen; die Akzentfarbe kommt aus dem Bild
- **Widgets**, alle Programme auf einen Blick, Mitteilungen, Anzeige für Lautstärke und Helligkeit, Menü zum Ausschalten
- **Login und Sperre** im gleichen Aussehen, mit Text-Login als Rückfall
- **Glas zum Einstellen**: Durchsichtigkeit, Unschärfe, Lichtbrechung, Glanz, Farbe und Rundung, mit Vorschau und sechs Vorlagen. Vier Arten von Flächen: Schlicht (am sparsamsten), Weich, Glas und Glas Plus

Fast alles lässt sich in den Einstellungen ändern oder abschalten, auch die Tastenkürzel. Das Wetter kommt von open-meteo.com. Ohne eingetragenen Ort wird die Stadt deiner Zeitzone abgefragt; abschalten kannst du es unter Einstellungen → Übersicht.

Deutsch und Englisch richten sich nach der Sprache des Systems.

### Orchards eigene Programme

- **Dateien**: Reiter, Lesezeichen, Vorschau, Papierkorb, Archive, Ziehen und Ablegen. Überschreibt nie ohne Frage.
- **Terminal-Einstellungen** für kitty: zehn Farbschemata, Schrift, Deckkraft, Reiter
- **Assistent**, auch als Fenster: spricht mit OpenAI, Ollama, MLX oder jedem passenden Server, dazu mit Claude Code und Codex. Er kann dein System und freigegebene Ordner ansehen. Vor jeder Änderung fragt er.
- **Infrastruktur** *(anfangs aus)*: Server, NAS, Dienste, Netzordner, Handy und Tablet in einer Ansicht, mit Warnungen
- **Geschäft** *(anfangs aus)*: Kunden, Angebote, Rechnungen als PDF, Ausgaben und die Wartung von Servern und Kundenseiten. Für Deutschland gemacht; noch ohne E-Rechnung (XRechnung, ZUGFeRD) und keine Steuerberatung.

### Auf Wunsch

- [Eine passende Start-Auswahl](docs/startmenue.md) für GRUB, systemd-boot oder Limine, mit Rückweg
- [Eine Cyber-Umgebung](docs/cyber.md) mit BlackArch-Werkzeugen im Container, zum Lernen und für erlaubte Tests

## Installation

Du brauchst ein laufendes Arch Linux (64 Bit) und einen normalen Benutzer mit `sudo`. Fängst du bei null an? Dann hilft [Arch von Grund auf installieren](docs/arch-installation.md).

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
```

Der Installer zeigt zuerst, was er tun wird, und fragt. Dann

1. sichert er `~/.config` komplett (ohne Browserprofile und Zwischenspeicher),
2. aktualisiert er Arch mit `pacman -Syu` und ergänzt die Pakete aus [packages/pacman.txt](packages/pacman.txt), alle aus den offiziellen Repos,
3. prüft er die neue Hyprland-Einrichtung, bevor sie die alte ersetzt,
4. entfernt er eine frühere Oberfläche wie Caelestia vollständig – ihre Pakete (samt allem, was nur sie brauchte), ihre Einstellungen und ihr Aussehen – und legt ein eigenes `~/.config/hypr` zur Seite; Programme mit Menüeintrag, die Anmelde-Shell, Netz, Ton, Treiber, Dateien, Browserdaten und WLAN-Netze bleiben. Reste eines früheren Laufs räumt er ebenfalls weg; `orchard-altlasten zeige` listet sie, `orchard-altlasten entferne` entfernt sie,
5. richtet er den Login-Bildschirm ein und bietet Bilder und Programme an.

Bricht er vor Schritt 4 ab, sind deine Einstellungen unverändert. Bricht er irgendwo ab, sagt er, bei welchem Schritt – derselbe Befehl macht dort weiter, und später aktualisiert er. sudo fragt einmal am Anfang nach dem Passwort; alles dauert etwa 10–30 Minuten.

| Option | Wirkung |
|--------|---------|
| `--dry-run` | nur anzeigen, nichts ändern |
| `--ja` | nicht nachfragen |
| `--ohne-bilder` | ohne die Bildersammlung (190 MB) |
| `--ohne-login` | den Login nicht anfassen |
| `--apps firefox,chrome` | diese Programme mitinstallieren |
| `--keine-apps` | keine Programme anbieten |

Beim Einzeiler gehört `install.sh` vor die Optionen: `bash -c "$(curl …)" install.sh --dry-run`.

## Aktualisieren

Orchard sieht von selbst nach Updates (Einstellungen → System → Updates; wie oft, stellst du dort ein). Gibt es welche, reicht ein Klick auf **Jetzt aktualisieren**: Du gibst einmal dein Passwort ein, den Rest erledigt Orchard im Hintergrund, nacheinander

1. Arch mit `pacman -Syu` (immer ganz, nie halb),
2. Flatpak-Programme,
3. Orchard selbst, als Letztes; die Oberfläche lädt danach genau einmal neu, das Bisherige wird vorher gesichert.

Den Fortschritt und auf Wunsch das Protokoll siehst du auf der Seite, am Ende kommt eine Mitteilung, falls ein Neustart nötig ist. Orchard hält an und sagt dir warum, wenn eine Arch-Nachricht vorher einen Handgriff verlangt, ein anderes Programm pacman gerade sperrt oder pacman etwas entfernen müsste. Vor einem Update im Akkubetrieb unter 30 % warnt es. AUR-Pakete werden aus fremdem Quelltext gebaut und laufen deshalb sichtbar im Terminal.

Ohne Oberfläche geht es auch: den Einzeiler von oben noch einmal ausführen, oder `orchard-aktualisieren alles` im Terminal. Der Login-Bildschirm wird nur dabei mit aktualisiert.

## Tasten

| Taste | Wirkung |
|-------|---------|
| `Super + Leertaste` | Suche |
| `Super + D` | Alle Programme |
| `Super + O` | Übersicht |
| `Super + A` | Schnellzugriff |
| `Super + W` | Hintergrundbilder |
| `Super + I` | Einstellungen |
| `Super + L` | Sperren |
| `Super + Enter` | Terminal |
| `Super + C` / `N` / `G` | Assistent / Infrastruktur / Geschäft |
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

Neu und noch jung. Installation, Umstieg, Login, Sperre und alle Flächen sind in einer virtuellen Maschine mit aktuellem Arch getestet. WLAN, Bluetooth, Akku, Helligkeit, Ton und Schlafen brauchen echte Geräte und sind noch nicht geprüft. In der virtuellen Maschine belegt das ganze System nach dem Anmelden rund 750 MB Arbeitsspeicher.

Assistent, Infrastruktur und Geschäft sind mit Attrappen getestet, nicht mit bezahlten Diensten oder echten Servern. Die Cyber-Umgebung und die Start-Auswahl liefen noch nicht auf echter Hardware. Halte beim Einrichten der Start-Auswahl einen Arch-USB-Stick bereit.

## Mitmachen

Siehe [CONTRIBUTING.md](CONTRIBUTING.md) und die [Test-Checkliste](docs/testing.md).

## Lizenz

AGPL-3.0, siehe [LICENSE](LICENSE). Herkunft und Arbeiten anderer stehen in [CREDITS.md](CREDITS.md).
