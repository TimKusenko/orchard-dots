import QtQuick
import qs.dienste
import qs.bausteine

// Leerer Zustand: Symbol auf runder Scheibe, ein Satz als Überschrift, einer darunter, ein Knopf.
Column {
    id: wurzel

    property string symbol: ""
    property string titel: ""
    property string text: ""
    property string knopf: ""
    property string knopfSymbol: ""
    property bool warnt: false
    signal gedrueckt

    width: Math.min(440, (parent?.width ?? 480) - 48)
    spacing: 12
    Rectangle {
        visible: wurzel.symbol !== "" // leer = kompakt, etwa in kleinen Fenstern
        anchors.horizontalCenter: parent.horizontalCenter
        width: 76
        height: 76
        radius: 38
        color: Qt.alpha(wurzel.warnt ? Optik.warnung : Optik.akzent, 0.16)
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: 36
            color: wurzel.warnt ? Optik.warnung : Optik.akzent
        }
    }
    Item {
        width: 1
        height: 2
    }
    Schrift {
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        text: wurzel.titel
        groesse: Optik.gross + 6
        font.weight: Font.Bold
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Schrift {
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        text: wurzel.text
        leise: true
        lineHeight: 1.25
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Item {
        width: 1
        height: 4
        visible: wurzel.knopf !== ""
    }
    Knopf {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: wurzel.knopf !== ""
        implicitHeight: 38
        aktiv: true
        symbol: wurzel.knopfSymbol
        text: wurzel.knopf
        onGedrueckt: wurzel.gedrueckt()
    }
}
