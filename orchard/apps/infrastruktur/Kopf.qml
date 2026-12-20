import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Überschrift einer Seite, rechts die Aktionen.
RowLayout {
    property alias titel: name.text
    property alias zusatz: neben.text
    spacing: 8

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1
        Schrift {
            id: name
            Layout.fillWidth: true
            groesse: Optik.gross + 9
            font.weight: Font.Bold
        }
        Schrift {
            id: neben
            Layout.fillWidth: true
            visible: text !== ""
            leise: true
            groesse: Optik.klein
        }
    }
}
