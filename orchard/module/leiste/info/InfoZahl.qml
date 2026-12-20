import QtQuick
import qs.dienste
import qs.bausteine

// Kleine Karte: leise Beschriftung, darunter der Wert.
Karte {
    id: karte
    property string symbol
    property string name
    property string wert
    height: 54
    Symbol {
        id: bild
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        name: karte.symbol
        groesse: 18
        color: Optik.akzent
    }
    Column {
        anchors {
            left: bild.right
            leftMargin: 9
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        spacing: 1
        Schrift {
            width: parent.width
            text: karte.name
            leise: true
            groesse: Optik.klein - 1
        }
        Schrift {
            width: parent.width
            text: karte.wert
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
        }
    }
}
