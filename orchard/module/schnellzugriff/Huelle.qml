import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Bild zum laufenden Lied, rund ausgeschnitten.
ClippingRectangle {
    id: wurzel

    property int symbolGroesse: 26
    color: Optik.beruehrt
    Symbol {
        anchors.centerIn: parent
        name: "music_note"
        groesse: wurzel.symbolGroesse
        color: Optik.leise
    }
    Image {
        anchors.fill: parent
        source: Medien.spieler?.trackArtUrl ?? ""
        sourceSize: Qt.size(160, 160)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
