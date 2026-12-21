import QtQuick
import qs.dienste
import qs.bausteine
import "Zeilen.js" as Zeilen

// Die Notiz gesetzt: Überschriften, Listen, Aufgaben zum Anklicken, Verweise.
// Ein Klick in den Text springt an dieselbe Stelle zum Schreiben.
Column {
    id: wurzel

    property string text: ""
    signal bearbeite(int zeile)
    signal haken(int zeile)
    signal verweis(string ziel)

    readonly property var stil: ({
            akzent: String(Optik.akzent),
            mono: "JetBrainsMono Nerd Font",
            grund: Optik.dunkel ? "#2b2d33" : "#e3e4e9"
        })
    readonly property var bloecke: Zeilen.bloecke(text, stil)
    spacing: 4

    component Absatz: Text {
        width: parent.width
        textFormat: Text.RichText // nur Tags aus markdown.js, alles andere ist entschärft
        wrapMode: Text.Wrap
        color: Optik.text
        font.family: Optik.schrift
        font.pixelSize: Optik.gross + 2
        lineHeight: 1.18
        onLinkActivated: ziel => wurzel.verweis(ziel)
        HoverHandler {
            cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
        }
    }

    Repeater {
        model: wurzel.bloecke
        Item {
            id: block
            required property var modelData
            readonly property var b: modelData
            width: wurzel.width
            height: b.art === "leer" ? 10 : b.art === "linie" ? 22 : inhalt.y + inhalt.height + (b.art === "titel" ? 4 : 2)
            TapHandler {
                onTapped: wurzel.bearbeite(block.b.zeile)
            }
            Rectangle {
                visible: block.b.art === "linie"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Optik.linie
            }
            Rectangle {
                visible: block.b.art === "zitat"
                width: 3
                height: parent.height
                radius: 1.5
                color: Optik.akzent
            }
            Rectangle {
                visible: block.b.art === "code"
                anchors.fill: parent
                radius: 12
                color: Optik.erhoben
            }
            // Kästchen und Aufzählungszeichen
            Rectangle {
                id: kasten
                visible: block.b.art === "aufgabe"
                x: (block.b.ebene ?? 0) * 22
                y: 5
                width: 20
                height: 20
                radius: 7
                color: block.b.an ? Optik.akzent : "transparent"
                border.width: block.b.an ? 0 : 2
                border.color: kastenMaus.containsMouse ? Optik.akzent : Optik.leise
                Symbol {
                    anchors.centerIn: parent
                    visible: block.b.an === true
                    name: "check"
                    groesse: 16
                    color: Optik.aufAkzent
                }
                MouseArea {
                    id: kastenMaus
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Klang.spiele(block.b.an ? "aus" : "an");
                        wurzel.haken(block.b.zeile);
                    }
                }
            }
            Schrift {
                visible: block.b.art === "punkt"
                x: (block.b.ebene ?? 0) * 22
                y: 1
                width: 22
                text: block.b.marke ?? ""
                groesse: Optik.gross + 2
                color: Optik.akzent
                font.weight: Font.DemiBold
            }
            Absatz {
                id: inhalt
                visible: block.b.art !== "leer" && block.b.art !== "linie"
                x: block.b.art === "aufgabe" || block.b.art === "punkt" ? (block.b.ebene ?? 0) * 22 + 30 : block.b.art === "zitat" ? 16 : block.b.art === "code" ? 14 : 0
                y: block.b.art === "code" ? 10 : block.b.art === "titel" ? (block.b.ebene <= 2 ? 10 : 6) : 0
                width: parent.width - x - (block.b.art === "code" ? 14 : 0)
                text: block.b.art === "code" ? Zeilen.sauber(block.b.text).replace(/\n/g, "<br>").replace(/ {2}/g, " &nbsp;") : block.b.html ?? ""
                font.family: block.b.art === "code" ? wurzel.stil.mono : Optik.schrift
                font.pixelSize: block.b.art === "titel" ? [0, 28, 23, 19, 17, 16, 15][block.b.ebene] : block.b.art === "code" ? Optik.gross : Optik.gross + 2
                font.weight: block.b.art === "titel" ? Font.Bold : Font.Normal
                color: block.b.art === "aufgabe" && block.b.an || block.b.art === "zitat" ? Optik.leise : Optik.text
                font.strikeout: block.b.art === "aufgabe" && block.b.an === true
                bottomPadding: block.b.art === "code" ? 10 : 0
            }
        }
    }
}
