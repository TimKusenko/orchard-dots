import QtQuick
import qs.dienste
import qs.bausteine

// Eine Zeile im Menü: Symbol links, Text daneben.
Item {
    id: zeile

    property string symbol: ""
    property string text: ""
    property bool warnt: false
    signal gedrueckt

    implicitHeight: 34
    Accessible.role: Accessible.MenuItem
    Accessible.name: text
    Accessible.onPressAction: zeile.gedrueckt()
    Rectangle {
        anchors.fill: parent
        radius: Math.min(height / 2, Optik.kartenRundung)
        color: !maus.containsMouse ? "transparent" : zeile.warnt ? Qt.alpha(Optik.warnung, 0.28) : Optik.beruehrt
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
    }
    Symbol {
        id: bild
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        name: zeile.symbol
        groesse: 17
        color: zeile.warnt ? Optik.warnung : Optik.text
    }
    Schrift {
        anchors {
            left: bild.right
            right: parent.right
            leftMargin: 10
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        text: zeile.text
        color: zeile.warnt ? Optik.warnung : Optik.text
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            Klang.spiele("klick");
            zeile.gedrueckt();
        }
    }
}
