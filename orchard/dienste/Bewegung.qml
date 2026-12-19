pragma Singleton

import QtQuick
import Quickshell

// Dauer und Kurven. bewegung.tempo: 1 = normal, 2 = doppelt so schnell, 0 = aus.
Singleton {
    readonly property real tempo: Math.max(0, Einstellungen.wert("bewegung.tempo", 1))
    readonly property bool an: tempo > 0
    readonly property int oeffnen: an ? Math.round(420 / tempo) : 0
    readonly property int schliessen: an ? Math.round(170 / tempo) : 0
    readonly property int effekt: an ? Math.round(180 / tempo) : 0
    readonly property int versatz: an ? Math.round(28 / tempo) : 0
    // Leichtes Überschwingen beim Öffnen, ruhiges Ende beim Schließen.
    readonly property var federnd: [0.34, 1.28, 0.36, 1, 1, 1]
    readonly property var ruhig: [0.3, 0, 0.8, 0.15, 1, 1]
    readonly property var weich: [0.2, 0.8, 0.2, 1, 1, 1]
}
