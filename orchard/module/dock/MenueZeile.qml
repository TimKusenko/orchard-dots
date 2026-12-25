import QtQuick
import qs.dienste
import qs.bausteine

// Eine Zeile im Menü: Symbol links, Text daneben.
Item {
    id: zeile

    property string symbol: ""
    property string text: ""
    property bool warnt: false
    property bool leise: false // z. B. minimierte Fenster
    property string rechts: "" // Symbol am rechten Rand (Haken, Pfeil)
    property real drehung: 0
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
        color: zeile.warnt ? Optik.warnung : zeile.leise ? Optik.leise : Optik.text
    }
    Schrift {
        anchors {
            left: bild.right
            right: parent.right
            leftMargin: 10
            rightMargin: zeile.rechts !== "" ? 34 : 12
            verticalCenter: parent.verticalCenter
        }
        text: zeile.text
        elide: Text.ElideRight
        color: zeile.warnt ? Optik.warnung : zeile.leise ? Optik.leise : Optik.text
    }
    Symbol {
        visible: zeile.rechts !== ""
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        name: zeile.rechts
        groesse: 16
        color: Optik.leise
        rotation: zeile.drehung
        Behavior on rotation {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.OutCubic
            }
        }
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
