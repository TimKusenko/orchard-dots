import QtQuick
import qs.dienste
import qs.bausteine

// Reihe runder Farbpunkte; der gewählte hat einen Ring.
Row {
    id: wurzel

    property string wert: ""
    readonly property var farben: ["#3b82f6", "#13a07f", "#22c55e", "#f59e0b", "#ef4444", "#ec4899", "#a855f7", "#8b5e3c", "#64748b"]
    signal gewaehlt(string farbe)
    spacing: 8

    Repeater {
        model: wurzel.farben
        Rectangle {
            required property string modelData
            width: 26
            height: 26
            radius: 13
            color: "transparent"
            border.width: wurzel.wert === modelData ? 2 : 0
            border.color: modelData
            Rectangle {
                anchors.centerIn: parent
                width: 18
                height: 18
                radius: 9
                color: modelData
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.gewaehlt(modelData)
            }
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData
            Accessible.checked: wurzel.wert === modelData
        }
    }
}
