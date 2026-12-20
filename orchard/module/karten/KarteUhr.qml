import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Uhr. In einer hohen Karte stehen Stunden und Minuten übereinander.
Item {
    id: wurzel
    readonly property bool hoch: height > width * 1.3

    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    component Zahl: Schrift {
        anchors.horizontalCenter: parent.horizontalCenter
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }
    Column {
        visible: !wurzel.hoch
        anchors.centerIn: parent
        Zahl {
            text: uhr.date.toLocaleString(Sprache.gebiet, "HH:mm")
            groesse: 46
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: uhr.date.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM" : "dddd, d MMMM")
            leise: true
        }
    }
    Column {
        visible: wurzel.hoch
        anchors.centerIn: parent
        spacing: 3
        Zahl {
            text: uhr.date.toLocaleString(Sprache.gebiet, "HH")
            groesse: 48
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 7
            Repeater {
                model: 3
                Rectangle {
                    width: 7
                    height: 7
                    radius: 3.5
                    color: Optik.akzent
                }
            }
        }
        Zahl {
            text: uhr.date.toLocaleString(Sprache.gebiet, "mm")
            groesse: 48
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 10
            text: uhr.date.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "ddd d. MMM" : "ddd d MMM").replace(/^(..)\./, "$1")
            groesse: Optik.klein + 1
            font.weight: Font.DemiBold
            color: Optik.akzent
        }
    }
}
