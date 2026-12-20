import QtQuick
import qs.dienste
import qs.bausteine

// Kopf jeder Info: Symbol im Kreis, Überschrift, leise Zeile, rechts Platz für eine Bedienung.
Item {
    id: kopf

    property string symbol
    property string titel
    property string zeile
    property bool an: true
    default property alias rechts: platz.data

    height: 40
    Rectangle {
        id: kreis
        width: 40
        height: 40
        radius: Math.min(20, Optik.kartenRundung)
        color: kopf.an ? Optik.akzent : Optik.beruehrt
        Symbol {
            anchors.centerIn: parent
            name: kopf.symbol
            groesse: 22
            voll: true
            color: kopf.an ? Optik.aufAkzent : Optik.text
        }
    }
    Column {
        anchors {
            left: kreis.right
            leftMargin: 12
            right: platz.left
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 1
        Schrift {
            width: parent.width
            text: kopf.titel
            groesse: Optik.gross + 2
            font.weight: Font.Bold
        }
        Schrift {
            visible: text !== ""
            width: parent.width
            text: kopf.zeile
            leise: true
            groesse: Optik.klein
        }
    }
    Row {
        id: platz
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }
}
