import QtQuick
import Quickshell
import "config"

// Test-Oberfläche für Etappe 1: Pille oben mittig, folgt der config.json live.
// Wird in Etappe 2 durch die Leiste ersetzt.
ShellRoot {
    PanelWindow {
        anchors.top: true
        implicitWidth: pill.width + 40
        implicitHeight: pill.height + 20
        exclusiveZone: 0
        color: "transparent"

        Rectangle {
            id: pill
            anchors.centerIn: parent
            width: label.implicitWidth + 40
            height: label.implicitHeight + 20
            radius: Theme.radius
            color: Theme.surface

            Behavior on color {
                ColorAnimation { duration: Theme.durNormal }
            }

            Text {
                id: label
                anchors.centerIn: parent
                text: "Orchard läuft · " + Config.data.performance
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
            }
        }
    }
}
