import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine

// Neue Mitteilungen als Banner in der gewählten Ecke. Mehrere liegen leicht versetzt als Stapel
// übereinander (höchstens drei zu sehen, dazu „+N“); unter der Maus fächert der Stapel auf.
PanelWindow {
    id: fenster

    readonly property string lage: Einstellungen.wert("mitteilungen.lage", "obenrechts")
    readonly property bool unten: lage.startsWith("unten")
    readonly property int seite: lage.endsWith("links") ? -1 : lage.endsWith("rechts") ? 1 : 0 // 0 = Mitte
    readonly property real breite: Math.max(280, Math.min(520, Einstellungen.wert("mitteilungen.breite", 360)))
    readonly property real rand: 12
    readonly property var sicht: Mitteilungen.neu.slice(0, 3)
    readonly property int uebrig: Mitteilungen.neu.length - sicht.length
    property bool tippt: false
    readonly property bool auf: zeiger.hovered || tippt
    readonly property real versatz: 8
    readonly property real abstand: 10

    // Natürliche Höhe jeder sichtbaren Karte, nach id.
    property var hoehen: ({})
    function merkeHoehe(m, h) {
        if (!m || hoehen[m.id] === h)
            return;
        const n = Object.assign({}, hoehen);
        n[m.id] = h;
        hoehen = n;
    }
    function hoehe(i) {
        return hoehen[sicht[i]?.id] ?? 76;
    }
    // Abstand der Karte i vom vorderen Rand des Stapels (oben, bzw. unten bei „unten“).
    function von(i) {
        if (!auf)
            return i * versatz;
        let y = 0;
        for (let j = 0; j < i; j++)
            y += hoehe(j) + abstand;
        return y;
    }
    readonly property real stapelHoehe: {
        const n = sicht.length;
        if (n === 0)
            return 0;
        return auf ? von(n - 1) + hoehe(n - 1) : hoehe(0) + (n - 1) * versatz;
    }
    readonly property real gesamt: stapelHoehe + (uebrig > 0 ? mehr.height + abstand : 0)

    visible: Mitteilungen.neu.length > 0 && !Mitteilungen.zentraleOffen || nachlauf.running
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
    // Tastatur nur, solange jemand im Antwortfeld schreibt (Esc bricht ab).
    WlrLayershell.keyboardFocus: tippt ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    // Neben dem Stapel gehen Klicks durch. Etwas Rand bleibt für das Schließen-Kreuz auf der Ecke.
    mask: Region {
        x: fenster.rand - 9
        y: (fenster.unten ? fenster.height - fenster.gesamt - fenster.rand : fenster.rand) - 9
        width: fenster.breite + 18
        height: fenster.sicht.length > 0 ? fenster.gesamt + 18 : 0
    }
    Timer {
        // Das Fenster bleibt, bis die letzte Karte hinausgeglitten ist.
        id: nachlauf
        interval: Bewegung.oeffnen + 60
    }
    Connections {
        target: Mitteilungen
        function onNeuChanged() {
            if (Mitteilungen.neu.length === 0) {
                nachlauf.restart();
                fenster.tippt = false;
            }
        }
    }

    Item {
        id: stapel
        x: fenster.rand
        y: fenster.unten ? fenster.height - fenster.rand - fenster.gesamt : fenster.rand
        width: fenster.breite
        height: fenster.gesamt
        HoverHandler {
            id: zeiger
            margin: 9
        }

        Repeater {
            model: ScriptModel {
                values: fenster.sicht
            }
            Einblendkarte {
                id: karte
                width: stapel.width
                seite: fenster.seite
                unten: fenster.unten
                auf: fenster.auf
                haelt: fenster.auf
                vorneHoehe: fenster.hoehe(0)
                readonly property real ziel: fenster.unten ? fenster.stapelHoehe - fenster.von(index) - height + (fenster.uebrig > 0 ? mehr.height + fenster.abstand : 0) : fenster.von(index)
                y: ziel
                Behavior on y {
                    enabled: Bewegung.an
                    NumberAnimation {
                        duration: Bewegung.effekt * 1.4
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Bewegung.weich
                    }
                }
                onNatuerlichChanged: fenster.merkeHoehe(m, natuerlich)
                Component.onCompleted: fenster.merkeHoehe(m, natuerlich)
                onTipptChanged: fenster.tippt = tippt
                ortX: (fenster.seite < 0 ? 0 : fenster.seite > 0 ? (fenster.screen?.width ?? 1920) - fenster.width : ((fenster.screen?.width ?? 1920) - fenster.width) / 2) + fenster.rand
                ortY: stapel.y + y + (fenster.unten ? (fenster.screen?.height ?? 1080) - fenster.height - Flaechen.untenBelegt : Flaechen.obenBelegt)
                schirmB: fenster.screen?.width ?? 1920
                schirmH: fenster.screen?.height ?? 1080
            }
        }

        // Mehr als drei: ein kleiner Hinweis, der die Zentrale öffnet.
        Item {
            id: mehr
            visible: fenster.uebrig > 0
            width: mehrText.implicitWidth + 28
            height: 28
            anchors.horizontalCenter: parent.horizontalCenter
            y: fenster.unten ? 0 : fenster.stapelHoehe + fenster.abstand
            Flaeche {
                anchors.fill: parent
                radius: height / 2
                deckung: Math.min(0.97, Optik.deckung + 0.1)
                ortX: stapel.x + mehr.x
                ortY: stapel.y + mehr.y
            }
            Schrift {
                id: mehrText
                anchors.centerIn: parent
                text: Sprache.t("+" + fenster.uebrig + " weitere", "+" + fenster.uebrig + " more")
                groesse: Optik.klein
                font.weight: Font.DemiBold
            }
            TapHandler {
                onTapped: Flaechen.oeffne("mitteilungen")
            }
            Accessible.role: Accessible.Button
            Accessible.name: mehrText.text
        }
    }
}
