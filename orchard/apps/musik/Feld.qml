import QtQuick
import qs.dienste
import qs.bausteine

// Beschriftetes Eingabefeld.
Column {
    id: wurzel

    property string titel: ""
    property alias text: feld.text
    property alias hinweis: feld.hinweis
    property alias geheim: feld.geheim
    property alias symbol: feld.symbol
    property alias eingabe: feld.feld
    signal angenommen

    spacing: 5
    Schrift {
        text: wurzel.titel
        leise: true
        groesse: Optik.klein
    }
    Suchfeld {
        id: feld
        width: parent.width
        symbol: geheim ? "key" : "edit"
        onAngenommen: wurzel.angenommen()
        Component.onCompleted: feld.feld.Accessible.name = Qt.binding(() => wurzel.titel)
    }
}
