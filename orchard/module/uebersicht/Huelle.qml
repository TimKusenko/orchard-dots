import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Rundes Cover. Mit „ring" läuft darum der Fortschritt des Liedes.
Item {
    id: wurzel

    property bool ring: true
    readonly property int abstand: ring ? 9 : 0

    Bogen {
        anchors.fill: parent
        visible: wurzel.ring
        dicke: 4
        start: -90
        spanne: 360
        wert: Medien.anteil
    }
    ClippingRectangle {
        anchors.fill: parent
        anchors.margins: wurzel.abstand
        radius: width / 2
        color: Optik.beruehrt
        Symbol {
            anchors.centerIn: parent
            name: Medien.da ? "album" : "music_off"
            groesse: parent.width * 0.4
            color: Optik.leise
        }
        Image {
            anchors.fill: parent
            source: Medien.spieler?.trackArtUrl ?? ""
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
        }
    }
}
