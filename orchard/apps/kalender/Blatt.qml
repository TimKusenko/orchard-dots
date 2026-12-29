import QtQuick
import qs.dienste
import qs.bausteine

// Blatt über dem Inhalt (Termin, Konto, Import …): dunkler Schleier, Karte in der Mitte, Esc schließt.
FocusScope {
    id: wurzel

    property string titel: ""
    property real breite: 460
    default property alias inhalt: spalte.data
    property alias knoepfe: reihe.data
    property alias ueber: ueberlage.data // über der Karte, nicht abgeschnitten (z. B. Datumswahl)
    property bool offen: false
    signal geschlossen

    function auf() {
        offen = true;
        forceActiveFocus();
    }
    function zu() {
        offen = false;
        geschlossen();
    }
    anchors.fill: parent
    visible: schleier.opacity > 0.01
    z: 200
    Keys.onEscapePressed: zu()

    Rectangle {
        id: schleier
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.4)
        opacity: wurzel.offen ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: wurzel.zu()
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        id: karte
        anchors.centerIn: parent
        anchors.verticalCenterOffset: wurzel.offen ? 0 : 16
        width: Math.min(wurzel.breite, parent.width - 32)
        height: Math.min(parent.height - 32, kopf.height + flick.contentHeight + reihe.height + 60)
        radius: Optik.rundung * 0.8
        color: Optik.dunkel ? "#23252b" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        opacity: schleier.opacity
        Behavior on anchors.verticalCenterOffset {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
        }
        Schrift {
            id: kopf
            x: 22
            y: 18
            width: parent.width - 44
            text: wurzel.titel
            groesse: Optik.gross + 4
            font.weight: Font.Bold
            height: text !== "" ? 26 : 0
        }
        Flickable {
            id: flick
            x: 22
            y: kopf.y + kopf.height + 12
            width: parent.width - 44
            height: parent.height - y - reihe.height - 30
            contentHeight: spalte.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                width: flick.width
                spacing: 10
            }
        }
        Row {
            id: reihe
            anchors.right: parent.right
            anchors.rightMargin: 22
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            spacing: 8
            height: 34
        }
    }
    Item {
        id: ueberlage
        anchors.fill: parent
        z: 10
    }
}
