import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Beschriftetes Eingabefeld mit Erklärung darunter.
ColumnLayout {
    id: wurzel

    property string titel: ""
    property string erklaerung: ""
    property alias hinweis: feld.hinweis
    property alias text: feld.text
    property alias geheim: feld.geheim
    property alias symbol: feld.symbol
    property alias feld: feld.feld
    signal angenommen

    Layout.fillWidth: true
    spacing: 5
    Schrift {
        Layout.fillWidth: true
        text: wurzel.titel
        leise: true
        groesse: Optik.klein
    }
    Suchfeld {
        id: feld
        Layout.fillWidth: true
        symbol: geheim ? "key" : "edit"
        onAngenommen: wurzel.angenommen()
        Component.onCompleted: feld.Accessible.name = Qt.binding(() => wurzel.titel)
    }
    Schrift {
        Layout.fillWidth: true
        visible: text !== ""
        text: wurzel.erklaerung
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
