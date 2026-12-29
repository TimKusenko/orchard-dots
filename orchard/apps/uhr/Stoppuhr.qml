import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Stoppuhr mit Runden. Der Stand liegt in einer kleinen Datei, damit er das Schließen der App übersteht.
Item {
    id: wurzel

    property bool sichtbar: true
    readonly property bool hundertstel: Einstellungen.wert("uhr.hundertstel", true) === true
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
    // Runden als Text in die Zwischenablage (Tabelle zum Einfügen in Notizen oder Tabellen).
    function kopieren() {
        const zeilen = dauern.map((d, i) => Sprache.t("Runde ", "Lap ") + (i + 1) + "\t" + Z.dauer(d, true) + "\t" + Z.dauer(runden[i], true));
        zeilen.push(Sprache.t("Gesamt", "Total") + "\t" + Z.dauer(gesamt, true));
        Quickshell.clipboardText = zeilen.join("\n");
        kopiert.restart();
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
    // Läuft nur, solange Seite und Fenster zu sehen sind und die Uhr läuft; ohne Hundertstel viermal je Sekunde.
    Timer {
        interval: wurzel.hundertstel ? 33 : 250
        repeat: true
        running: wurzel.laeuft && wurzel.visible && wurzel.sichtbar
        onTriggered: wurzel.jetzt = Date.now()
    }
    Timer {
        id: kopiert
        interval: 1600
    }
    focus: visible
    Keys.onSpacePressed: startStopp()
    Keys.onReturnPressed: rundeOderReset()
    Keys.onPressed: e => {
        if (e.key === Qt.Key_C && (e.modifiers & Qt.ControlModifier) && runden.length > 0) {
            kopieren();
            e.accepted = true;
        }
    }

    Schrift {
        id: anzeige
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(16, parent.height * 0.07)
        text: Z.dauer(wurzel.gesamt, wurzel.hundertstel)
        groesse: Math.min(96, wurzel.width / 7.5)
        font.weight: Font.Thin
        font.features: { "tnum": 1 }
    }
    Schrift {
        id: rundeAnzeige
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: anzeige.bottom
        stufe: "klein"
        opacity: wurzel.runden.length > 0 ? 1 : 0
        text: Sprache.t("Runde ", "Lap ") + (wurzel.runden.length + 1) + "  ·  " + Z.dauer(wurzel.rundeJetzt, wurzel.hundertstel)
        font.features: { "tnum": 1 }
    }
    Row {
        id: knoepfe
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: rundeAnzeige.bottom
        anchors.topMargin: 18
        spacing: 28
        Repeater {
            model: 2
            Rectangle {
                id: k
                required property int index
                readonly property bool links: index === 0
                readonly property bool aus: links && !wurzel.laeuft && wurzel.gesamt === 0
                readonly property color ton: links ? Optik.text : wurzel.laeuft ? Optik.warnung : Optik.gut
                width: 80
                height: 80
                radius: 40
                color: links ? (km.containsMouse && !aus ? Optik.beruehrt : Optik.erhoben) : Qt.rgba(ton.r, ton.g, ton.b, km.containsMouse ? 0.28 : 0.2)
                border.width: 1
                border.color: links ? Optik.kartenLinie : Qt.rgba(ton.r, ton.g, ton.b, 0.35)
                opacity: aus ? 0.45 : km.pressed ? 0.75 : 1
                scale: km.pressed && Bewegung.federn ? 0.95 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Schrift {
                    anchors.centerIn: parent
                    text: k.links ? (wurzel.laeuft || wurzel.gesamt === 0 ? Sprache.t("Runde", "Lap") : Sprache.t("Zurück", "Reset")) : (wurzel.laeuft ? Sprache.t("Stopp", "Stop") : wurzel.gesamt > 0 ? Sprache.t("Weiter", "Resume") : Sprache.t("Start", "Start"))
                    color: k.ton
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: km
                    anchors.fill: parent
                    enabled: !k.aus
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: k.links ? wurzel.rundeOderReset() : wurzel.startStopp()
                }
                Accessible.role: Accessible.Button
                Accessible.name: k.links ? Sprache.t("Runde oder zurücksetzen (Enter)", "Lap or reset (Enter)") : Sprache.t("Start oder Stopp (Leertaste)", "Start or stop (Space)")
            }
        }
    }
    // ── Runden: Tabelle mit Rundenzeit und Gesamtzeit, schnellste grün, langsamste rot ──
    Item {
        id: tabelle
        anchors {
            top: knoepfe.bottom
            topMargin: 22
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(parent.width - 2 * Rahmen.rand, 600)
        visible: wurzel.gesamt > 0
        Item {
            id: spalten
            width: parent.width
            height: 28
            visible: wurzel.runden.length > 0
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                stufe: "abschnitt"
                text: Sprache.t("Runde", "Lap")
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width * 0.42
                stufe: "abschnitt"
                text: Sprache.t("Rundenzeit", "Lap time")
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: kopieKnopf.left
                anchors.rightMargin: 8
                stufe: "abschnitt"
                text: Sprache.t("Gesamt", "Total")
            }
            Knopf {
                id: kopieKnopf
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 26
                flach: true
                symbol: kopiert.running ? "check" : "content_copy"
                symbolGroesse: 15
                Accessible.name: Sprache.t("Runden kopieren (Strg+C)", "Copy laps (Ctrl+C)")
                onGedrueckt: wurzel.kopieren()
            }
        }
        ListView {
            id: liste
            anchors {
                top: spalten.visible ? spalten.bottom : parent.top
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // Neueste Runde oben, die laufende davor
            model: wurzel.gesamt > 0 ? wurzel.runden.length + 1 : 0
            delegate: Item {
                id: r
                required property int index
                readonly property int nr: wurzel.runden.length + 1 - index
                readonly property real d: index === 0 ? wurzel.rundeJetzt : wurzel.dauern[nr - 1]
                readonly property bool beste: index > 0 && d === wurzel.kuerzeste
                readonly property bool langsamste: index > 0 && d === wurzel.laengste
                readonly property color farbe: beste ? Optik.gut : langsamste ? Optik.warnung : Optik.text
                width: liste.width
                height: 40
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Sprache.t("Runde ", "Lap ") + r.nr
                        color: r.farbe
                        font.features: { "tnum": 1 }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: r.beste || r.langsamste
                        width: marke.implicitWidth + 12
                        height: 18
                        radius: 9
                        color: Qt.rgba(r.farbe.r, r.farbe.g, r.farbe.b, 0.16)
                        Schrift {
                            id: marke
                            anchors.centerIn: parent
                            groesse: Optik.klein - 1
                            font.weight: Font.DemiBold
                            color: r.farbe
                            text: r.beste ? Sprache.t("schnellste", "fastest") : Sprache.t("langsamste", "slowest")
                        }
                    }
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width * 0.42
                    text: Z.dauer(r.d, wurzel.hundertstel)
                    color: r.farbe
                    font.features: { "tnum": 1 }
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 34
                    leise: true
                    text: Z.dauer(r.index === 0 ? wurzel.gesamt : wurzel.runden[r.nr - 1], wurzel.hundertstel)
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
}
