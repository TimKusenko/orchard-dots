import QtQuick
import Quickshell.Widgets
import qs.dienste

// Die Farben des Covers als weicher Hauch im Hintergrund: ein winziges Bild, groß und glatt gezogen –
// das ist von selbst unscharf, ohne dass ein Filter rechnet.
ClippingRectangle {
    id: wurzel

    property url cover: ""
    property real staerke: 0.3
    color: "transparent"

    Image {
        anchors.fill: parent
        anchors.margins: -parent.width * 0.1
        source: wurzel.cover
        sourceSize: Qt.size(5, 4)
        fillMode: Image.Stretch
        smooth: true
        asynchronous: true
        retainWhileLoading: true
        opacity: status === Image.Ready ? wurzel.staerke * (Optik.dunkel ? 1 : 0.7) : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.oeffnen
            }
        }
    }
}
