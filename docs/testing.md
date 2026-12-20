# Orchard auf echter Hardware testen

Der Installer sichert `~/.config` und legt Ersetztes nur zur Seite. Trotzdem gilt: zuerst auf einem Rechner testen, den du neu aufsetzen könntest.

Wenn der Desktop nicht erscheint: `Strg+Alt+F3` öffnet immer eine Text-Konsole. Dort anmelden und `bash ~/.local/share/orchard-dots-backup/uninstall.sh` starten.

## Checkliste

- [ ] Nach dem Neustart kommt der Login-Bildschirm. Ein falsches Passwort wird abgelehnt, das richtige öffnet den Desktop. `y` und `z` sind richtig herum.
- [ ] Leiste oben und Dock unten sind da. WLAN, Akku und Uhr stimmen.
- [ ] Maus an den oberen, linken und rechten Rand: Die Flächen gehen ohne Klick auf und schließen, wenn du weggehst.
- [ ] Übersicht → Wetter und Auslastung zeigen Werte, auch Temperatur und Grafik.
- [ ] `Super + Leertaste`: ein Programm, `12*7`, `:herz` und einen Dateinamen suchen.
- [ ] `Super + A`: WLAN verbinden (auch ein verstecktes), Bluetooth, Lautstärke, Helligkeit, Nachtlicht, Energieprofil, Flugmodus.
- [ ] `Super + C`: Schnellfragen zu Akku und Speicher antworten ohne Anbieter.
- [ ] `Super + W`: ein anderes Hintergrundbild wählen.
- [ ] `Super + I`: Optik umstellen (Schlicht, Weich, Glas, Glas Plus), hell und dunkel, Größe des Docks, eine andere Vorlage für die Leiste.
- [ ] `Super + L`: sperren und entsperren. Deckel zu und wieder auf: Der Bildschirm ist gesperrt.
- [ ] `Strg + Alt + Entf`: Neustart startet erst beim zweiten Druck.

## Wenn etwas nicht klappt

```
orchard-pruefen                              # zeigt, was fehlt
cat ~/.local/state/orchard/shell.log         # Meldungen der Oberfläche
hyprctl configerrors                         # Meldungen von Hyprland
free -h                                      # Speicher
```

Diese Ausgaben bitte mit ins [Issue](https://github.com/TimKusenko/orchard-dots/issues) kopieren, vorher private Angaben entfernen.

Erscheint nur der Login nicht, schaltet `sudo touch /etc/orchard-login/text` auf den einfachen Text-Login um.
