import QtQuick
import qs.dienste

// Grund eines ganzen Fensters. Glas ist hier dichter als bei Flächen, damit lange Texte ruhig stehen.
// Ein Fenster kennt seine Lage auf dem Bildschirm nicht; es zeigt immer denselben Bildausschnitt.
Rectangle {
    id: wurzel
    color: Optik.glas ? "transparent" : Optik.grund
    Flaeche {
        visible: Optik.glas
        anchors.fill: parent
        radius: 0
        bildMass: Optik.bildMass.width > 56 ? Qt.size(56, 32) : Optik.bildMass
        schirmB: wurzel.width
        schirmH: wurzel.height
        deckung: Math.max(0.58, Math.min(0.97, Optik.deckung + 0.22))
    }
}
