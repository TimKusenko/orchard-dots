pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Nächste Termine und Tage mit Terminen für Kalender-Karte und Widget. Fragt orchard-kalender nur,
// solange jemand zuschaut (gebraucht), und neu, wenn sich etwas geändert hat (der Plan wird bei
// jeder Änderung neu geschrieben) oder ein neuer Tag beginnt.
Singleton {
    id: wurzel

    property int gebraucht: 0 // Karten zählen sich hier an und ab
    property var termine: []
    property var tage: ({})
    property var zahl: ({}) // Termine je Tag ("2026-12-24": 2)
    property var faellig: ({}) // offene Erinnerungen je Fälligkeitstag
    property int aufgabenHeute: 0
    property bool geladen: false

    function lade() {
        if (gebraucht > 0)
            frage.running = true;
    }
    onGebrauchtChanged: if (gebraucht > 0 && !geladen)
        lade()

    Process {
        id: frage
        command: ["orchard-kalender", "ueberblick"]
        environment: ({ ORCHARD_LANG: Sprache.deutsch ? "de" : "en" })
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(text);
                    if (o.termine) {
                        wurzel.termine = o.termine;
                        wurzel.tage = o.tage ?? {};
                        wurzel.zahl = o.zahl ?? {};
                        wurzel.faellig = o.faellig ?? {};
                        wurzel.aufgabenHeute = o.aufgabenHeute ?? 0;
                        wurzel.geladen = true;
                    }
                } catch (e) {}
            }
        }
    }
    FileView {
        path: wurzel.gebraucht > 0 ? Einstellungen.zustandOrdner + "/erinnerungen.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: wurzel.lade()
    }
    SystemClock {
        id: uhr
        precision: SystemClock.Hours
        enabled: wurzel.gebraucht > 0
        onDateChanged: wurzel.lade()
    }
    // Termine, die gerade vorbei sind, fallen heraus.
    Timer {
        interval: 5 * 60000
        repeat: true
        running: wurzel.gebraucht > 0
        onTriggered: wurzel.lade()
    }
}
