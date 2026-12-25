import QtQuick
import Quickshell
import qs.dienste

// Eine heiße Ecke: Maus ganz in die Ecke, kurz warten, dann passiert die gewählte Aktion.
// Nur ein winziges Quadrat in der Ecke nimmt die Maus; das Leuchten darum herum ist reine Optik.
// Liegt mit den Fühlern des Bildschirms in einem gemeinsamen Fenster (Raender.qml), dessen Maske nur das Quadrat durchlässt.
Item {
    id: fenster

    required property var schirm
    required property var modelData // { ecke, aktion }
    readonly property string ecke: modelData.ecke // untenLinks, untenRechts, obenLinks
    readonly property string aktion: modelData.aktion
    signal ausgeloest(string was, string bildschirm)

    readonly property bool links: ecke !== "untenRechts"
    readonly property bool unten: ecke !== "obenLinks"
    readonly property int fuehler: Math.max(2, Math.min(12, Einstellungen.wert("ecken.groesse", 4)))
    property bool bereit: true // erst nach dem Verlassen wieder auslösbar
    // Das Quadrat, das die Maus nimmt, in Fenster-Koordinaten (für die Maske).
    readonly property rect bereich: Qt.rect(x + sensor.x, y + sensor.y, fuehler, fuehler)

    width: 96
    height: 96
    x: links ? 0 : (parent?.width ?? 0) - width
    y: unten ? (parent?.height ?? 0) - height : 0
    clip: true // das Leuchten bleibt in seinem Viertelkreis wie früher im eigenen Fenster

    Item {
        id: sensor
        x: fenster.links ? 0 : fenster.width - fenster.fuehler
        y: fenster.unten ? fenster.height - fenster.fuehler : 0
        width: fenster.fuehler
        height: fenster.fuehler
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
        TapHandler {
            onTapped: {
                warte.stop();
                fenster.bereit = false;
                puls.restart();
                fenster.ausgeloest(fenster.aktion, fenster.schirm.name);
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
