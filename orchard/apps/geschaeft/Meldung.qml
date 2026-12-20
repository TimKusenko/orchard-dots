import QtQuick
import qs.dienste
import qs.bausteine

// Rückmeldung am unteren Rand. Gute Nachrichten gehen von selbst, Fehler bleiben bis zum Klick.
Rectangle {
    id: wurzel
    readonly property bool gut: Geschaeft.meldungGut
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 18
    z: 50
    visible: Geschaeft.meldung !== ""
    width: Math.min(parent.width - 48, schrift.implicitWidth + 76)
    height: schrift.height + 24
    radius: Math.min(height / 2, Optik.rundung)
    color: Optik.dunkel ? "#2b2d34" : "#ffffff"
    border.width: 1
    border.color: gut ? Optik.linie : Optik.warnung
    Accessible.role: Accessible.AlertMessage
    Accessible.name: schrift.text

    Symbol {
        id: bild
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        name: wurzel.gut ? "check_circle" : "error"
        color: wurzel.gut ? Optik.gut : Optik.warnung
    }
    Schrift {
        id: schrift
        anchors.verticalCenter: parent.verticalCenter
        x: 44
        width: wurzel.width - 76
        text: Geschaeft.meldung
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Symbol {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        name: "close"
        groesse: 16
        color: Optik.leise
    }
    MouseArea {
        anchors.fill: parent
        onClicked: Geschaeft.meldung = ""
    }
    Timer {
        running: wurzel.visible && wurzel.gut
        interval: 6000
        onTriggered: Geschaeft.meldung = ""
    }
}
