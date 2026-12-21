import QtQuick
import qs.dienste
import qs.bausteine

// Rückmeldung über dem Mini-Player. Gutes geht von selbst, Fehler bleiben bis zum Klick.
Rectangle {
    id: wurzel
    readonly property bool gut: Bibliothek.meldungGut
    visible: Bibliothek.meldung !== ""
    z: 60
    width: Math.min(parent.width - 48, schrift.implicitWidth + 80)
    height: schrift.height + 24
    radius: Math.min(height / 2, Optik.rundung)
    color: Optik.dunkel ? "#2b2d34" : "#ffffff"
    border.width: 1
    border.color: gut ? Optik.linie : Optik.warnung
    Accessible.role: Accessible.AlertMessage
    Accessible.name: schrift.text
    Symbol {
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        name: wurzel.gut ? "check_circle" : "error"
        color: wurzel.gut ? Optik.gut : Optik.warnung
    }
    Schrift {
        id: schrift
        x: 46
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.width - 80
        text: Bibliothek.meldung
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Symbol {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        name: "close"
        groesse: 16
        color: Optik.leise
    }
    MouseArea {
        anchors.fill: parent
        onClicked: Bibliothek.meldung = ""
    }
    Timer {
        running: wurzel.visible && wurzel.gut
        interval: 3500
        onTriggered: Bibliothek.meldung = ""
    }
}
