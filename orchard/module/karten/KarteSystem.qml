import QtQuick
import qs.dienste
import qs.bausteine

Item {
    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    component Balken: Item {
        id: balken
        property string titel
        property string wertText
        property real wert
        width: parent.width
        height: 31
        Schrift {
            text: balken.titel
            groesse: Optik.klein
        }
        Schrift {
            anchors.right: parent.right
            text: balken.wertText
            groesse: Optik.klein
            leise: true
        }
        Rectangle {
            y: 20
            width: parent.width
            height: 6
            radius: 3
            color: Optik.beruehrt
            Rectangle {
                width: Math.max(6, parent.width * Math.min(1, balken.wert))
                height: 6
                radius: 3
                color: balken.wert > 0.9 ? Optik.warnung : Optik.akzent
                Behavior on width {
                    NumberAnimation {
                        duration: Bewegung.oeffnen
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 7
        // Verlauf der letzten Messungen
        Row {
            width: parent.width
            height: 44
            spacing: 2
            Repeater {
                model: 40
                Rectangle {
                    required property int index
                    readonly property real w: System.verlauf[index - 40 + System.verlauf.length] ?? 0
                    anchors.bottom: parent.bottom
                    width: (parent.width - 78) / 40
                    height: Math.max(2, 44 * w)
                    radius: 1.5
                    color: Optik.akzent
                    opacity: 0.35 + 0.65 * (index / 39)
                }
            }
        }
        Balken {
            titel: Sprache.t("Prozessor", "Processor") + (System.temperatur > 0 ? " · " + Math.round(System.temperatur) + " °C" : "")
            wertText: Math.round(System.cpu * 100) + " %"
            wert: System.cpu
        }
        Balken {
            titel: Sprache.t("Speicher", "Memory")
            wertText: System.ramGb.toLocaleString(Sprache.gebiet, "f", 1) + " / " + System.ramGesamtGb.toLocaleString(Sprache.gebiet, "f", 1) + " GB"
            wert: System.ram
        }
        Balken {
            titel: Sprache.t("Festplatte", "Disk")
            wertText: Math.round(System.platteFreiGb) + " GB " + Sprache.t("frei", "free")
            wert: System.platte
        }
        Item {
            width: parent.width
            height: 18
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
}
