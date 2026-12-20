import QtQuick
import Quickshell.Widgets
import qs.dienste

// Bild mit runden Ecken, klein geladen.
ClippingRectangle {
    id: rahmen
    property alias source: bild.source
    property alias status: bild.status
    property int mass: 320
    property int rund: Optik.kartenRundung
    radius: rund
    color: Optik.erhoben
    Image {
        id: bild
        anchors.fill: parent
        sourceSize: Qt.size(rahmen.mass, 0)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
    }
}
