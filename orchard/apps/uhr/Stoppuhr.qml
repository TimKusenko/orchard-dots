import QtQuick
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Stoppuhr mit Runden. Der Stand liegt in einer kleinen Datei, damit er das Schließen der App übersteht.
Item {
    id: wurzel

    property real start: 0 // Zeitpunkt des letzten Starts, 0 = steht
    property real gesammelt: 0 // ms vor dem letzten Start
    property var runden: [] // Gesamtzeiten am Ende jeder Runde (ms), neueste zuletzt
    property real jetzt: Date.now()
    readonly property bool laeuft: start > 0
    readonly property real gesamt: gesammelt + (laeuft ? jetzt - start : 0)
    readonly property real rundeJetzt: gesamt - (runden.length > 0 ? runden[runden.length - 1] : 0)
    readonly property var dauern: runden.map((r, i) => r - (i > 0 ? runden[i - 1] : 0))
    readonly property real kuerzeste: dauern.length > 1 ? Math.min.apply(null, dauern) : -1
    readonly property real laengste: dauern.length > 1 ? Math.max.apply(null, dauern) : -1

    function startStopp() {
        if (laeuft) {
            gesammelt += Date.now() - start;
            start = 0;
        } else
            start = Date.now();
        jetzt = Date.now();
        sichern();
    }
    function rundeOderReset() {
        if (laeuft)
            runden = runden.concat([gesamt]);
        else {
            gesammelt = 0;
            runden = [];
        }
        sichern();
    }
    function sichern() {
        datei.setText(JSON.stringify({ start: start, gesammelt: gesammelt, runden: runden }) + "\n");
    }
    FileView {
        id: datei
        path: Einstellungen.zustandOrdner + "/stoppuhr.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        Component.onCompleted: {
            try {
                const o = JSON.parse(text() || "{}");
                wurzel.start = o.start ?? 0;
                wurzel.gesammelt = o.gesammelt ?? 0;
                wurzel.runden = o.runden ?? [];
            } catch (e) {}
        }
    }
    // Läuft nur, solange die Seite zu sehen ist und die Uhr läuft.
    Timer {
        interval: 33
        repeat: true
        running: wurzel.laeuft && wurzel.visible
        onTriggered: wurzel.jetzt = Date.now()
    }
    focus: visible
    Keys.onSpacePressed: startStopp()
    Keys.onReturnPressed: rundeOderReset()

    Schrift {
        id: anzeige
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(20, parent.height * 0.1)
        text: Z.dauer(wurzel.gesamt, true)
        groesse: Math.min(96, wurzel.width / 7)
        font.weight: Font.Thin
        font.features: { "tnum": 1 }
    }
    Row {
        id: knoepfe
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: anzeige.bottom
        anchors.topMargin: 20
        spacing: 24
        Repeater {
            model: 2
            Rectangle {
                id: k
                required property int index
                readonly property bool links: index === 0
                width: 84
                height: 84
                radius: 42
                color: links ? Optik.erhoben : (wurzel.laeuft ? Qt.rgba(0.94, 0.27, 0.27, 0.2) : Qt.rgba(0.13, 0.77, 0.37, 0.2))
                opacity: links && !wurzel.laeuft && wurzel.gesamt === 0 ? 0.5 : km.pressed ? 0.7 : 1
                Schrift {
                    anchors.centerIn: parent
                    text: k.links ? (wurzel.laeuft || wurzel.gesamt === 0 ? Sprache.t("Runde", "Lap") : Sprache.t("Zurück", "Reset")) : (wurzel.laeuft ? Sprache.t("Stopp", "Stop") : Sprache.t("Start", "Start"))
                    color: k.links ? Optik.text : (wurzel.laeuft ? "#ef4444" : "#22c55e")
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: km
                    anchors.fill: parent
                    enabled: !(k.links && !wurzel.laeuft && wurzel.gesamt === 0)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: k.links ? wurzel.rundeOderReset() : wurzel.startStopp()
                }
                Accessible.role: Accessible.Button
                Accessible.name: k.links ? Sprache.t("Runde oder zurücksetzen (Enter)", "Lap or reset (Enter)") : Sprache.t("Start oder Stopp (Leertaste)", "Start or stop (Space)")
            }
        }
    }
    ListView {
        id: liste
        anchors {
            top: knoepfe.bottom
            topMargin: 24
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(parent.width - 2 * Rahmen.rand, 560)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Neueste Runde oben, die laufende davor
        model: wurzel.gesamt > 0 ? wurzel.runden.length + 1 : 0
        delegate: Item {
            id: r
            required property int index
            readonly property int nr: wurzel.runden.length + 1 - index
            readonly property real d: index === 0 ? wurzel.rundeJetzt : wurzel.dauern[nr - 1]
            readonly property color farbe: index > 0 && d === wurzel.kuerzeste ? "#22c55e" : index > 0 && d === wurzel.laengste ? "#ef4444" : Optik.text
            width: liste.width
            height: 44
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Runde ", "Lap ") + r.nr
                color: r.farbe
            }
            Schrift {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Z.dauer(r.d, true)
                color: r.farbe
                font.features: { "tnum": 1 }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Optik.linie
                opacity: 0.6
            }
        }
    }
}
