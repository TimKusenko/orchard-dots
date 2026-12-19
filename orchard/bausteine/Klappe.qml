import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste

// Fenster für eine aufklappende Fläche (Suche, Schnellzugriff …). Deckt den Bildschirm ab,
// damit ein Klick daneben schließt, und lässt sonst nichts durch. Esc schließt.
// lage: "oben", "rechts", "mitte", "links"
PanelWindow {
    id: fenster

    required property string name
    property string lage: "mitte"
    property real breite: 420
    property real hoehe: 480
    property real abstand: 10
    property real obenFrei: (Einstellungen.wert("leiste.an", true) ? Einstellungen.wert("leiste.hoehe", 34) : 0) + abstand
    property bool schleier: false
    default property alias inhalt: halter.data
    readonly property bool offen: Flaechen.offen === name
    readonly property real auf: zustand.wert
    signal geoeffnet

    visible: offen || auf > 0.001
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-" + name
    WlrLayershell.keyboardFocus: offen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    onOffenChanged: if (offen)
        geoeffnet()

    QtObject {
        id: zustand
        property real wert: fenster.offen ? 1 : 0
        Behavior on wert {
            NumberAnimation {
                duration: fenster.offen ? Bewegung.oeffnen : Bewegung.schliessen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: fenster.offen ? Bewegung.federnd : Bewegung.ruhig
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: fenster.schleier
        color: Qt.rgba(0, 0, 0, 0.35)
        opacity: Math.min(1, fenster.auf)
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: Flaechen.schliesse()
    }
    FocusScope {
        id: flaeche
        focus: true
        width: Math.min(fenster.breite, fenster.width - 2 * fenster.abstand)
        height: Math.min(fenster.hoehe, fenster.height - fenster.obenFrei - fenster.abstand)
        x: fenster.lage === "rechts" ? fenster.width - width - fenster.abstand : fenster.lage === "links" ? fenster.abstand : Math.round((fenster.width - width) / 2)
        y: fenster.lage === "mitte" ? Math.round((fenster.height - height) / 2) : fenster.obenFrei
        opacity: Math.min(1, fenster.auf * 1.4)
        scale: 0.94 + 0.06 * fenster.auf
        transformOrigin: fenster.lage === "rechts" ? Item.TopRight : fenster.lage === "links" ? Item.TopLeft : fenster.lage === "oben" ? Item.Top : Item.Center
        transform: Translate {
            y: fenster.lage === "mitte" ? 0 : -14 * (1 - fenster.auf)
        }
        Keys.onEscapePressed: Flaechen.schliesse()

        Flaeche {
            anchors.fill: parent
            ortX: flaeche.x
            ortY: flaeche.y
            schirmB: fenster.width
            schirmH: fenster.height
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: e => e.accepted = true
        }
        Item {
            id: halter
            anchors.fill: parent
        }
    }
}
