pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Farben und Maße des gemeinsamen Programmrahmens (AppFenster), alles aus Optik abgeleitet.
Singleton {
    // Deckende Inhaltsfläche: dunkel ein Hauch heller als der Grund, hell fast weiß.
    readonly property color inhalt: Optik.dunkel ? Qt.tint(Optik.grund, Qt.rgba(1, 1, 1, 0.035)) : Qt.tint(Optik.grund, Qt.rgba(1, 1, 1, 0.7))
    // Seitenleiste ohne Glas: dunkel etwas heller, hell etwas grauer als der Inhalt.
    readonly property color leiste: Optik.dunkel ? Qt.tint(Optik.glasGrund, Qt.rgba(1, 1, 1, 0.07)) : Qt.tint(Optik.glasGrund, Qt.rgba(0, 0, 0, 0.025))
    // Erhobene, deckende Karte (Einrichtung, Dialoge) auf der Inhaltsfläche.
    readonly property color karte: Optik.dunkel ? Qt.tint(Optik.grund, Qt.rgba(1, 1, 1, 0.08)) : Qt.tint(Optik.grund, Qt.rgba(1, 1, 1, 0.95))
    readonly property int leiste_: 220
    readonly property int werkzeug: 52
    readonly property int rand: 24
}
