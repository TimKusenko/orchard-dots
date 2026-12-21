import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste
import "rand.js" as Rand

// Schmaler, unsichtbarer Streifen am Bildschirmrand: fährt die Maus hinein, klappt die Fläche auf.
// Ein Klick auf den Rand öffnet sofort. Kurz wieder hinausrutschen bricht nicht ab (Nachsicht).
// Beim Hinfahren leuchtet ein feiner Lichtsaum am Rand (abschaltbar).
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
    // Platz zwischen Bildschirmrand und Leiste: darin bleibt der Fühler, die Leisten-Knöpfe bleiben frei.
    readonly property int luft: !Einstellungen.wert("leiste.an", true) || Einstellungen.wert("leiste.lage", "oben") !== "oben" ? -1 : Einstellungen.wert("leiste.form", "voll") === "voll" ? 0 : Einstellungen.wert("leiste.abstand", 8)
    readonly property int dicke: Rand.dicke(Einstellungen.wert("raender.dicke", 5), quer, luft)
    readonly property bool zu: Flaechen.offen !== name
    property bool wartet: false // Verzögerung lief ab, während die Maus kurz draußen war

    function auf() {
        wartet = false;
        nachsicht.stop();
        if (zu)
            Flaechen.zeige(name, modelData.name);
    }

    screen: modelData
    visible: !Flaechen.gesperrt && (!vollbild || Einstellungen.wert("raender.imVollbild", false))
    anchors {
        top: quer
        left: rand === "links" || rand === "obenlinks"
        right: rand === "rechts" || rand === "obenrechts"
    }
    implicitWidth: ecke ? Math.round(modelData.width * Math.max(0.04, Math.min(0.2, (1 - (oben ? anteil : 0)) / 2 - 0.02))) : quer ? Math.round(modelData.width * anteil) : dicke
    implicitHeight: quer ? dicke : Math.round(modelData.height * anteil)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-rand"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    HoverHandler {
        id: zeiger
        onHoveredChanged: {
            if (hovered) {
                nachsicht.stop();
                if (fenster.wartet)
                    fenster.auf();
                else if (!verzoegerung.running)
                    verzoegerung.start();
            } else if (verzoegerung.running || fenster.wartet) {
                nachsicht.restart();
            }
        }
    }
    Timer {
        id: verzoegerung
        interval: Math.max(0, Math.min(1500, Einstellungen.wert("raender.verzoegerung", 120)))
        onTriggered: {
            const was = Rand.entscheide(zeiger.hovered, nachsicht.running);
            if (was === "auf")
                fenster.auf();
            else if (was === "warten")
                fenster.wartet = true;
        }
    }
    Timer {
        id: nachsicht
        interval: 250
        onTriggered: {
            fenster.wartet = false;
            verzoegerung.stop();
        }
    }
    TapHandler {
        onTapped: {
            fenster.wartet = false;
            verzoegerung.stop();
            Flaechen.oeffne(fenster.name);
        }
    }

    // Lichtsaum: eine feine Linie in Akzentfarbe, die zur Mitte (bei Ecken: zur Ecke) hin aufleuchtet.
    Rectangle {
        id: saum
        readonly property color voll: Qt.rgba(Optik.akzent.r, Optik.akzent.g, Optik.akzent.b, 0.95)
        readonly property color halb: Qt.rgba(Optik.akzent.r, Optik.akzent.g, Optik.akzent.b, 0.5)
        readonly property color leer: Qt.rgba(Optik.akzent.r, Optik.akzent.g, Optik.akzent.b, 0)
        x: fenster.rand === "rechts" ? parent.width - width : 0
        width: fenster.quer ? parent.width : Math.min(2, parent.width)
        height: fenster.quer ? Math.min(2, parent.height) : parent.height
        visible: opacity > 0
        opacity: Einstellungen.wert("raender.saum", true) && fenster.zu && (zeiger.hovered || fenster.wartet) ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        gradient: Gradient {
            orientation: fenster.quer ? Gradient.Horizontal : Gradient.Vertical
            GradientStop {
                position: 0
                color: fenster.rand === "obenlinks" ? saum.voll : saum.leer
            }
            GradientStop {
                position: 0.5
                color: fenster.ecke ? saum.halb : saum.voll
            }
            GradientStop {
                position: 1
                color: fenster.rand === "obenrechts" ? saum.voll : saum.leer
            }
        }
    }
}
