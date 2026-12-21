import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import qs.module.terminal

// Lebendige Vorschau des Terminals: Farben, Schrift, Deckkraft, Prompt und Reiter nachgezeichnet.
// Darunter die Farbschemata zum Anklicken.
Column {
    id: wurzel
    spacing: 12

    readonly property var f: Schema.farben
    readonly property string stil: Einstellungen.wert("terminal.prompt", "pillen")
    readonly property string schrift: Einstellungen.wert("terminal.schrift", "JetBrainsMono Nerd Font")
    readonly property int punkt: Math.max(10, Math.min(15, Math.round(Einstellungen.wert("terminal.schriftGroesse", 12) * 1.1)))
    readonly property real zeile: punkt * 1.55 * Math.max(0.8, Math.min(1.6, Einstellungen.wert("terminal.zeilenhoehe", 105) / 100))
    function farbe(n) {
        return !f ? "transparent" : n === "text" ? f.text : n === "akzent" ? f.akzent : n === "auf" ? f.aufAkzent : n === "flaeche" ? f.flaeche : f.farben[n];
    }
    // Ein Stück: [text, farbe, grund (leer: keiner), fett]
    readonly property var prompt: {
        const ort = "~/projekt";
        if (stil === "pillen")
            return [[[ort, "auf", "akzent", true], [" ", "text"], ["\ue0a0 main", "text", "flaeche"], ["~2", 3, "flaeche"], [" ", "text"], ["1.2s", "text", "flaeche"]]];
        if (stil === "zeilen")
            return [[["╭╴", 8], [ort, "akzent", "", true], [" \ue0a0 main", 5], [" ~2", 3], [" 1.2s", 8]], [["╰╴", 8]]];
        if (stil === "schlicht")
            return [[[ort, "akzent", "", true], [" \ue0a0 main", 5], [" ~2", 3], [" 1.2s", 8], [" ", "text"]]];
        return [[["projekt", "akzent", "", true], [" ", "text"]]];
    }
    function mitBefehl(zeilen, befehl) {
        const l = zeilen.map(z => z.slice());
        if (stil === "pillen")
            l.push([]);
        l[l.length - 1] = l[l.length - 1].concat([["❯ ", stil === "pillen" ? "akzent" : 2, "", true]], befehl);
        return l;
    }
    readonly property var zeilen: mitBefehl(prompt, [["ll", "text"]]).concat([
        [["\uf07b ", 4], ["docs", 4, "", true], ["       vor 2 Stunden", 8]],
        [["\uf07b ", 4], ["src", 4, "", true], ["        gestern", 8]],
        [["\uf48a ", 3], ["README.md", 3], ["  2,1k  gerade eben", 8]],
        [["\uf489 ", 2], ["start.sh", 2, "", true], ["   412  vor 3 Tagen", 8]]
    ]).concat(mitBefehl(prompt, [["git st", 2], ["atus", 8]]))

    ClippingRectangle {
        id: buehne
        width: parent.width
        height: 34 + 30 + wurzel.zeilen.length * wurzel.zeile + 2 * Math.min(24, Einstellungen.wert("terminal.innenabstand", 14))
        radius: Math.max(8, Optik.kartenRundung - 4)
        color: Optik.grund
        Image {
            anchors.fill: parent
            source: Bild.quelle
            sourceSize: Qt.size(900, 506)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            id: fenster
            anchors.fill: parent
            anchors.margins: 16
            radius: 12
            color: Qt.alpha(Qt.color(wurzel.f ? wurzel.f.grund : Optik.grund), Einstellungen.wert("terminal.deckkraft", 88) / 100)
            border.width: 1
            border.color: Qt.alpha(Qt.color(wurzel.f ? wurzel.f.akzent : Optik.akzent), 0.6)

            Row {
                id: reiter
                visible: Einstellungen.wert("terminal.reiter", "oben") !== "aus"
                x: 12
                y: Einstellungen.wert("terminal.reiter", "oben") === "unten" ? fenster.height - height - 8 : 8
                spacing: 6
                Repeater {
                    model: [["projekt", true], ["notizen", false]]
                    Rectangle {
                        required property var modelData
                        width: titel.implicitWidth + 22
                        height: wurzel.punkt + 10
                        radius: height / 2
                        color: modelData[1] ? wurzel.farbe("akzent") : wurzel.farbe("flaeche")
                        Text {
                            id: titel
                            anchors.centerIn: parent
                            text: parent.modelData[0]
                            color: parent.modelData[1] ? wurzel.farbe("auf") : wurzel.farbe("text")
                            font.family: wurzel.schrift
                            font.pixelSize: wurzel.punkt - 1
                            font.bold: parent.modelData[1]
                        }
                    }
                }
            }
            Column {
                x: Math.min(24, Einstellungen.wert("terminal.innenabstand", 14))
                y: (reiter.visible && reiter.y < 20 ? reiter.height + 14 : 8) + Math.min(16, Einstellungen.wert("terminal.innenabstand", 14) / 2)
                Repeater {
                    model: wurzel.zeilen
                    Row {
                        required property var modelData
                        height: wurzel.zeile
                        Repeater {
                            model: parent.modelData
                            Item {
                                required property var modelData
                                readonly property bool pille: (modelData[2] ?? "") !== ""
                                width: stueck.implicitWidth + (pille ? wurzel.punkt : 0)
                                height: wurzel.zeile
                                Rectangle {
                                    visible: parent.pille
                                    anchors.fill: parent
                                    anchors.topMargin: 2
                                    anchors.bottomMargin: 2
                                    radius: height / 2
                                    color: parent.pille ? wurzel.farbe(parent.modelData[2]) : "transparent"
                                }
                                Text {
                                    id: stueck
                                    anchors.centerIn: parent
                                    text: parent.modelData[0]
                                    color: wurzel.farbe(parent.modelData[1])
                                    font.family: wurzel.schrift
                                    font.pixelSize: wurzel.punkt
                                    font.bold: parent.modelData[3] === true
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Flow {
        id: schemata
        readonly property int spalten: Math.max(3, Math.min(5, Math.floor((width + 8) / 128)))
        width: parent.width
        spacing: 8
        Repeater {
            model: Schema.liste
            Rectangle {
                id: kachel
                required property var modelData
                readonly property var s: Schema.seite(modelData)
                readonly property bool an: Einstellungen.wert("terminal.farben", "orchard") === modelData.id
                width: Math.floor((schemata.width - (schemata.spalten - 1) * 8) / schemata.spalten)
                height: 62
                radius: Math.max(8, Optik.kartenRundung - 6)
                color: s.grund
                border.width: an || activeFocus ? 2 : 1
                border.color: an || activeFocus ? Optik.akzent : Optik.linie
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: Sprache.t(modelData.de, modelData.en)
                Accessible.checked: an
                Accessible.onPressAction: waehle()
                Keys.onReturnPressed: waehle()
                Keys.onSpacePressed: waehle()
                function waehle() {
                    Einstellungen.setze("terminal.farben", modelData.id);
                }
                Row {
                    x: 10
                    y: 9
                    spacing: 4
                    Repeater {
                        model: [kachel.s.akzent, kachel.s.farben[1], kachel.s.farben[2], kachel.s.farben[3], kachel.s.farben[5]]
                        Rectangle {
                            required property string modelData
                            width: 9
                            height: 9
                            radius: 4.5
                            color: modelData
                        }
                    }
                }
                Text {
                    x: 10
                    y: 32
                    width: parent.width - (kachel.an ? 38 : 20)
                    text: Sprache.t(kachel.modelData.de, kachel.modelData.en)
                    color: kachel.s.text
                    elide: Text.ElideRight
                    font.family: Optik.schrift
                    font.pixelSize: Optik.klein
                    font.weight: kachel.an ? Font.DemiBold : Font.Normal
                }
                Symbol {
                    visible: kachel.an
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    name: "check_circle"
                    voll: true
                    groesse: 16
                    color: kachel.s.akzent
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: kachel.waehle()
                }
            }
        }
    }
}
