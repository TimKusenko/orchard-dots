import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Kopf einer Seite: der Titel steht in der Werkzeugleiste des Fensters, hier nur der Zustand
// (z. B. „Alles in Ordnung") links und rechts die Aktionen.
RowLayout {
    property alias titel: name.text
    property alias zusatz: neben.text
    spacing: 8

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1
        Schrift {
            id: name
            visible: false
            Layout.fillWidth: true
            groesse: Optik.gross + 9
            font.weight: Font.Bold
        }
        Schrift {
            id: neben
            Layout.fillWidth: true
            visible: text !== ""
            leise: true
        }
    }
}
