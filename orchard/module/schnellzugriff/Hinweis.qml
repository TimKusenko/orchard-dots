import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Freundlicher Leerzustand: Symbol und ein Satz.
Column {
    id: wurzel

    property string symbol
    property string text
    Layout.fillWidth: true
    spacing: 6
    topPadding: 18
    bottomPadding: 18
    Symbol {
        anchors.horizontalCenter: parent.horizontalCenter
        name: wurzel.symbol
        groesse: 34
        color: Optik.leise
    }
    Schrift {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: wurzel.text
        leise: true
    }
}
