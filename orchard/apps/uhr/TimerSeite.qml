import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.kalender
import "zeit.js" as Z

// Timer: mehrere gleichzeitig. Sie laufen in der Oberfläche weiter (dienste/Wecker), auch wenn die Uhr zu ist.
// Oben ein neuer Timer (Drehräder, Name, Vorlagen und zuletzt benutzte Zeiten), darunter die laufenden als Karten.
Item {
    id: wurzel

    property bool sichtbar: true
    // Fokus-Blöcke haben ihre eigene Seite.
    readonly property var liste: Wecker.timer.filter(t => t.art !== "fokus")
    readonly property var vorlagen: Einstellungen.wert("uhr.vorlagen", [])
    property real jetzt: Date.now()
    Timer {
        interval: 500
        repeat: true
        running: wurzel.visible && wurzel.sichtbar && wurzel.liste.some(t => t.ende > 0)
        triggeredOnStart: true
        onTriggered: wurzel.jetzt = Date.now()
    }
    readonly property int gewaehlt: stunden.wert * 3600 + minuten.wert * 60 + sekunden.wert
    function starten() {
        if (gewaehlt > 0)
            Wecker.timerNeu(gewaehlt, name.text.trim());
        name.text = "";
    }
    // Vorlage: Name und Dauer, z. B. „Tee · 4 Min.“. Gleicher Name ersetzt die alte.
    function vorlageSichern() {
        const n = name.text.trim() || kurz(gewaehlt);
        Einstellungen.setze("uhr.vorlagen", vorlagen.filter(v => v.name !== n).concat([{ name: n, dauer: gewaehlt }]).slice(-8));
    }
    function vorlageWeg(v) {
        Einstellungen.setze("uhr.vorlagen", vorlagen.filter(x => x.name !== v.name || x.dauer !== v.dauer));
    }
    function kurz(s) {
        return s % 60 === 0 ? (s >= 3600 && s % 3600 === 0 ? s / 3600 + Sprache.t(" Std.", " h") : s / 60 + Sprache.t(" Min.", " min")) : Z.dauer(s * 1000, false);
    }
    // Rest in ganzen Sekunden (die Anzeige ändert sich so höchstens einmal je Sekunde).
    function rest(t) {
        return t.ende > 0 ? Math.max(0, Math.ceil((t.ende - jetzt) / 1000)) : (t.rest ?? t.dauer);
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
            Repeater {
                model: [["Std.", "h"], ["Min.", "min"], ["Sek.", "s"]]
                Schrift {
                    required property var modelData
                    width: 84
                    horizontalAlignment: Text.AlignHCenter
                    stufe: "klein"
                    text: Sprache.t(modelData[0], modelData[1])
                }
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Rad {
                id: stunden
                bis: 24
                height: 130
            }
            Rad {
                id: minuten
                bis: 60
                height: 130
                Component.onCompleted: setze(5)
            }
            Rad {
                id: sekunden
                bis: 60
                height: 130
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Feld {
                id: name
                width: 200
                hinweis: Sprache.t("Name (frei)", "Label (optional)")
                // „fertig“ kommt auch beim Verlassen des Feldes – starten nur mit Enter (Fokus noch im Feld).
                onFertig: if (name.eingabe.activeFocus)
                    wurzel.starten()
            }
            Knopf {
                symbol: "bookmark_add"
                enabled: wurzel.gewaehlt > 0
                Accessible.name: Sprache.t("Als Vorlage sichern", "Save as preset")
                onGedrueckt: wurzel.vorlageSichern()
            }
            Knopf {
                aktiv: true
                symbol: "play_arrow"
                text: Sprache.t("Starten", "Start")
                enabled: wurzel.gewaehlt > 0
                onGedrueckt: wurzel.starten()
            }
        }
        // Vorlagen (mit Namen, Rechtsklick entfernt), dann zuletzt benutzte und feste Zeiten.
        Flow {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(wurzel.width - 2 * Rahmen.rand, 600)
            spacing: 6
            Repeater {
                model: wurzel.vorlagen
                Knopf {
                    required property var modelData
                    symbol: "bookmark"
                    symbolGroesse: 15
                    text: modelData.name + " · " + wurzel.kurz(modelData.dauer)
                    Accessible.description: Sprache.t("Rechtsklick entfernt die Vorlage", "Right-click removes the preset")
                    onGedrueckt: Wecker.timerNeu(modelData.dauer, modelData.name)
                    onRechts: wurzel.vorlageWeg(modelData)
                }
            }
            Repeater {
                model: {
                    const l = Wecker.zuletzt.slice();
                    for (const s of [60, 180, 300, 600, 900, 1800, 3600])
                        if (l.indexOf(s) < 0 && l.length < 8)
                            l.push(s);
                    return l.slice(0, Math.max(3, 9 - wurzel.vorlagen.length));
                }
                Knopf {
                    required property int modelData
                    text: wurzel.kurz(modelData)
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
            leftMargin: Rahmen.rand - 6
            rightMargin: Rahmen.rand - 6
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 210)))
        cellHeight: 236
        model: wurzel.liste
        delegate: Item {
            id: t
            required property var modelData
            readonly property int r: wurzel.rest(modelData)
            readonly property bool pausiert: modelData.ende === 0
            width: raster.cellWidth
            height: raster.cellHeight
            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                radius: Optik.kartenRundung
                color: Rahmen.karte
                border.width: 1
                border.color: Optik.kartenLinie
            }
            Ring {
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                y: 20
                width: 144
                height: 144
                anteil: t.modelData.dauer > 0 ? t.r / t.modelData.dauer : 0
                opacity: t.pausiert ? 0.5 : 1
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Z.dauer(t.r * 1000, false)
                        groesse: t.r >= 3600 ? 24 : 30
                        font.weight: Font.Light
                        font.features: { "tnum": 1 }
                    }
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 104
                        horizontalAlignment: Text.AlignHCenter
                        stufe: "klein"
                        text: t.pausiert ? Sprache.t("Angehalten", "Paused") : t.modelData.name || wurzel.kurz(t.modelData.dauer)
                    }
                }
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                y: ring.y + ring.height + 2
                width: parent.width - 40
                horizontalAlignment: Text.AlignHCenter
                stufe: "klein"
                visible: t.pausiert && t.modelData.name !== ""
                text: t.modelData.name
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
                    text: Sprache.t("+1 Min.", "+1 min")
                    Accessible.name: Sprache.t("Eine Minute dazu", "Add one minute")
                    onGedrueckt: Wecker.timerDazu(t.modelData.id, 60)
                }
                Knopf {
                    aktiv: true
                    symbol: t.pausiert ? "play_arrow" : "pause"
                    Accessible.name: t.pausiert ? Sprache.t("Weiter", "Resume") : Sprache.t("Anhalten", "Pause")
                    onGedrueckt: t.pausiert ? Wecker.timerWeiter(t.modelData.id) : Wecker.timerPause(t.modelData.id)
                }
            }
        }
    }
}
