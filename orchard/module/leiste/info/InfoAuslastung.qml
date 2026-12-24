import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.leiste

Column {
    id: wurzel
    readonly property bool warm: System.temperatur > 0
    width: warm ? 300 : 230
    spacing: 14

    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    component Messung: Column {
        id: messung
        property real wert
        property string zahl
        property string einheit
        property string name
        property string genau: ""
        property bool voll: false
        spacing: 7
        Ring {
            width: 84
            height: 84
            staerke: 7
            wert: messung.wert
            farbe: messung.voll ? Optik.warnung : Optik.akzent
            Column {
                anchors.centerIn: parent
                spacing: -1
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: messung.zahl
                    groesse: 23
                    font.weight: Font.Bold
                    font.features: ({ tnum: 1 })
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: messung.einheit
                    leise: true
                    groesse: Optik.klein - 1
                }
            }
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: messung.name
            leise: true
            groesse: Optik.klein
        }
        Schrift {
            visible: messung.genau !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: messung.genau
            leise: true
            groesse: Optik.klein - 1
            font.features: ({ tnum: 1 })
        }
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 22
        Messung {
            wert: System.cpu
            zahl: Math.round(System.cpu * 100)
            einheit: "%"
            name: Sprache.t("Prozessor", "Processor")
            voll: System.cpu > 0.9
        }
        Messung {
            wert: System.ram
            // Wie der Ring in der Leiste: Prozent, darunter die genaue Menge.
            zahl: Math.round(System.ram * 100)
            einheit: "%"
            genau: System.ramGesamtGb > 0 ? System.ramGb.toLocaleString(Sprache.gebiet, "f", 1) + Sprache.t(" von ", " of ") + System.ramGesamtGb.toLocaleString(Sprache.gebiet, "f", 1) + " GB" : ""
            name: Sprache.t("Speicher", "Memory")
            voll: System.ram > 0.9
        }
        Messung {
            visible: wurzel.warm
            wert: System.temperatur / 100
            zahl: Math.round(System.temperatur)
            einheit: "°C"
            name: Sprache.t("Temperatur", "Temperature")
            voll: System.temperatur > 85
        }
    }
    InfoZahl {
        width: parent.width
        symbol: "hard_drive"
        name: Sprache.t("Festplatte", "Disk")
        wert: Sprache.t(Math.round(System.platteFreiGb) + " GB frei", Math.round(System.platteFreiGb) + " GB free") + " · " + Math.round(System.platte * 100) + " %"
    }
}
