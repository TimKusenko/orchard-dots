# Cyber-Umgebung

Sicherheitswerkzeuge zum Lernen und für erlaubte Tests. Sie leben in einem eigenen Container mit Arch und der Paketquelle von BlackArch. Dein System bekommt davon keine Pakete und keine neue Paketquelle.

> **Nur an eigenen Systemen oder mit ausdrücklicher Erlaubnis benutzen.** Fremde Systeme ohne Erlaubnis zu testen ist strafbar, auch „nur zum Ausprobieren".

*This guide is in German. `orchard-cyber --help` is available in English (`ORCHARD_LANG=en`).*

## Einrichten

```
$ sudo pacman -S --needed podman distrobox
$ orchard-cyber einrichten
```

Das lädt etwa 700 MB und belegt etwa 3 GB. Frei sein müssen 5 GB.

## Benutzen

```
orchard-cyber gruppen                  # kleine Sammlungen mit Größe
orchard-cyber installiere netzwerk     # Gruppe oder einzelnes Paket, zeigt erst die Größe
orchard-cyber terminal                 # Shell im Container
orchard-cyber zeige nmap               # ins Startmenü aufnehmen
orchard-cyber aktualisiere
orchard-cyber entfernen                # zeigt, was gelöscht wird, und fragt
```

Gruppen: `netzwerk`, `web`, `passwoerter`, `forensik`, `reversing`, `funk`. Sie sind bewusst klein. Großes wie `ghidra` oder `zaproxy` installierst du einzeln.

Zum Üben eignen sich absichtlich unsichere Programme auf dem eigenen Rechner, zum Beispiel OWASP Juice Shop, und Plattformen wie OverTheWire.

## Was der Container trennt und was nicht

| | |
|---|---|
| Getrennt | Pakete, Paketquellen, Einstellungen, eigener Ordner `~/.local/share/orchard/cyber/heim` |
| **Nicht getrennt** | deine Dateien, das Netzwerk, Bildschirm und Ton |

distrobox bindet deinen echten Ordner und das Dateisystem mit ein, damit Programme bequem laufen. Ein bösartiges Programm im Container könnte also deine Dateien lesen und ändern. **Für Schadsoftware ist der Container nicht geeignet**, dafür brauchst du eine virtuelle Maschine ohne Netz.

## Was ohne root nicht geht

Der Container läuft ohne root-Rechte. „root" im Container ist außen nur dein normaler Nutzer. Darum geht nicht:

- **WLAN im Monitor-Modus**, Pakete einschleusen. Die Gruppe `funk` wertet nur Aufzeichnungen aus.
- **Rohe Netzwerkpakete:** `nmap -sS`, `nmap -O`, ARP-Scans, `masscan`. `nmap -sT` (normale Verbindungen) geht.
- **Mitschneiden:** `tcpdump` und `tshark` lesen Dateien, hören aber nicht an der Netzwerkkarte mit.

Brauchst du das, nimm einen USB-Stick oder eine virtuelle Maschine mit BlackArch.

## Warum nicht `strap.sh`?

BlackArch empfiehlt, `strap.sh` zu laden und mit der SHA1-Summe von derselben Webseite zu vergleichen. Wer die Seite fälscht, fälscht beides. Außerdem ändert sich die Summe mit jeder neuen Fassung.

`orchard-cyber` macht dieselben Schritte selbst und führt nichts Ungeprüftes aus:

1. Das Schlüsselpaket kommt von blackarch.org.
2. Seine Unterschrift muss von einem der vier Hauptschlüssel stammen, deren Fingerabdrücke im Skript stehen.
3. Erst dann entsteht der Container. Alle weiteren Pakete prüft `pacman` mit diesen Schlüsseln.

Wechselt BlackArch einmal alle vier Schlüssel, bricht das Einrichten ab, bis das Skript angepasst ist.

## Wenn etwas klemmt

- **„brauchen freie Nummern in /etc/subuid":** Den angezeigten Befehl einmal ausführen.
- **Einrichten abgebrochen:** Noch einmal `orchard-cyber einrichten`, es macht weiter.
- **Alles weg, auch eigene Dateien im Container:** `orchard-cyber entfernen --mit-heim`
