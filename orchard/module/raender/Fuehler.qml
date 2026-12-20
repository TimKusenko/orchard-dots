import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste

// Schmaler, unsichtbarer Streifen am Bildschirmrand: fährt die Maus hinein, klappt die Fläche auf.
PanelWindow {
    id: fenster

    required property var modelData
    required property string rand // "oben", "links", "rechts", "obenlinks", "obenrechts"
    required property string name // Fläche, die aufgeht
    readonly property bool ecke: rand === "obenlinks" || rand === "obenrechts"
    readonly property bool quer: rand === "oben" || ecke
    readonly property real anteil: Math.max(10, Math.min(100, Einstellungen.wert("raender.breite", 40))) / 100
    // Die Ecke endet, bevor der Streifen fürs Dashboard beginnt.
    readonly property bool oben: Einstellungen.wert("raender.oben", true) && Einstellungen.wert("uebersicht.an", true)
    readonly property bool vollbild: Hyprland.monitorFor(modelData)?.activeWorkspace?.hasFullscreen ?? false

    screen: modelData
    visible: !Flaechen.gesperrt && (!vollbild || Einstellungen.wert("raender.imVollbild", false))
    anchors {
        top: quer
        left: rand === "links" || rand === "obenlinks"
        right: rand === "rechts" || rand === "obenrechts"
    }
    implicitWidth: ecke ? Math.round(modelData.width * Math.max(0.04, Math.min(0.2, (1 - (oben ? anteil : 0)) / 2 - 0.02))) : quer ? Math.round(modelData.width * anteil) : 2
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
