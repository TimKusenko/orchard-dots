import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Karte mit Überschrift und Inhalt untereinander.
Karte {
    id: wurzel
    property string titel: ""
    default property alias inhalt: spalte.data
    Layout.fillWidth: true
    implicitHeight: spalte.implicitHeight + 28
    ColumnLayout {
        id: spalte
        x: 16
        y: 14
        width: parent.width - 32
        spacing: 10
        Schrift {
            Layout.fillWidth: true
            visible: text !== ""
            text: wurzel.titel
            font.weight: Font.DemiBold
        }
    }
}
