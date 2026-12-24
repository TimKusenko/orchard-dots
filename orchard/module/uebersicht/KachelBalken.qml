import QtQuick
import qs.dienste
import qs.bausteine

// Drei senkrechte Balken: Prozessor, Speicher, Platte – oben die Zahl mit Einheit, unten der Name.
Item {
    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    Row {
        anchors.centerIn: parent
        height: parent.height - 32
        spacing: 4
        Repeater {
            model: [["CPU", Sprache.t("Prozessor", "Processor")], ["RAM", Sprache.t("Speicher", "Memory")], [Sprache.t("Platte", "Disk"), Sprache.t("Platte", "Disk")]]
            Item {
                id: saeule
                required property var modelData
                required property int index
                readonly property real wert: index === 0 ? System.cpu : index === 1 ? System.ram : System.platte
                property real gezeigt: 0
                property bool erst: true // nur das erste Füllen gleitet, danach springt jeder Messwert
                onWertChanged: zeige()
                Component.onCompleted: zeige()
                function zeige() {
                    gezeigt = wert;
                    if (wert > 0)
                        Qt.callLater(() => saeule.erst = false);
                }
                Behavior on gezeigt {
                    enabled: saeule.erst
                    NumberAnimation {
                        duration: Bewegung.oeffnen
                        easing.type: Easing.OutCubic
                    }
                }
                readonly property color farbe: wert > 0.9 ? Optik.warnung : Optik.akzent
                width: 36
                height: parent.height
                Accessible.role: Accessible.ProgressBar
                Accessible.name: modelData[1] + " " + Math.round(wert * 100) + " %"
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Math.round(saeule.wert * 100) + " %"
                    groesse: Optik.klein
                    font.weight: Font.DemiBold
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
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    text: saeule.modelData[0]
                    groesse: Optik.klein
                    leise: true
                }
            }
        }
    }
}
