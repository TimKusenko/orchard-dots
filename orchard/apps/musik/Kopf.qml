import QtQuick
import qs.dienste
import qs.bausteine

// Überschrift einer Seite; rechts Platz für Knöpfe (Sortierung u. Ä.).
Item {
    id: wurzel

    property string titel: ""
    property string zusatz: ""
    default property alias rechts: reihe.data

    height: 52
    Schrift {
        id: name
        anchors.left: parent.left
        anchors.bottom: parent.verticalCenter
        anchors.bottomMargin: -10
        text: wurzel.titel
        groesse: Optik.gross + 13
        font.weight: Font.Bold
    }
    Schrift {
        anchors.left: name.right
        anchors.leftMargin: 10
        anchors.baseline: name.baseline
        text: wurzel.zusatz
        leise: true
    }
    Row {
        id: reihe
        anchors.right: parent.right
        anchors.verticalCenter: name.verticalCenter
        spacing: 6
    }
}
