import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste

// Schmaler, unsichtbarer Streifen am Bildschirmrand: fährt die Maus hinein, klappt die Fläche auf.
PanelWindow {
    id: fenster

    required property var modelData
    required property string rand // "oben", "links", "rechts"
    required property string name // Fläche, die aufgeht
    readonly property bool quer: rand === "oben"
    readonly property real anteil: Math.max(10, Math.min(100, Einstellungen.wert("raender.breite", 40))) / 100
    readonly property bool vollbild: Hyprland.monitorFor(modelData)?.activeWorkspace?.hasFullscreen ?? false

    screen: modelData
    visible: !Flaechen.gesperrt && (!vollbild || Einstellungen.wert("raender.imVollbild", false))
    anchors {
        top: rand === "oben"
        left: rand === "links"
        right: rand === "rechts"
    }
    implicitWidth: quer ? Math.round(modelData.width * anteil) : 2
    implicitHeight: quer ? 2 : Math.round(modelData.height * anteil)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-rand"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    HoverHandler {
        id: zeiger
    }
    Timer {
        interval: Math.max(0, Math.min(1500, Einstellungen.wert("raender.verzoegerung", 120)))
        running: zeiger.hovered && Flaechen.offen !== fenster.name
        onTriggered: Flaechen.zeige(fenster.name, fenster.modelData.name)
    }
    TapHandler {
        onTapped: Flaechen.oeffne(fenster.name)
    }
}
