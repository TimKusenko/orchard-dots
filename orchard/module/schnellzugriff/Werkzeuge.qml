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

    // Bildschirm aufnehmen: orchard-aufnahme (wf-recorder) nimmt auf und zeigt die Steuerleiste;
    // ob gerade aufgenommen wird, steht in $XDG_RUNTIME_DIR/orchard-aufnahme.json.
    readonly property bool nimmtAuf: {
        try {
            return JSON.parse(aufnahmeZustand.text() || "{}").laeuft === true;
        } catch (e) {
            return false;
        }
    }
    function aufnahmeUm() {
        if (nimmtAuf)
            Quickshell.execDetached(["orchard-aufnahme", "stopp"]);
        else
            danach(["orchard-aufnahme", "video", "ganz"]);
        nachStart.restart();
    }
    // Die Datei entsteht erst mit der ersten Aufnahme: kurz nachsehen, solange es zählt (nicht im Leerlauf).
    Timer {
        id: nachStart
        interval: 15000
    }
    Timer {
        interval: 2000
        repeat: true
        running: wurzel.nimmtAuf || nachStart.running
        onTriggered: aufnahmeZustand.reload()
    }
    FileView {
        id: aufnahmeZustand
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/orchard-aufnahme.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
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
