# Speicher / Memory

**Ziel:** Das System nach dem Anmelden, ohne eigene Programme, braucht im Leerlauf höchstens 1,2 GB und mit allen
Flächen einmal geöffnet, offenem Dashboard und laufender Musik höchstens 1,8 GB. Zielrechner: Intel i3 (4 Kerne),
8 GB, Intel-Grafik, 1366×768.

**Goal:** after login, without your own apps, the system uses at most 1.2 GB when idle and at most 1.8 GB with every
panel opened once, the dashboard open and music playing.

## Messen / Measuring

```sh
dev/speicher.sh                              # Leerlauf → alle Flächen → Dashboard → nach dem Schließen
ORCHARD_MUSIK=~/Musik/lied.mp3 dev/speicher.sh   # dazu der Fall „höchstens“ (mpv spielt)
dev/speicher.sh jetzt                        # nur eine Momentaufnahme
sudo dev/speicher.sh jetzt                   # auch Systemdienste (journald …) sichtbar
```

Gezeigt werden `free -m` „benutzt“ und je Prozess PSS und RSS aus `/proc/<pid>/smaps_rollup`, dazu die Helfer, die
die Shell gestartet hat. PSS teilt gemeinsam genutzte Bibliotheken fair auf und ist darum für Summen besser; laufen
mehrere Quickshell-Prozesse (Apps, Test-Sitzungen), schwankt PSS mit ihnen – zum Vergleichen dann RSS nehmen.
`ORCHARD_WARTE_ZU` (Vorgabe 45 s) ist die Wartezeit nach dem Schließen.

It prints `free -m` "used" and PSS/RSS per process; compare RSS when other Quickshell processes run alongside.

## Ergebnis in der Test-VM / Results in the test VM

aarch64, sway, **Software-Grafik (llvmpipe)**, 1366×768, Shell allein gemessen (RSS in MB, PSS in Klammern):

| Zustand | vorher | nachher | gespart |
|---|---|---|---|
| Leerlauf | 551 (407) | 475 (324) | −76 (−83) |
| alle Flächen einmal geöffnet | 765 (586) | 670 (485) | −95 (−101) |
| höchstens: dazu Dashboard offen und Musik | 791 (602) | 710 (516) | −81 (−86) |
| 45 s nach dem Schließen | 682 (520) | 587 (427) | −95 (−93) |

`free -m` „benutzt“ sank im selben Lauf von 1712 auf 1643 MB (Leerlauf) und von 1996 auf 1877 MB (höchstens);
in der VM liefen dabei fremde Sitzungen mit, die Gesamtzahl ist darum nur als Unterschied aussagekräftig.

**Warum llvmpipe so viel braucht:** Mit dem Qt-Software-Renderer (ohne GL) braucht dieselbe Shell im Leerlauf nur
~100 MB PSS / 180 MB RSS und höchstens ~137 / 227 MB. Der Rest ist llvmpipe: Jedes Fenster bekommt einen eigenen
GL-Kontext mit Render-Thread und übersetzten Shadern, unter llvmpipe rund 18–23 MB je Fenster. Darum zählt in der VM
die Zahl der Fenster am meisten.

## Was geändert wurde / What changed

| Änderung | Wirkung (VM) |
|---|---|
| Alle Randfühler und heißen Ecken eines Bildschirms liegen in **einem** durchsichtigen Fenster (`module/raender/Raender.qml`, Maske lässt nur die Fühler durch) statt in bis zu sieben | Leerlauf −82 MB PSS |
| Geschlossene Flächen werden nach 30 s samt Fenster freigegeben (`shell.qml`, Einstellung `leistung.freigeben`: 10 s / 30 s / 2 min / behalten). Getipptes im Assistenten, laufende Bilder-Downloads und der letzte Dashboard-Reiter bleiben erhalten | nach dem Schließen −11 MB; beim Wiederöffnen wächst der Speicher nicht mehr (behalten: +25 MB je Runde) |
| Xwayland abschaltbar (`leistung.xwayland`, System → Leistung). Hyprland 0.57 startet Xwayland immer gleich mit, nicht erst beim ersten X11-Programm (`CXWaylandServer::create` startet es im ersten Leerlauf der Ereignisschleife) | −17 MB PSS (VM), auf x86 mit glamor eher 40–60 MB |
| journald begrenzt: `/etc/systemd/journald.conf.d/orchard.conf` (`SystemMaxUse=100M`, `SystemMaxFileSize=16M`, `RuntimeMaxUse=32M`), sichtbar über sudo im Installer, beim Entfernen wieder weg | journald hält seine Dateien eingeblendet (VM: 44 MB Seitencache bei 120 MB Journal); kleinere Dateien = weniger |

