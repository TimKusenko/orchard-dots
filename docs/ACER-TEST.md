# Acer-Prüfblock: Desktop-Symbole (v1)

Kurzer Test auf dem Acer. Blöcke der Reihe nach ins Terminal kopieren.

## 1. Neuen Stand holen

Vom Mac aus (im Repo):

```
dev/sync.sh
```

Oder auf dem Acer der Installer aus der README. Danach auf dem Acer die Shell sauber beenden und neu starten:

```
caelestia shell -k
caelestia shell -d
```

Falls `caelestia shell -k` unbekannt ist (ältere caelestia-cli, prüfen mit `caelestia shell -h`): `qs -c caelestia kill`, danach `caelestia shell -d`.

## 2. RAM vorher messen

Erst mit `"enabled": false` in `~/.config/caelestia/orchard.json` messen, dann mit `true` (siehe Schritt 6):

```
ps -o rss=,cmd= -C quickshell | awk '{printf "%.0f MB  %s\n", $1/1024, $2}'
ps -o rss=,cmd= -C qs | awk '{printf "%.0f MB  %s\n", $1/1024, $2}'
```

Eine der beiden Zeilen liefert die Shell (je nachdem, wie der Prozess heißt).

## 3. Testdateien anlegen

```
mkdir -p ~/Desktop/Testordner && echo hallo > ~/Desktop/test.txt
```

Darauf achten:

- [ ] Auf dem Hintergrund erscheinen oben links (rechts neben der Leiste) „Testordner“ und „test.txt“, der Ordner zuerst.

## 4. Neue Datei ohne Neustart

```
touch ~/Desktop/neu.md
```

- [ ] „neu.md“ erscheint nach höchstens ein bis zwei Sekunden, ohne Neustart.

## 5. Bedienen

- [ ] Einfachklick auf ein Symbol → es wird farbig markiert.
- [ ] Klick auf freie Fläche → Markierung verschwindet.
- [ ] Doppelklick auf „test.txt“ → öffnet sich im Standardprogramm; Doppelklick auf „Testordner“ → Dateimanager.
- [ ] Ein Fenster über die Symbole ziehen → das Fenster liegt **oben**, die Symbole darunter.

## 6. RAM nachher messen

Dieselben Befehle wie in Schritt 2 ausführen und die Zahlen vergleichen (Unterschied in MB notieren).

## 7. Wenn etwas nicht klappt: Logs

```
caelestia shell -l | tail -n 50
journalctl --user -b | grep -i quickshell | tail -n 30
```

Besonders auf Zeilen mit `DesktopIcons`, `OrchardConfig` oder `orchard.json` achten und sie mir schicken.

Steht dort eine Zeile wie `DesktopIcons.qml: …` (ein Fehler in der Symbol-Datei), fehlen **nur die Symbole**. Hintergrundbild, Leiste und Uhr müssen trotzdem da sein. Ist auch das Hintergrundbild weg, bitte unbedingt melden.

## 8. Rückweg

`~/.config/caelestia/orchard.json` gehört dir: Ist sie einmal da, überschreiben weder `dev/sync.sh` noch der Installer sie. Fehlt sie, wird sie mit den Standardwerten angelegt. Fehlt darin ein Schlüssel, gilt sein Standardwert.

In `~/.config/caelestia/orchard.json` `"enabled": false` setzen:

```
sed -i 's/"enabled": true/"enabled": false/' ~/.config/caelestia/orchard.json
```

Die Symbole verschwinden ohne Neustart. Falls nicht: `caelestia shell -k` und dann `caelestia shell -d`. Der nächste Sync stellt `true` **nicht** wieder her.
