import QtQuick
import qs.dienste
import qs.bausteine

// Ruhiger leerer Zustand mit einer klaren nächsten Handlung.
Column {
    id: wurzel

    property string symbol: "library_music"
    property string titel: ""
    property string text: ""
    default property alias knoepfe: reihe.data

    spacing: 10
    width: Math.min(460, parent ? parent.width - 48 : 460)

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 88
        height: 88
        radius: 44
        color: Qt.alpha(Optik.akzent, 0.16)
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: 42
            color: Optik.akzent
        }
    }
    Item {
        width: 1
        height: 6
    }
    Schrift {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: wurzel.titel
        groesse: Optik.gross + 8
        font.weight: Font.Bold
        wrapMode: Text.Wrap
    }
    Schrift {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        visible: text !== ""
        text: wurzel.text
        leise: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        lineHeight: 1.2
    }
    Item {
        width: 1
        height: 8
    }
    Row {
        id: reihe
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8
    }
}
