import QtQuick
import qs.dienste
import qs.bausteine

// Ein Pegel, senkrecht oder waagerecht: deutliche Spur, kräftige Füllung in Akzentfarbe,
// das Symbol sitzt fest am Anfang in der Füllung (wandert nicht mit der Kante).
Item {
    id: wurzel

    property bool hoch: true
    property real wert: 0
    property string symbol: ""
    property bool betont: true // der Pegel, der sich gerade ändert
    readonly property real dick: hoch ? width : height
    readonly property real weg: (hoch ? height : width) - dick
    property real gezeigt: Math.max(0, Math.min(1, wert))
    Behavior on gezeigt {
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: wurzel.dick / 2
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.1)
        border.width: 1
        border.color: Optik.kartenLinie
    }
    Rectangle {
        readonly property real lang: wurzel.dick + wurzel.weg * wurzel.gezeigt
        width: wurzel.hoch ? parent.width : lang
        height: wurzel.hoch ? lang : parent.height
        anchors.bottom: parent.bottom
        radius: wurzel.dick / 2
        color: Optik.akzent
        opacity: wurzel.betont ? 1 : 0.5
    }
    Symbol {
        x: 0
        y: wurzel.hoch ? parent.height - height : 0
        width: wurzel.dick
        height: wurzel.dick
        name: wurzel.symbol
        groesse: Math.round(wurzel.dick * 0.5)
        voll: true
        color: Optik.aufAkzent
    }
}
