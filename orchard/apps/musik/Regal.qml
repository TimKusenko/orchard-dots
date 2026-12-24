import QtQuick
import qs.dienste
import qs.bausteine

// Eine Reihe Alben zum seitlichen Blättern, mit Überschrift.
Column {
    id: wurzel

    property string titel: ""
    property var alben: []
    property int kachel: 150
    property string mehrText: ""
    property string art: "album" // oder „kuenstler" (runde Kacheln)
    signal mehr

    visible: alben.length > 0
    spacing: 12

    Item {
        width: parent.width
        height: 28
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.titel
            groesse: Optik.gross + 5
            font.weight: Font.Bold
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Knopf {
                visible: wurzel.mehrText !== ""
                height: 28
                flach: true
                text: wurzel.mehrText
                onGedrueckt: wurzel.mehr()
            }
            Knopf {
                width: 28
                height: 28
                flach: true
                symbol: "chevron_left"
                enabled: !reihe.atXBeginning
                visible: reihe.contentWidth > reihe.width
                Accessible.name: Sprache.t("Zurück blättern", "Scroll back")
                onGedrueckt: reihe.flick(2400, 0)
            }
            Knopf {
                width: 28
                height: 28
                flach: true
                symbol: "chevron_right"
                enabled: !reihe.atXEnd
                visible: reihe.contentWidth > reihe.width
                Accessible.name: Sprache.t("Weiter blättern", "Scroll on")
                onGedrueckt: reihe.flick(-2400, 0)
            }
        }
    }
    ListView {
        id: reihe
        width: parent.width
        height: wurzel.kachel + 48
        orientation: ListView.Horizontal
        spacing: 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.alben
        delegate: AlbumKachel {
            required property var modelData
            width: wurzel.kachel
            album: modelData
            rund: wurzel.art === "kuenstler"
            onOeffnen: Ansicht.oeffne(wurzel.art, modelData.id)
            onMenue: (x, y) => Ansicht.albumMenue(this, x, y, modelData, wurzel.art)
        }
    }
}
