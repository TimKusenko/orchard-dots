import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.dienste
import qs.bausteine

// Ein Banner im Stapel. Klick löst die Standardaktion aus, seitlich wischen schiebt es in die Zentrale.
// Kein Zeitbalken: es geht nach der eingestellten Dauer von selbst, unter der Maus bleibt es.
// Dringendes bleibt, bis man es schließt.
Item {
    id: wurzel

    required property var modelData
    required property int index
    property var m: modelData
    property int seite: 1
    property bool unten: false
    property bool auf: false // Stapel aufgefächert
    property bool haelt: false // Maus auf dem Stapel oder jemand tippt
    property real vorneHoehe: 80 // Höhe der vordersten Karte: dahinter liegende nehmen sie an
    property real ortX: 0
    property real ortY: 0
    property real schirmB: 1920
    property real schirmH: 1080
    readonly property real natuerlich: inhalt.implicitHeight
    readonly property bool hinten: !auf && index > 0
    readonly property alias tippt: inhalt.tippt
    readonly property bool dringend: m?.urgency === NotificationUrgency.Critical
    readonly property int dauer: (m?.expireTimeout ?? 0) > 0 ? Math.min(30000, Math.max(2000, m.expireTimeout)) : Math.max(2000, Einstellungen.wert("mitteilungen.dauer", 6000))
    property real herein: Bewegung.mitteilungen ? 1 : 0 // 1 = draußen
    property bool geht: false

    height: hinten ? vorneHoehe : natuerlich
    z: -index
    scale: hinten ? 1 - 0.05 * index : 1
    transformOrigin: unten ? Item.Top : Item.Bottom
    opacity: 1 - Math.max(Math.min(1, Math.abs(karte.x) / width), herein)
    Behavior on height {
        enabled: Bewegung.an && wurzel.herein < 0.01
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }

    NumberAnimation on herein {
        id: rein
        to: 0
        duration: Bewegung.mitteilungen ? Bewegung.oeffnen : 0
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Bewegung.weich
    }
    SequentialAnimation {
        id: raus
        NumberAnimation {
            target: wurzel
            property: "herein"
            to: 1
            duration: Bewegung.mitteilungen ? Bewegung.schliessen * 1.5 : 0
            easing.type: Easing.InCubic
        }
        ScriptAction {
            script: Mitteilungen.verbirg(wurzel.m)
        }
    }
    function weg() {
        if (geht)
            return;
        geht = true;
        rein.stop();
        raus.start();
    }

    // Ein einziger Wecker je Banner (keine Ticks): läuft neu an, sobald die Maus geht.
    Timer {
        interval: wurzel.dauer
        running: !wurzel.dringend && !wurzel.haelt && !zug.active && !wurzel.geht && wurzel.herein < 0.01
        onTriggered: wurzel.weg()
    }
    HoverHandler {
        id: schwebt
        margin: 8
    }

    Item {
        id: karte
        width: parent.width
        height: parent.height
        transform: Translate {
            x: wurzel.seite * wurzel.herein * (wurzel.width + 30)
            y: wurzel.seite === 0 ? (wurzel.unten ? 1 : -1) * wurzel.herein * 60 : 0
        }
        Behavior on x {
            enabled: !zug.active
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.OutCubic
            }
        }
        Flaeche {
            anchors.fill: parent
            radius: Math.min(Optik.rundung, 22)
            deckung: Math.min(0.97, Optik.deckung + (wurzel.hinten ? 0.14 : 0.08))
            ortX: wurzel.ortX
            ortY: wurzel.ortY
            schirmB: wurzel.schirmB
            schirmH: wurzel.schirmH
        }
        Rectangle {
            anchors.fill: parent
            visible: wurzel.dringend && !wurzel.hinten
            radius: Math.min(Optik.rundung, 22)
            color: "transparent"
            border.width: 1.5
            border.color: Qt.alpha(Optik.warnung, 0.7)
        }
        DragHandler {
            id: zug
            enabled: !wurzel.hinten
            yAxis.enabled: false
            onActiveChanged: if (!active) {
                if (Math.abs(karte.x) > wurzel.width * 0.3)
                    wurzel.weg();
                else
                    karte.x = 0;
            }
        }
        TapHandler {
            enabled: !wurzel.hinten
            onTapped: {
                const m = wurzel.m;
                m?.actions.find(x => x.identifier === "default")?.invoke();
                m?.dismiss();
            }
        }
        Mitteilung {
            id: inhalt
            width: parent.width
            opacity: wurzel.hinten ? 0 : 1
            visible: opacity > 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            m: wurzel.m
            schwebt: schwebt.hovered && !wurzel.hinten
            aktionenImmer: wurzel.dringend
            zeilen: 4
            mehr: Mitteilungen.dazu[wurzel.m?.id] ?? 0
            onZu: wurzel.m?.dismiss()
        }
    }
}
