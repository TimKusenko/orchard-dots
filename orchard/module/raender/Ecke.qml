import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste

// Eine heiße Ecke: Maus ganz in die Ecke, kurz warten, dann passiert die gewählte Aktion.
// Nur ein winziges Quadrat in der Ecke nimmt die Maus; das Leuchten darum herum ist reine Optik.
PanelWindow {
    id: fenster

    required property var modelData // { schirm, ecke, aktion }
    readonly property var schirm: modelData.schirm
    readonly property string ecke: modelData.ecke // untenLinks, untenRechts, obenLinks
    readonly property string aktion: modelData.aktion
    signal ausgeloest(string was, string bildschirm)

    readonly property bool links: ecke !== "untenRechts"
    readonly property bool unten: ecke !== "obenLinks"
    readonly property int fuehler: Math.max(2, Math.min(12, Einstellungen.wert("ecken.groesse", 4)))
    readonly property bool vollbild: Hyprland.monitorFor(schirm)?.activeWorkspace?.hasFullscreen ?? false
    property bool bereit: true // erst nach dem Verlassen wieder auslösbar

    screen: schirm
    visible: !Flaechen.gesperrt && (!vollbild || Einstellungen.wert("raender.imVollbild", false))
    anchors {
        top: !unten
        bottom: unten
        left: links
        right: !links
    }
    implicitWidth: 96
    implicitHeight: 96
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-ecke"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {
        x: fenster.links ? 0 : fenster.width - fenster.fuehler
        y: fenster.unten ? fenster.height - fenster.fuehler : 0
        width: fenster.fuehler
        height: fenster.fuehler
    }

    HoverHandler {
        id: zeiger
        onHoveredChanged: {
            if (hovered && fenster.bereit)
                warte.restart();
            else if (!hovered) {
                warte.stop();
                fenster.bereit = true;
            }
        }
    }
    Timer {
        id: warte
        // Kleine Verzögerung gegen Versehen.
        interval: Math.max(0, Math.min(1500, Einstellungen.wert("ecken.verzoegerung", 250)))
        onTriggered: {
            fenster.bereit = false;
            puls.restart();
            fenster.ausgeloest(fenster.aktion, fenster.schirm.name);
        }
    }
    TapHandler {
        onTapped: {
            warte.stop();
            fenster.bereit = false;
            puls.restart();
            fenster.ausgeloest(fenster.aktion, fenster.schirm.name);
        }
    }

    // Leuchten: ein weicher Viertelkreis in Akzentfarbe, beim Warten leise, beim Auslösen ein Puls.
    readonly property bool leuchtet: Einstellungen.wert("ecken.leuchten", true)
    component Schein: Item {
        width: 192
        height: 192
        x: fenster.links ? -width / 2 : fenster.width - width / 2
        y: fenster.unten ? fenster.height - height / 2 : -height / 2
        visible: fenster.leuchtet && opacity > 0.01
        Repeater {
            // Viele feine Ringe ergeben einen weichen Verlauf ohne Shader.
            model: 8
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: parent.width * (1 - index * 0.11)
                height: width
                radius: width / 2
                color: Optik.akzent
                opacity: 0.1
            }
        }
    }
    Schein {
        scale: 0.55
        opacity: warte.running ? 0.5 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: warte.running ? warte.interval : Bewegung.effekt
                easing.type: Easing.OutCubic
            }
        }
    }
    Schein {
        id: licht
        opacity: 0
        scale: 0.6
    }
    ParallelAnimation {
        id: puls
        NumberAnimation {
            target: licht
            property: "scale"
            from: 0.6
            to: 1.05
            duration: Bewegung.oeffnen * 0.7
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: licht
            property: "opacity"
            from: 0.85
            to: 0
            duration: Bewegung.oeffnen
            easing.type: Easing.InOutQuad
        }
    }
}
