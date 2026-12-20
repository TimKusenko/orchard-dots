import QtQuick
import qs.dienste
import qs.bausteine

// Kopf der Karten am Bildschirmrand: Symbol im Kreis, Name, Zustand, rechts ein Schalter.
Item {
    id: wurzel

    property string symbol
    property string text
    property string zeile: ""
    property bool an: false
    property bool schalterDa: false
    signal umgeschaltet(bool neu)
    signal gewaehlt

    implicitHeight: 38
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Keys.onReturnPressed: gewaehlt()
    Rectangle {
        anchors.fill: parent
        anchors.margins: -5
        radius: height / 2
        color: maus.containsMouse ? Optik.beruehrt : "transparent"
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.akzent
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
    Rectangle {
        id: kreis
        width: 38
        height: 38
        radius: 19
        color: wurzel.an ? Optik.akzent : Optik.beruehrt
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: 20
            voll: wurzel.an
            color: wurzel.an ? Optik.aufAkzent : Optik.text
        }
    }
    Column {
        anchors {
            left: kreis.right
            right: schalter.visible ? schalter.left : parent.right
            leftMargin: 10
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        Schrift {
            width: parent.width
            text: wurzel.text
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: wurzel.zeile
            leise: true
            groesse: Optik.klein
        }
    }
    Schalter {
        id: schalter
        visible: wurzel.schalterDa
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        an: wurzel.an
        name: wurzel.text
        onUmgeschaltet: neu => wurzel.umgeschaltet(neu)
    }
}
