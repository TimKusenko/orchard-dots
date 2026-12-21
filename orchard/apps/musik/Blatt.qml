import QtQuick
import qs.dienste
import qs.bausteine

// Blatt über dem Fenster für kurze Formulare. Esc schließt.
FocusScope {
    id: wurzel

    property string titel: ""
    property int breite: 520
    default property alias inhalt: spalte.data

    function auf() {
        visible = true;
        forceActiveFocus();
    }
    function zu() {
        visible = false;
    }
    anchors.fill: parent
    visible: false
    z: 70
    Keys.onEscapePressed: zu()

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.42)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: wurzel.zu()
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(wurzel.breite, parent.width - 32)
        height: Math.min(parent.height - 32, spalte.implicitHeight + 84)
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        MouseArea {
            anchors.fill: parent
        }
        Schrift {
            id: name
            x: 22
            y: 20
            width: parent.width - 80
            text: wurzel.titel
            groesse: Optik.gross + 6
            font.weight: Font.Bold
        }
        Knopf {
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 14
            width: 34
            height: 34
            flach: true
            symbol: "close"
            Accessible.name: Sprache.t("Schließen", "Close")
            onGedrueckt: wurzel.zu()
        }
        Flickable {
            x: 22
            y: 64
            width: parent.width - 44
            height: parent.height - 84
            contentHeight: spalte.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                width: parent.width
                spacing: 12
            }
        }
    }
}
