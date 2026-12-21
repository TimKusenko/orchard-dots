import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Cover mit runden Ecken, klein geladen. Ohne Bild ein ruhiges Symbol.
ClippingRectangle {
    id: wurzel

    property string cover: ""
    property int mass: 300
    property string symbol: "album"
    property bool rund: false
    radius: rund ? width / 2 : Math.max(6, Math.min(Optik.kartenRundung, width * 0.12))
    color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)

    Symbol {
        anchors.centerIn: parent
        visible: bild.status !== Image.Ready
        name: wurzel.symbol
        groesse: Math.max(16, wurzel.width * 0.34)
        color: Optik.leise
    }
    Image {
        id: bild
        anchors.fill: parent
        source: Bibliothek.cover(wurzel.cover, wurzel.mass)
        sourceSize: Qt.size(wurzel.mass, wurzel.mass)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
    }
}
