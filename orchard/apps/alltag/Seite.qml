import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Scrollbare Seite mit Rand: Inhalt als Spalte, oben rechts optionale Aktionen.
Item {
    id: wurzel

    default property alias inhalt: spalte.data
    property alias aktionen: kopf.data
    property alias blaetter: halter.data // Blätter (Bearbeiten …): über der ganzen Seite statt in der Spalte
    property alias sicht: sicht
    readonly property int breite: sicht.width - 48
    anchors.fill: parent

    Row {
        id: kopf
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: 2
        spacing: 8
        height: children.length > 0 ? 36 : 0
    }
    Flickable {
        id: sicht
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: kopf.height > 0 ? 12 : 4
        }
        clip: true
        contentHeight: spalte.implicitHeight + 32
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: spalte
            x: 24
            width: sicht.width - 48
            spacing: 14
        }
    }
    Item {
        id: halter
        anchors.fill: parent
        z: 100
    }
}
