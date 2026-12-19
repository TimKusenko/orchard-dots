# Orchard auf echter Hardware testen

Prüfliste für Desktop-Symbole und Apple-Stil auf einem laufenden Arch Linux. Bisher ist Orchard nur mit automatischen Tests auf macOS geprüft, nicht auf einem echten Arch-Rechner. Jede Rückmeldung hilft also. Am besten ein Gerät nehmen, auf dem nichts Wichtiges liegt. Blöcke der Reihe nach ins Terminal kopieren.

Passt etwas nicht, bitte ein [Issue](https://github.com/TimKusenko/orchard-dots/issues) öffnen: mit Nummer des Schritts, Ausgabe und Gerät (Prozessor, Grafik, Arbeitsspeicher). Vorher Persönliches aus Logs und Fotos entfernen.

*This checklist is in German. English overview: [README](../README.md).*

## 0. Sicher testen (zuerst lesen)

Zum Abhaken, der Reihe nach:

1. [ ] **Notausgang merken:** Strg+Alt+F3 öffnet die Text-Konsole (dort anmelden wie sonst). Startet Arch gar nicht mehr richtig, hilft der Ersatzkernel `linux-lts` im Bootmenü. Prüfen, ob er installiert ist:

   ```
   pacman -Q linux-lts
   ```

   Steht dort „wurde nicht gefunden“ / „was not found“, diesen Punkt einfach überspringen. (Nachrüsten ginge mit `sudo pacman -S linux-lts`, braucht danach aber noch einen eigenen Booteintrag – für den Test nicht nötig, die Text-Konsole reicht.)
2. [ ] **Orchard holen:**

   ```
   git clone https://github.com/TimKusenko/orchard-dots.git ~/.local/share/orchard-dots
   ```

3. [ ] **Probelauf** (zeigt nur an, ändert nichts):

   ```
   bash ~/.local/share/orchard-dots/install.sh --dry-run
   ```

4. [ ] **Browser schließen, dann installieren.** Vorher wird `~/.config` automatisch komplett gesichert. Die allererste Sicherung heißt `komplett-ursprung-<Zeitpunkt>.tar.gz` (Stand vor Orchard) und wird nie gelöscht; von den späteren (`komplett-<Zeitpunkt>.tar.gz`) bleiben die 3 neuesten. Alle liegen in `~/.local/share/orchard-dots-backup/`, zusammen mit einer Kopie von `zuruecksetzen.sh`:

   ```
   bash ~/.local/share/orchard-dots/install.sh
   ```

5. [ ] **Abmelden und wieder anmelden**, dann die Schritte 1–9 unten.
6. [ ] **Wenn etwas kaputt ist:** Browser schließen (falls offen), Strg+Alt+F3, anmelden, dann:

   ```
   bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh
   reboot
   ```

   Das holt den Stand von vor Orchard (den Ursprung) zurück. Vorher zeigt es alle Sicherungen und markiert die verwendete; `--dry-run` zeigt nur an. Den Stand vor der letzten Installation statt des Ursprungs holt `… zuruecksetzen.sh --neueste`. Nichts wird gelöscht: der kaputte Stand liegt danach in `~/.config.vor-zuruecksetzen-<Zeitpunkt>`.

   Zurückgesetzt werden nur `~/.config` und die Shell-Startdateien (`~/.bashrc`, `~/.bash_profile`, `~/.profile`, `~/.zshrc`). Pakete, `~/.local/share` und die Login-Shell bleiben. Die Login-Shell zurück auf bash: `chsh -s /bin/bash`.
7. [ ] **Nur die Orchard-Teile entfernen (sanfter):** `bash ~/.local/share/orchard-dots/uninstall.sh`.
   Unterschied: `uninstall.sh` entfernt nur, was Orchard verteilt hat (Caelestias Einrichtung bleibt). Dateien, die die Caelestia-CLI selbst erzeugt (z. B. Farben für GTK, Qt und Terminals), schreibt sie dabei neu; sie sind danach nicht Byte für Byte wie vorher. `zuruecksetzen.sh` holt den kompletten alten Stand von `~/.config` zurück, also auch vor `caelestia install`.

## 1. Neuen Stand holen

Nur nötig, wenn sich seit der Installation etwas geändert hat:

```
git -C ~/.local/share/orchard-dots pull --ff-only && bash ~/.local/share/orchard-dots/install.sh
```

Wer mitentwickelt, nimmt stattdessen den Live-Sync vom Entwicklungsrechner aus (im Repo, `mein-pc` ist der SSH-Alias des Testgeräts): `ORCHARD_TARGET=mein-pc: dev/sync.sh`.

Danach auf dem Testgerät die Shell sauber beenden und neu starten:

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

Besonders auf Zeilen mit `DesktopIcons`, `OrchardConfig` oder `orchard.json` achten; sie gehören mit ins Issue.

Steht dort eine Zeile wie `DesktopIcons.qml: …` (ein Fehler in der Symbol-Datei), fehlen **nur die Symbole**. Hintergrundbild, Leiste und Uhr müssen trotzdem da sein. Ist auch das Hintergrundbild weg, bitte unbedingt melden.

## 8. Rückweg

`~/.config/caelestia/orchard.json` gehört dir: Ist sie einmal da, überschreiben weder `dev/sync.sh` noch der Installer sie. Fehlt sie, wird sie mit den Standardwerten angelegt. Fehlt darin ein Schlüssel, gilt sein Standardwert.

In `~/.config/caelestia/orchard.json` `"enabled": false` setzen:

```
sed -i 's/"enabled": true/"enabled": false/' ~/.config/caelestia/orchard.json
```

Die Symbole verschwinden ohne Neustart. Falls nicht: `caelestia shell -k` und dann `caelestia shell -d`. Der nächste Sync stellt `true` **nicht** wieder her.

## 9. Apple-Stil ansehen

Ob der Stil gut aussieht, lässt sich nur auf dem Gerät beurteilen; die Tests prüfen nur die Dateien. Alles im laufenden Desktop ausführen, nicht in der Text-Konsole.

Lief die Installation in der Text-Konsole, ist der erste Befehl Pflicht: Erst im Desktop bekommen die Fensterrahmen die neuen Farben.

```
~/.local/bin/orchard-style apple --dunkel
```

Zuerst die Farben. Orchard nutzt als Schema-Namen einen absoluten Pfad. Das ist bei der Caelestia-CLI nicht dokumentiert und bisher nur am Quelltext geprüft. Klappt hier etwas nicht, bitte unbedingt melden (zurück: `~/.local/bin/orchard-style standard`).

- [ ] Der Befehl endet mit „Stil apple ist aktiv“, ohne „Hinweis:“. Die Fensterrahmen haben die neue Farbe.
- [ ] Hintergrundbild über den Launcher wechseln: Das Bild wechselt, die Farben bleiben, keine Fehlermeldung.
- [ ] In den Einstellungen der Shell zwischen hell und dunkel umschalten: geht in beide Richtungen.
- [ ] Im Launcher ein anderes Farbschema wählen: geht. Danach `~/.local/bin/orchard-style apple --dunkel`: Apple-Farben sind wieder da.

Dann Schrift und Form:

```
~/.local/bin/orchard-style --liste
fc-match Inter
hyprctl -i 0 configerrors
```

- [ ] `--liste` zeigt `apple (aktiv, …)`, `fc-match` nennt eine Inter-Datei, `configerrors` ist leer.
- [ ] Die Shell meldet **kein** „Config loaded with … issues“ / „Failed to parse“.
- [ ] Schrift in Leiste, Launcher und Dashboard ist Inter. Nirgends Kästchen, auch nicht bei den Arbeitsflächen; Uhr und Datum passen in die Leiste.
- [ ] Rahmen ist schmaler, Ecken von Rahmen, Feldern und Fenstern wirken stimmig.
- [ ] Felder (Launcher, Dashboard) gleiten ohne Nachfedern auf.
- [ ] Glas: Hintergrund schimmert weich durch, Text bleibt gut lesbar – auch vor einem hellen und einem bunten Bild.

Hell:

```
~/.local/bin/orchard-style apple --hell
```

- [ ] Shell, Dateimanager und ein neues Terminal sind hell und gut lesbar. Blaue Knöpfe haben weiße Schrift (im dunklen Modus sehr dunkle, wegen des Kontrasts).

Flüssigkeit (jede Stufe ein paar Minuten benutzen, Launcher und Arbeitsflächen schnell wechseln):

```
~/.local/bin/orchard-style apple --leistung sparsam
~/.local/bin/orchard-style apple --leistung normal
~/.local/bin/orchard-style apple --leistung schoen
```

- [ ] `normal` ruckelt nicht. Sonst bei `sparsam` bleiben und es melden.
- [ ] Bei `sparsam` sind Glas, Weichzeichner und Schatten wirklich weg.

Zurück:

```
~/.local/bin/orchard-style standard
```

- [ ] Alles sieht aus wie vor dem Stil (Schrift, Farben, Fenster). Danach wieder `orchard-style apple`, falls er gefällt.

## 10. Menüleiste, Dock, Karussell

- [ ] Oben liegt die Menüleiste, links ist Caelestias Leiste weg. Fenster und Desktop-Symbole beginnen darunter.
- [ ] Das Frucht-Symbol öffnet das Menü, ein zweiter Klick schließt es. Jeder Menüpunkt tut, was er sagt.
- [ ] Die Symbole rechts öffnen Caelestias Bereiche. Auch wenn gerade einer offen ist, reagiert die Leiste auf Klicks.
- [ ] Dock: Symbole vergrößern sich ohne Ruckeln unter der Maus. Klick startet oder holt nach vorne, Rechtsklick öffnet das Menü direkt über dem Symbol.
- [ ] Im Vollbild (Video) sind Leiste und Dock weg.
- [ ] Einstellungen → Orchard: jeden Schalter einmal umlegen, es wirkt sofort und bleibt nach dem Abmelden.
- [ ] Karussell: blättern, tippen, Eingabe. Der Übergang läuft flüssig. Einstellung „Zufällig“ mehrmals ausprobieren.

## 11. Serpantinum

```
~/.local/bin/orchard-shell serpantinum
```

- [ ] Es fragt nach, lädt, und danach erscheint Serpantinum statt Orchard. Keine zweite Leiste.
- [ ] Super+D (Launcher), Super+H (Einstellungen), Super+Eingabe (Terminal), Lautstärke- und Helligkeitstasten gehen.
- [ ] Super+L sperrt, und das eigene Passwort entsperrt wieder. **Vorher** wissen, wie man mit Strg+Alt+F3 in die Text-Konsole kommt.
- [ ] Super+Strg+Alt+O bringt Orchard mit allen gewohnten Tasten zurück.
- [ ] Mit Serpantinum ab- und wieder anmelden: Serpantinum kommt wieder.
- [ ] RAM in beiden vergleichen (Abschnitt 2).

Klappt etwas nicht: `cat ~/.local/state/orchard/serpantinum.log`
