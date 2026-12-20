import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.uebersicht

// Drei Ringe, darunter der Verlauf und das Netz.
Item {
    id: wurzel
    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    Row {
        id: ringe
        x: 14
        y: 16
        readonly property real teil: (wurzel.width - 28) / 3
        Repeater {
            model: 3
            Item {
                id: ring
                required property int index
                readonly property real wert: index === 0 ? System.cpu : index === 1 ? System.ram : System.platte
                width: ringe.teil
                height: 102
                Bogen {
                    id: bogen
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 62
                    height: 62
                    dicke: 6
                    wert: ring.wert
                    farbe: ring.wert > 0.9 ? Optik.warnung : Optik.akzent
                }
                Schrift {
                    anchors.centerIn: bogen
                    text: Math.round(ring.wert * 100) + "%"
                    groesse: Optik.gross + 1
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 66
                    text: ring.index === 0 ? Sprache.t("Prozessor", "Processor") : ring.index === 1 ? Sprache.t("Speicher", "Memory") : Sprache.t("Platte", "Disk")
                    groesse: Optik.klein
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 82
                    leise: true
                    groesse: Optik.klein - 1
                    text: ring.index === 0 ? (System.temperatur > 0 ? Math.round(System.temperatur) + " °C" : "") : ring.index === 1 ? System.ramGb.toLocaleString(Sprache.gebiet, "f", 1) + " GB" : Math.round(System.platteFreiGb) + " GB " + Sprache.t("frei", "free")
                }
            }
        }
    }
    Verlauf {
        anchors {
            left: parent.left
            right: parent.right
            top: ringe.bottom
            bottom: netz.top
            leftMargin: 14
            rightMargin: 14
            topMargin: 8
            bottomMargin: 8
        }
        hoechstens: 1
        reihen: [{ werte: System.verlauf, farbe: Optik.akzent }]
    }
    Item {
        id: netz
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        x: 14
        width: parent.width - 28
        height: 16
        Schrift {
            text: "↓ " + System.menge(System.runter) + "/s"
            groesse: Optik.klein
            leise: true
        }
        Schrift {
            anchors.right: parent.right
            text: "↑ " + System.menge(System.rauf) + "/s"
            groesse: Optik.klein
            leise: true
        }
    }
}