Neues Fenster seit Welle 9: `module/sperre/SperreAnpassen.qml` (Sperrbildschirm anpassen) liegt in einem
`LazyLoader`, der nur aktiv ist, solange man die Sperre bearbeitet – beim Start und im Leerlauf kostet es nichts.
/ New window since wave 9: the lock-screen editor is loaded lazily, only while editing.

Geprüft und **nicht** übernommen, weil ohne messbaren Gewinn: Mitteilungs-Banner und Pegel-Anzeige erst bei Bedarf
laden (danach blieben genauso ~23 MB), `MALLOC_ARENA_MAX=2` und feste `MALLOC_*`-Schwellen (±1 MB).
Bilder werden schon überall mit `sourceSize` geladen, das Glas teilt sich eine kleine Textur je Fenster, Dienste
fragen nur, solange jemand zuschaut.

## Dauerhaft laufende Prozesse von Orchard / Long-running Orchard processes

| Prozess | warum |
|---|---|
| `qs -c orchard` (die Shell) | Leiste, Dock, Hintergrund, Widgets, Fühler, Mitteilungen, Sperre, Polkit |
| `orchard-start` (bash, ~3 MB) | startet die Shell nach einem Absturz neu |
| `orchard-vor-dem-schlafen` mit `systemd-inhibit`, `sleep`, `gdbus monitor` (zusammen ~3 MB PSS) | sperrt den Bildschirm, bevor der Rechner schläft |
| `cava` (~8 MB) | nur solange Musik spielt und das Lichtband oder der Equalizer zu sehen ist |
| `orchard-agent` | per Socket, startet erst bei Bedarf |
| `orchard-weckwort` | nur, wenn eingeschaltet (Vorgabe aus) |
| `orchard-ki-tunnel`, `orchard-netzordner@…` | nur, wenn eingerichtet |
| `orchard-waechter.timer`, `orchard-ki-waechter.timer` | Zeitgeber, der Dienst läuft jeweils kurz |

## Abschätzung für den Acer / Estimate for the Acer (x86, Intel graphics)

Auf echter Intel-Grafik (Mesa iris) kostet ein Fenster nur wenige MB statt ~20 MB, Texturen und Bildpuffer liegen
als Grafikspeicher (GEM) im RAM, aber nicht im Prozess. Grob: Shell 230–270 MB RSS im Leerlauf (QML ~180 MB +
Treiber und 5 Fenster), höchstens 300–350 MB; Hyprland 100–150 MB; Xwayland 40–60 MB (abschaltbar);
pipewire + wireplumber ~25 MB; Portale ~40 MB; NetworkManager, polkit, dbus, systemd ~50 MB; journald (begrenzt)
~10–20 MB; Kernel ~150–250 MB. Zusammen **etwa 0,7–0,9 GB im Leerlauf** und **etwa 1,0–1,2 GB höchstens**
(mit mpv; mit Musik über YouTube kommt yt-dlp kurz mit 60–100 MB dazu). Beides liegt unter dem Ziel; nachmessen mit
`dev/speicher.sh` auf dem Gerät selbst.

Roughly 0.7–0.9 GB idle and 1.0–1.2 GB at most on the Acer – both within the goal. Verify on the device with
`dev/speicher.sh`.

## Weitere Möglichkeiten / Further options

- Render-Schleife `basic` (`QSG_RENDER_LOOP=basic`): in der VM −33 MB, aber alle Fenster zeichnen dann im
  Hauptthread; nicht übernommen, weil Animationen auf dem i3 ruckeln könnten. Erst auf echter Hardware prüfen.
- Widgets im Fenster des Hintergrunds zeichnen statt in einem eigenen bildschirmgroßen Fenster: in der VM etwa
  −30 MB, aber ein Umbau (Ziehen, Tastatur, Ebenen).
