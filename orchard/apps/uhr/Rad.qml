import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Drehrad für Stunden, Minuten oder Sekunden (wie beim Stellen eines Weckers).
Tumbler {
    id: wurzel

    property int bis: 60
    property int schritt: 1
    readonly property int wert: currentIndex * schritt
    function setze(w) {
        currentIndex = Math.round(w / schritt) % count;
    }
    model: Math.ceil(bis / schritt)
    visibleItemCount: 3
    wrap: true
    width: 84
    height: 150
    delegate: Text {
        required property int index
        text: (index * wurzel.schritt < 10 ? "0" : "") + index * wurzel.schritt
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: Optik.text
        font.family: Optik.schrift
        font.pixelSize: 38
        font.weight: Font.Light
        font.features: { "tnum": 1 }
        opacity: 1.0 - Math.abs(Tumbler.displacement) / (wurzel.visibleItemCount / 2) * 0.8
    }
    background: Rectangle {
        y: wurzel.height / 2 - 26
        width: wurzel.width
        height: 52
        radius: 12
        color: Optik.erhoben
    }
    WheelHandler {
        onWheel: e => wurzel.currentIndex = (wurzel.currentIndex + (e.angleDelta.y < 0 ? 1 : -1) + wurzel.count) % wurzel.count
    }
}
