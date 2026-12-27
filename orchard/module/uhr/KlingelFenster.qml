import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste

// Über allen Fenstern auf jedem Bildschirm, solange etwas klingelt. Esc stoppt, Leertaste schlummert.
Scope {
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-klingeln"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Klingeln {
                anchors.fill: parent
            }
        }
    }
}
