import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Große Uhr frei auf dem Bild, ohne Fläche. Ein weicher Schatten hält sie auf hellen Bildern lesbar.
Item {
    implicitWidth: 400
    implicitHeight: 176

    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    component Schrieb: Schrift {
        width: 400
        horizontalAlignment: Text.AlignHCenter
        color: "#ffffff"
        style: Text.Raised
        styleColor: "#40000000"
        renderType: Text.QtRendering
    }
    Column {
        anchors.centerIn: parent
        Schrieb {
            text: uhr.date.toLocaleString(Sprache.gebiet, "HH:mm")
            groesse: 118
            height: 122
            font.weight: Font.DemiBold
            font.letterSpacing: -5
            font.features: ({ tnum: 1 })
        }
        Schrieb {
            text: uhr.date.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM" : "dddd, d MMMM")
            groesse: 20
            font.weight: Font.Medium
        }
    }
}
