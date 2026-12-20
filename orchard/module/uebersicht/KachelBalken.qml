import QtQuick
import qs.dienste
import qs.bausteine

// Drei senkrechte Balken: Prozessor, Speicher, Platte.
Item {
    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    Row {
        anchors.centerIn: parent
        height: parent.height - 30
        spacing: 6
        Repeater {
            model: [["memory", Sprache.t("Prozessor", "Processor")], ["memory_alt", Sprache.t("Speicher", "Memory")], ["hard_drive", Sprache.t("Platte", "Disk")]]
            Item {
                id: saeule
                required property var modelData
                required property int index
                readonly property real wert: index === 0 ? System.cpu : index === 1 ? System.ram : System.platte
                property real gezeigt: 0
                property bool gross: true // kleine Änderungen springen, große gleiten
                onWertChanged: zeige()
                Component.onCompleted: zeige()
                function zeige() {
                    gross = Math.abs(wert - gezeigt) > 0.04;
                    gezeigt = wert;
                }
                Behavior on gezeigt {
                    enabled: saeule.gross
                    NumberAnimation {
                        duration: Bewegung.oeffnen
                        easing.type: Easing.OutCubic
                    }
                }
                readonly property color farbe: wert > 0.9 ? Optik.warnung : Optik.akzent
                width: 30
                height: parent.height
                Accessible.role: Accessible.ProgressBar
                Accessible.name: modelData[1] + " " + Math.round(wert * 100) + " %"
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Math.round(saeule.wert * 100)
                    groesse: Optik.klein
                    leise: true
                    font.features: ({ tnum: 1 })
                }
                Rectangle {
                    id: bahn
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 22
                    width: 10
                    height: parent.height - 22 - 28
                    radius: 5
                    color: Optik.beruehrt
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: 10
                        height: Math.max(10, parent.height * Math.min(1, saeule.gezeigt))
                        radius: 5
                        color: saeule.farbe
                    }
                }
                Symbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    name: saeule.modelData[0]
                    groesse: 18
                    color: saeule.farbe
                }
            }
        }
    }
}
