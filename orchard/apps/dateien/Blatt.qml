import QtQuick
import qs.dienste
import qs.bausteine

// Blatt über dem ganzen Fenster, für Eingaben und Auskünfte. Esc schließt.
FocusScope {
    id: wurzel

    property string titel: ""
    property real breite: 440
    property Item _vorher: null
    default property alias inhalt: spalte.data
    signal geschlossen

    anchors.fill: parent
    visible: false
    z: 90

    function auf() {
        if (!visible)
            _vorher = wurzel.Window.activeFocusItem;
        visible = true;
        wurzel.forceActiveFocus();
    }
    function zu() {
        if (!visible)
            return;
        visible = false;
        _vorher?.forceActiveFocus();
        geschlossen();
    }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape)
            zu();
        e.accepted = true; // nichts dringt zu den Dateien dahinter durch
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onClicked: wurzel.zu()
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(wurzel.breite, parent.width - 40)
        height: spalte.implicitHeight + 44
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
        Column {
            id: spalte
            x: 22
            y: 22
            width: parent.width - 44
            spacing: 12
            Schrift {
                width: parent.width
                visible: text !== "" // ohne Titel bringt der Inhalt seinen eigenen Kopf mit
                text: wurzel.titel
                stufe: "ueberschrift"
                font.weight: Font.Bold
                wrapMode: Text.Wrap
                maximumLineCount: 3
            }
        }
    }
}
