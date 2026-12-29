import QtQuick
import qs.dienste
import qs.bausteine
import "Programmierer.js" as Prog

// Programmierer: derselbe Wert in Hex, Dezimal, Oktal und Binär (Klick wählt die Basis), darunter die Bits
// zum Anklicken. Eine einzige Maus-Fläche für alle Bits statt einer je Bit.
Column {
    id: wurzel

    property var wert: null
    property int basis: 10
    property int bits: 64
    property bool vorz: true
    property string trenner: ""
    property real platz: 500 // Höhe des Rechenbereichs; wenig Platz → ohne Bitfeld
    signal basisGewaehlt(int b)
    signal bitGekippt(int i)

    readonly property bool mitBits: platz >= 470
    spacing: 2

    Repeater {
        model: [[16, "HEX"], [10, "DEC"], [8, "OCT"], [2, "BIN"]]
        Item {
            id: zeile
            required property var modelData
            readonly property bool an: wurzel.basis === modelData[0]
            width: wurzel.width
            height: 24
            Rectangle {
                anchors.fill: parent
                radius: 8
                color: zeile.an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.18 : 0.13) : maus.containsMouse ? Optik.beruehrt : "transparent"
            }
            Schrift {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: zeile.modelData[1]
                stufe: "abschnitt"
                color: zeile.an ? Optik.akzent : Optik.leise
            }
            Schrift {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 70
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                font.family: "monospace"
                font.features: ({ tnum: 1 })
                color: zeile.an ? Optik.text : Optik.leise
                text: wurzel.wert ? Prog.text(wurzel.wert, zeile.modelData[0], wurzel.bits, wurzel.vorz, true, wurzel.trenner) : "–"
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.RadioButton
                Accessible.name: zeile.modelData[1]
                onClicked: wurzel.basisGewaehlt(zeile.modelData[0])
            }
        }
    }

    Item {
        id: feld
        visible: wurzel.mitBits
        width: wurzel.width
        height: visible ? reihen * 34 + 6 : 0
        readonly property int reihen: wurzel.bits > 32 ? 2 : 1
        readonly property int jeReihe: Math.min(wurzel.bits, 32)
        // Je vier Bits eine Gruppe mit etwas Luft dazwischen
        readonly property real zelle: width / (jeReihe + jeReihe / 4 * 0.7)
        function ort(k) {
            return k * zelle + Math.floor(k / 4) * zelle * 0.7 + zelle * 0.35;
        }
        Repeater {
            model: wurzel.mitBits ? wurzel.bits : 0
            Item {
                id: b
                required property int index
                readonly property int nr: wurzel.bits - 1 - index
                readonly property int k: index % feld.jeReihe
                x: feld.ort(k)
                y: 6 + Math.floor(index / feld.jeReihe) * 34
                width: feld.zelle
                height: 34
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 0
                    text: wurzel.wert ? Prog.bit(wurzel.wert, b.nr) : "0"
                    font.family: "monospace"
                    font.pixelSize: Optik.gross + 1
                    color: text === "1" ? Optik.text : Qt.alpha(Optik.leise, 0.7)
                }
                Text {
                    visible: b.nr % 4 === 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 19
                    text: b.nr
                    font.pixelSize: 9
                    color: Optik.leise
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: m => {
                const r = Math.max(0, Math.min(feld.reihen - 1, Math.floor((m.y - 6) / 34)));
                const gruppe = feld.zelle * (4 + 0.7);
                const x = m.x - feld.zelle * 0.35;
                const k = Math.floor(x / gruppe) * 4 + Math.min(3, Math.floor((x % gruppe) / feld.zelle));
                if (k >= 0 && k < feld.jeReihe)
                    wurzel.bitGekippt(wurzel.bits - 1 - (r * feld.jeReihe + k));
            }
        }
    }
}
