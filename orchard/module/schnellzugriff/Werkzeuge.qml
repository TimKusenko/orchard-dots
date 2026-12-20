pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.dienste

// Was die Kacheln außer den Diensten noch brauchen: kleine Programme, Aufnahme, Bildwechsel, Tastaturbelegung.
Singleton {
    id: wurzel

    property var _da: []
    function hat(programm) {
        return _da.indexOf(programm) >= 0;
    }
    function uhr(s) {
        const z = n => String(n).padStart(2, "0");
        return (s >= 3600 ? Math.floor(s / 3600) + ":" + z(Math.floor(s / 60) % 60) : Math.floor(s / 60)) + ":" + z(s % 60);
    }
    Process {
        running: true
        command: ["sh", "-c", "for p in wf-recorder hyprpicker; do command -v $p >/dev/null && echo $p; done"]
        stdout: StdioCollector {
            onStreamFinished: wurzel._da = text.split("\n")
        }
    }

    // Erst die Fläche zu, dann das Programm: sonst ist sie mit auf dem Foto.
    property var _befehl: []
    function danach(befehl) {
        _befehl = befehl;
        Flaechen.schliesse();
        warte.restart();
    }
    Timer {
        id: warte
        interval: Bewegung.schliessen + 120
        onTriggered: Quickshell.execDetached(wurzel._befehl)
    }

    // Bildschirm aufnehmen
    readonly property bool nimmtAuf: rekorder.running
    property string _ziel: ""
    function aufnahmeUm() {
        if (rekorder.running) {
            rekorder.signal(2); // wie Strg+C: schreibt die Datei sauber zu Ende
            return;
        }
        rekorder.schirm = Flaechen.bildschirm;
        Flaechen.schliesse();
        los.restart();
    }
    Timer {
        id: los
        interval: Bewegung.schliessen + 120
        onTriggered: rekorder.running = true
    }
    Process {
        id: rekorder
        property string schirm: ""
        command: ["sh", "-c", 'd="$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")"; mkdir -p "$d"; z="$d/$(date +%Y-%m-%d_%H-%M-%S).mp4"; echo "$z"; exec wf-recorder ${1:+-o "$1"} -f "$z" >/dev/null 2>&1', "sh", schirm]
        stdout: SplitParser {
            onRead: z => wurzel._ziel = z
        }
        onExited: rc => Quickshell.execDetached(["notify-send", "-a", "Orchard", "-i", "video-x-generic", rc === 0 || rc === 130 ? Sprache.t("Aufnahme gespeichert", "Recording saved") : Sprache.t("Aufnahme fehlgeschlagen", "Recording failed"), wurzel._ziel])
    }

    // Nächstes Hintergrundbild aus dem Ordner
    readonly property string bildName: Bild.gewaehlt === "" ? Sprache.t("Mitgeliefertes Bild", "Built-in picture") : Bild.gewaehlt.split("/").pop().replace(/\.[^.]+$/, "")
    function naechstesBild() {
        bilder.running = true;
    }
    Process {
        id: bilder
        command: ["find", "-L", Bild.pfad(Einstellungen.wert("bild.ordner", "~/Pictures/Wallpapers")), "-maxdepth", "4", "-type", "f", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-not", "-path", "*/.*"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").filter(p => p !== "").sort();
                if (l.length === 0)
                    return;
                Bild.kaputt = "";
                Einstellungen.setze("bild.datei", l[(l.indexOf(Bild.gewaehlt) + 1) % l.length]);
            }
        }
    }

    // Tastaturbelegung
    property string belegung: ""
    property int belegungen: 1
    function naechsteBelegung() {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
    }
    Process {
        id: tastaturen
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const t = JSON.parse(text).keyboards, h = t.find(k => k.main) ?? t[0];
                    wurzel.belegungen = h.layout.split(",").length;
                    wurzel.belegung = h.active_keymap;
                } catch (e) {} // kein Hyprland: die Kachel bleibt aus
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "activelayout" || e.name === "configreloaded")
                tastaturen.running = true;
        }
    }
}
