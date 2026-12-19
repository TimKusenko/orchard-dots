// Kleinste Probe für die Testumgebung: eine Leiste oben über Hyprland.
// Benutzung: vm.sh kopiere dev/vm/probe/ probe/ && vm.sh ssh (siehe README.md)
import Quickshell
import QtQuick

PanelWindow {
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 48
    color: "#1c1f26"

    SystemClock {
        id: uhr
        precision: SystemClock.Seconds
    }

    Text {
        anchors.centerIn: parent
        text: "Orchard-Testleiste · äöüß · " + Qt.formatDateTime(uhr.date, "HH:mm:ss")
        color: "white"
        font.family: "Inter"
        font.pixelSize: 20
    }

    Text {
        anchors {
            right: parent.right
            rightMargin: 16
            verticalCenter: parent.verticalCenter
        }
        text: "wifi"
        color: "#7cc4ff"
        font.family: "Material Symbols Rounded"
        font.pixelSize: 26
    }
}
