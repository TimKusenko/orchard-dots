import QtQuick
import qs.dienste
import qs.bausteine

// Ein Ordner, gezeichnet statt als Schriftzeichen (das hat groß feine Nähte): Lasche und Körper in der
// Ordnerfarbe, auf Wunsch mit einem eigenen Symbol in einem dunkleren Ton der Farbe.
Item {
    id: wurzel

    property real groesse: 80
    property color farbe: Optik.akzent
    property string symbol: ""

    width: groesse * 0.82
    height: width * 0.78
    Rectangle {
        width: parent.width * 0.46
        height: parent.height * 0.4
        radius: parent.width * 0.08
        color: Qt.darker(wurzel.farbe, 1.22)
    }
    Rectangle {
        y: parent.height * 0.13
        width: parent.width
        height: parent.height * 0.87
        radius: parent.width * 0.09
        color: wurzel.farbe
        Symbol {
            visible: wurzel.symbol !== "" && wurzel.symbol !== "folder" && wurzel.groesse >= 40
            anchors.centerIn: parent
            anchors.verticalCenterOffset: parent.height * 0.04
            name: wurzel.symbol
            voll: true
            groesse: Math.round(wurzel.groesse * 0.3)
            color: Qt.darker(wurzel.farbe, 1.55)
        }
    }
}
