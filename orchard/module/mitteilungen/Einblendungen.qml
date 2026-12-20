import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste

// Neue Mitteilungen als Stapel von Glas-Karten in der gewählten Ecke.
PanelWindow {
    id: fenster

    readonly property string lage: Einstellungen.wert("mitteilungen.lage", "obenrechts")
    readonly property bool unten: lage.startsWith("unten")
    readonly property int seite: lage.endsWith("links") ? -1 : lage.endsWith("rechts") ? 1 : 0 // 0 = Mitte
    readonly property real breite: Math.max(280, Math.min(520, Einstellungen.wert("mitteilungen.breite", 360)))
    readonly property real rand: 12

    visible: Mitteilungen.neu.length > 0 || nachlauf.running
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors {
        top: !fenster.unten
        bottom: fenster.unten
        left: fenster.seite < 0
        right: fenster.seite > 0
    }
    implicitWidth: breite + 2 * rand
    implicitHeight: Math.round((screen?.height ?? 768) * 0.72)
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-mitteilungen"
    color: "transparent"
    // Neben den Karten gehen Klicks durch.
    mask: Region {
        x: fenster.rand
        y: fenster.unten ? fenster.height - liste.hoehe - fenster.rand : fenster.rand
        width: fenster.breite
        height: liste.hoehe
    }
    Timer {
        // Das Fenster bleibt, bis die letzte Karte hinausgeglitten ist.
        id: nachlauf
        interval: Bewegung.oeffnen + 60
    }
    Connections {
        target: Mitteilungen
        function onNeuChanged() {
            if (Mitteilungen.neu.length === 0)
                nachlauf.restart();
        }
    }

    ListView {
        id: liste
        readonly property real hoehe: Math.min(height, contentHeight)
        anchors.fill: parent
        anchors.margins: fenster.rand
        interactive: false
        spacing: 10
        cacheBuffer: 2000
        verticalLayoutDirection: fenster.unten ? ListView.BottomToTop : ListView.TopToBottom
        model: ScriptModel {
            values: Mitteilungen.neu
        }
        remove: Transition {
            NumberAnimation {
                property: "herein"
                to: 1
                duration: Bewegung.oeffnen * 0.6
                easing.type: Easing.InCubic
            }
        }
        displaced: Transition {
            NumberAnimation {
                properties: "y"
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        delegate: Einblendkarte {
            width: liste.width
            m: modelData
            seite: fenster.seite
            unten: fenster.unten
            ortX: (fenster.seite < 0 ? 0 : fenster.seite > 0 ? (fenster.screen?.width ?? 1920) - fenster.width : ((fenster.screen?.width ?? 1920) - fenster.width) / 2) + fenster.rand
            ortY: fenster.rand + y - liste.contentY + (fenster.unten ? (fenster.screen?.height ?? 1080) - fenster.height - Flaechen.untenBelegt : Flaechen.obenBelegt)
            schirmB: fenster.screen?.width ?? 1920
            schirmH: fenster.screen?.height ?? 1080
        }
    }
}
