import QtQuick
import qs.dienste
import qs.bausteine

// Kleine Tastenkappe mit Erklärung daneben.
Item {
    id: wurzel

    property string taste: ""
    property string text: ""
    property bool klickbar: false
    signal geklickt

    implicitWidth: kappe.width + wort.implicitWidth + (klickbar ? 16 : 6)
    implicitHeight: 26

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        visible: wurzel.klickbar && maus.containsMouse
        color: Optik.beruehrt
    }
    Rectangle {
        id: kappe
        x: wurzel.klickbar ? 4 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(20, zeichen.implicitWidth + 12)
        height: 20
        radius: 7
        color: Optik.erhoben
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: zeichen
            anchors.centerIn: parent
            text: wurzel.taste
            groesse: Optik.klein
            font.weight: Font.DemiBold
        }
    }
    Schrift {
        id: wort
        anchors {
            left: kappe.right
            leftMargin: 6
            verticalCenter: parent.verticalCenter
        }
        text: wurzel.text
        leise: true
        groesse: Optik.klein
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        enabled: wurzel.klickbar
        hoverEnabled: true
        onClicked: wurzel.geklickt()
    }
}
