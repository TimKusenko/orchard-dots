import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import qs.dienste
import qs.bausteine

PanelWindow {
    id: fenster

    visible: Mitteilungen.neu.length > 0
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors.top: true
    anchors.right: true
    margins.top: 10
    margins.right: 10
    implicitWidth: 360
    implicitHeight: Math.max(1, liste.height)
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-mitteilungen"
    color: "transparent"

    Column {
        id: liste
        width: parent.width
        spacing: 8
        Repeater {
            model: ScriptModel {
                values: Mitteilungen.neu
            }
            Item {
                id: teil
                required property var modelData
                width: liste.width
                height: karte.implicitHeight
                Flaeche {
                    anchors.fill: parent
                    ortX: (fenster.screen?.width ?? 1920) - fenster.width - 10
                    ortY: 44 + teil.y
                    schirmB: fenster.screen?.width ?? 1920
                    schirmH: fenster.screen?.height ?? 1080
                }
                MitteilungsKarte {
                    id: karte
                    anchors.fill: parent
                    m: teil.modelData
                    onWeg: teil.modelData.dismiss()
                }
                transform: Translate {
                    id: herein
                }
                NumberAnimation {
                    running: true
                    target: herein
                    property: "x"
                    from: Bewegung.an ? 380 : 0
                    to: 0
                    duration: Bewegung.oeffnen
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.weich
                }
                Timer {
                    // Dringende bleiben stehen, bis man sie wegräumt.
                    running: !karte.beruehrt && teil.modelData.urgency !== NotificationUrgency.Critical
                    interval: teil.modelData.expireTimeout > 0 ? Math.min(30000, Math.max(2000, teil.modelData.expireTimeout * 1000)) : Math.max(1500, Einstellungen.wert("mitteilungen.dauer", 6000))
                    onTriggered: Mitteilungen.verbirg(teil.modelData)
                }
            }
        }
    }
}
