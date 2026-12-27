import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "zeit.js" as Z

// Timer: mehrere gleichzeitig. Sie laufen in der Oberfläche weiter (dienste/Wecker), auch wenn die Uhr zu ist.
Item {
    id: wurzel

    property real jetzt: Date.now()
    Timer {
        interval: 250
        repeat: true
        running: wurzel.visible && Wecker.timer.some(t => t.ende > 0)
        onTriggered: wurzel.jetzt = Date.now()
    }
    function starten() {
        const s = stunden.wert * 3600 + minuten.wert * 60 + sekunden.wert;
        if (s > 0)
            Wecker.timerNeu(s, name.text.trim());
        name.text = "";
    }
    function rest(t) {
        return t.ende > 0 ? Math.max(0, t.ende - jetzt) : (t.rest ?? t.dauer) * 1000;
    }
    focus: visible
    Keys.onReturnPressed: starten()

    // ── Neuer Timer ──
    Column {
        id: neu
        anchors.horizontalCenter: parent.horizontalCenter
        y: 30
        spacing: 12
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Rad {
                id: stunden
                bis: 24
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -18
                    text: Sprache.t("Std.", "h")
                    leise: true
                    groesse: Optik.klein
                }
            }
            Rad {
                id: minuten
                bis: 60
                Component.onCompleted: setze(5)
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -18
                    text: Sprache.t("Min.", "min")
                    leise: true
                    groesse: Optik.klein
                }
            }
            Rad {
                id: sekunden
                bis: 60
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -18
                    text: Sprache.t("Sek.", "s")
                    leise: true
                    groesse: Optik.klein
                }
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Rectangle {
                width: 220
                height: 36
                radius: 12
                color: Optik.erhoben
                TextInput {
                    id: name
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Optik.text
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross
                    Schrift {
                        anchors.fill: parent
                        visible: name.text === ""
                        text: Sprache.t("Name (frei)", "Label (optional)")
                        leise: true
                    }
                }
            }
            Knopf {
                aktiv: true
                symbol: "play_arrow"
                text: Sprache.t("Starten", "Start")
                enabled: stunden.wert + minuten.wert + sekunden.wert > 0
                onGedrueckt: wurzel.starten()
            }
        }
        // Zuletzt benutzt und feste Vorschläge
        Flow {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(wurzel.width - 2 * Rahmen.rand, 560)
            spacing: 6
            Repeater {
                model: {
                    const l = Wecker.zuletzt.slice();
                    for (const s of [60, 180, 300, 600, 900, 1800, 3600])
                        if (l.indexOf(s) < 0 && l.length < 8)
                            l.push(s);
                    return l;
                }
                Knopf {
                    required property int modelData
                    text: modelData % 60 === 0 ? (modelData >= 3600 && modelData % 3600 === 0 ? modelData / 3600 + Sprache.t(" Std.", " h") : modelData / 60 + Sprache.t(" Min.", " min")) : Z.dauer(modelData * 1000, false)
                    onGedrueckt: Wecker.timerNeu(modelData, "")
                }
            }
        }
    }
    // ── Laufende Timer ──
    GridView {
        id: raster
        anchors {
            top: neu.bottom
            topMargin: 18
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: Rahmen.rand
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor((width - Rahmen.rand) / Math.max(1, Math.floor((width - Rahmen.rand) / 220)))
        cellHeight: 230
        model: Wecker.timer
        delegate: Item {
            id: t
            required property var modelData
            readonly property real r: wurzel.rest(modelData)
            readonly property real anteil: modelData.dauer > 0 ? r / (modelData.dauer * 1000) : 0
            width: raster.cellWidth
            height: raster.cellHeight
            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                radius: 18
                color: Optik.erhoben
            }
            Canvas {
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                y: 18
                width: 150
                height: 150
                property real a: t.anteil
                onAChanged: requestPaint()
                property color farbe: Optik.akzent
                property color grund: Optik.linie
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.lineWidth = 7;
                    c.lineCap = "round";
                    c.strokeStyle = grund;
                    c.beginPath();
                    c.arc(75, 75, 68, 0, 2 * Math.PI);
                    c.stroke();
                    c.strokeStyle = farbe;
                    c.beginPath();
                    c.arc(75, 75, 68, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * a);
                    c.stroke();
                }
                Column {
                    anchors.centerIn: parent
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Z.dauer(Math.ceil(t.r / 1000) * 1000, false)
                        groesse: 28
                        font.weight: Font.Light
                        font.features: { "tnum": 1 }
                    }
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 110
                        horizontalAlignment: Text.AlignHCenter
                        text: t.modelData.name || Z.dauer(t.modelData.dauer * 1000, false)
                        leise: true
                        groesse: Optik.klein
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 8
                Knopf {
                    symbol: "close"
                    Accessible.name: Sprache.t("Timer entfernen", "Remove timer")
                    onGedrueckt: Wecker.timerWeg(t.modelData.id)
                }
                Knopf {
                    aktiv: true
                    symbol: t.modelData.ende > 0 ? "pause" : "play_arrow"
                    Accessible.name: t.modelData.ende > 0 ? Sprache.t("Anhalten", "Pause") : Sprache.t("Weiter", "Resume")
                    onGedrueckt: t.modelData.ende > 0 ? Wecker.timerPause(t.modelData.id) : Wecker.timerWeiter(t.modelData.id)
                }
            }
        }
    }
}
