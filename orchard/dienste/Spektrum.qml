pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Klangbalken aus cava (32 Werte 0…1) und ein gemeinsamer Takt für alles, was sich zur Musik bewegt.
// cava läuft nur, solange jemand die Balken sieht (zuschauer) und Musik spielt; höchstens 30 Bilder/s.
// Wer nur den Takt braucht (Welle der Zeitleiste), meldet sich als takter an. Fehlt cava: ruhiger Ersatz.
Singleton {
    id: wurzel

    property int zuschauer: 0
    property int takter: 0
    property bool eigene: false // ein eigener Player spielt, der nicht über MPRIS spricht
    readonly property bool spielt: (Medien.laeuft || eigene) && Bewegung.an && !Flaechen.gesperrt
    readonly property bool laeuft: zuschauer > 0 && spielt
    property bool fehlt: false
    property var werte: _leer()
    property real zeit: 0 // Sekunden, wächst nur, solange etwas läuft
    property real _letzte: 0

    function _leer() {
        return new Array(32).fill(0);
    }
    function _tick() {
        const j = Date.now();
        zeit += Math.min(0.1, _letzte > 0 ? (j - _letzte) / 1000 : 0.033);
        _letzte = j;
    }

    Process {
        id: cava
        running: wurzel.laeuft && !wurzel.fehlt
        command: ["cava", "-p", Quickshell.shellPath("module/musik/cava.conf")]
        property real start: 0
        onRunningChanged: if (running)
            start = Date.now()
        onExited: code => {
            // Sofort wieder weg (nicht installiert, kein Ton-Server): nicht immer neu versuchen.
            if (code !== 0 && Date.now() - start < 1500)
                wurzel.fehlt = true;
        }
        stdout: SplitParser {
            onRead: z => {
                const t = z.split(";");
                if (t.length < 32)
                    return;
                const w = new Array(32);
                for (let i = 0; i < 32; i++)
                    w[i] = Math.min(1, (parseInt(t[i]) || 0) / 1000);
                wurzel.werte = w;
                wurzel._tick();
            }
        }
    }
    // Takt ohne cava (fehlt, oder nur die Welle ist zu sehen); der Ersatz wogt ruhig.
    Timer {
        interval: 33
        repeat: true
        running: wurzel.spielt && (wurzel.takter > 0 || wurzel.zuschauer > 0) && !cava.running
        onRunningChanged: wurzel._letzte = 0
        onTriggered: {
            wurzel._tick();
            if (wurzel.zuschauer > 0 && wurzel.fehlt) {
                const t = wurzel.zeit, w = new Array(32);
                for (let i = 0; i < 32; i++)
                    w[i] = 0.18 + 0.14 * Math.sin(t * 1.3 + i * 0.45) * Math.sin(t * 0.7 - i * 0.2);
                wurzel.werte = w;
            }
        }
    }
    // Zur Ruhe: Balken fallen sanft auf null.
    Timer {
        interval: 50
        repeat: true
        running: !wurzel.laeuft && wurzel.werte.some(v => v > 0.01)
        onTriggered: wurzel.werte = wurzel.werte.map(v => v < 0.02 ? 0 : v * 0.7)
    }
}
