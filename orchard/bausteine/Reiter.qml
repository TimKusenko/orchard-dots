import QtQuick
import qs.dienste

// Zeile in einer Seitenleiste.
Item {
    id: wurzel

    property string symbol: ""
    property string text: ""
    property string zusatz: ""
    property bool an: false
    signal gewaehlt

    height: 40
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTab
    Accessible.name: text
    Accessible.onPressAction: wurzel.gewaehlt()
    Keys.onReturnPressed: wurzel.gewaehlt()
    Keys.onSpacePressed: wurzel.gewaehlt()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: Math.min(height / 2, Optik.rundung * 0.6)
        color: wurzel.an ? Optik.akzent : maus.containsMouse ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)) : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt * 0.6
            }
        }
        Fokusring {
            an: wurzel.activeFocus
            rundung: parent.radius
            abstand: 0
        }
    }
    Symbol {
        id: bild
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        name: wurzel.symbol
        voll: wurzel.an
        color: wurzel.an ? Optik.aufAkzent : Optik.text
    }
    Schrift {
        anchors {
            left: bild.right
            right: neben.left
            leftMargin: 10
            rightMargin: 6
            verticalCenter: parent.verticalCenter
        }
        text: wurzel.text
        color: wurzel.an ? Optik.aufAkzent : Optik.text
    }
    Schrift {
        id: neben
        anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        text: wurzel.zusatz
        groesse: Optik.klein
        color: wurzel.an ? Optik.aufAkzent : Optik.leise
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            Klang.spiele("klick");
            wurzel.gewaehlt();
        }
    }
}
