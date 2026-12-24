import QtQuick
import qs.dienste

// Grund der Seitenleiste im Programmrahmen: mit Glas leicht durchscheinend, sonst eine eigene,
// leicht abgesetzte Fläche mit feiner Kante. schirmB/schirmH: Größe des Fensters (für den Bildausschnitt).
Item {
    id: wurzel

    property real schirmB: 1040
    property real schirmH: 680
    property real ortX: x // Lage im Fenster
    property real ortY: y
    readonly property real radius: Optik.kartenRundung + 2

    Flaeche {
        anchors.fill: parent
        visible: Optik.glas
        radius: wurzel.radius
        ortX: wurzel.ortX
        ortY: wurzel.ortY
        schirmB: wurzel.schirmB
        schirmH: wurzel.schirmH
        bildMass: Optik.bildMass.width > 56 ? Qt.size(56, 32) : Optik.bildMass
        deckung: Math.max(0.68, Math.min(0.92, Optik.deckung + 0.2)) // leicht durchscheinend
    }
    Rectangle {
        anchors.fill: parent
        visible: !Optik.glas
        radius: wurzel.radius
        color: Rahmen.leiste
        border.width: 1
        border.color: Optik.kartenLinie
    }
}
