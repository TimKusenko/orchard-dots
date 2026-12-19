import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine

// Kurze Anzeige bei Lautstärke und Helligkeit.
PanelWindow {
    id: fenster

    property string art: ""
    property bool bereit: false
    readonly property bool zeigt: zeit.running
    property real auf: zeigt ? 1 : 0
    Behavior on auf {
        NumberAnimation {
            duration: fenster.zeigt ? Bewegung.effekt : Bewegung.schliessen
        }
    }

    function zeige(was) {
        // Wer den Regler gerade selbst zieht, sieht ihn schon.
        if (!bereit || Flaechen.offen === "schnellzugriff")
            return;
        art = was;
        zeit.restart();
    }

    visible: auf > 0.001
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors.bottom: true
    margins.bottom: 110
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 240
    implicitHeight: 46
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-anzeige"
    color: "transparent"

    Timer {
        id: zeit
        interval: Math.max(500, Einstellungen.wert("anzeige.dauer", 1600))
    }
    Timer {
        // Die ersten Meldungen nach dem Start sind keine Änderungen.
        running: true
        interval: 2500
        onTriggered: fenster.bereit = true
    }
    Connections {
        target: Ton
        function onLautChanged() {
            fenster.zeige("ton");
        }
        function onStummChanged() {
            fenster.zeige("ton");
        }
    }
    Connections {
        target: Helligkeit
        function onRohChanged() {
            fenster.zeige("hell");
        }
    }

    Item {
        anchors.fill: parent
        opacity: fenster.auf
        scale: 0.92 + 0.08 * fenster.auf
        Flaeche {
            anchors.fill: parent
            radius: height / 2
            ortX: ((fenster.screen?.width ?? 1920) - width) / 2
            ortY: (fenster.screen?.height ?? 1080) - 110 - height
            schirmB: fenster.screen?.width ?? 1920
            schirmH: fenster.screen?.height ?? 1080
        }
        Regler {
            anchors.fill: parent
            anchors.margins: 6
            symbol: fenster.art === "hell" ? "light_mode" : Ton.symbol
            wert: fenster.art === "hell" ? Helligkeit.wert : Ton.stumm ? 0 : Ton.laut
            Behavior on wert {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
        }
    }
}
