import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Zeile in den Systemseiten: Symbol, Titel, leise Zweitzeile, rechts beliebige Bedienelemente.
// klickbar: die ganze Zeile reagiert (gewaehlt); an: hervorgehoben (gewählt/verbunden).
RowLayout {
    id: wurzel

    property string symbol: ""
    property string titel: ""
    property string zeile: ""
    property bool an: false
    property bool klickbar: false
    default property alias rechts: platz.data
    signal gewaehlt

    Layout.fillWidth: true
    Layout.minimumHeight: 46
    spacing: 12
    Rectangle {
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        visible: wurzel.symbol !== ""
        radius: 16
        color: wurzel.an ? Optik.akzent : Optik.erhoben
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: 18
            voll: wurzel.an
            color: wurzel.an ? Optik.aufAkzent : Optik.text
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1
        Schrift {
            Layout.fillWidth: true
            text: wurzel.titel
            elide: Text.ElideRight
            font.weight: wurzel.an ? Font.DemiBold : Font.Normal
        }
        Schrift {
            Layout.fillWidth: true
            visible: text !== ""
            text: wurzel.zeile
            leise: true
            groesse: Optik.klein
            elide: Text.ElideRight
        }
    }
    RowLayout {
        id: platz
        spacing: 8
    }
    // Die ganze Zeile ist klickbar; Knöpfe rechts nehmen ihre Klicks selbst.
    TapHandler {
        enabled: wurzel.klickbar
        onTapped: wurzel.gewaehlt()
    }
    HoverHandler {
        enabled: wurzel.klickbar
        cursorShape: Qt.PointingHandCursor
    }
}
