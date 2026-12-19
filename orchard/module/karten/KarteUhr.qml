import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

Item {
    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    Column {
        anchors.centerIn: parent
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: uhr.date.toLocaleString(Sprache.gebiet, "HH:mm")
            groesse: 46
            font.weight: Font.Bold
            font.features: ({ tnum: 1 })
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: uhr.date.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM" : "dddd, d MMMM")
            leise: true
        }
    }
}
