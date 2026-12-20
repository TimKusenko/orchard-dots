import QtQuick
import qs.dienste
import qs.bausteine

// Ein Pegel mit Symbol im Knopf, senkrecht oder waagerecht.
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
        color: Optik.dunkel ? "#24ffffff" : "#1f000000"
    }
    Rectangle {
        readonly property real lang: wurzel.dick + wurzel.weg * wurzel.gezeigt
        width: wurzel.hoch ? parent.width : lang
        height: wurzel.hoch ? lang : parent.height
        anchors.bottom: parent.bottom
        radius: wurzel.dick / 2
        color: Optik.akzent
        opacity: wurzel.betont ? 1 : 0.55
    }
    Rectangle {
        readonly property real rand: 3
        width: wurzel.dick - 2 * rand
        height: width
        radius: width / 2
        x: wurzel.hoch ? rand : rand + wurzel.weg * wurzel.gezeigt
        y: wurzel.hoch ? rand + wurzel.weg * (1 - wurzel.gezeigt) : rand
        color: Optik.dunkel ? "#f7f7fa" : "#ffffff"
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: Math.round(wurzel.dick * 0.5)
            voll: true
            color: "#1a1b1f"
        }
    }
}
