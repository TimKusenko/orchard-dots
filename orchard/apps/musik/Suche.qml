import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Ergebnisse sofort beim Tippen: Künstler, Alben, Titel.
Flickable {
    id: wurzel

    property string text: Ansicht.suche
    property var e: ({ titel: [], alben: [], kuenstler: [] })
    property int _n: 0

    onTextChanged: warte.restart()
    Timer {
        id: warte
        interval: 120
        onTriggered: {
            const n = ++wurzel._n;
            Bibliothek.rufe("suche", { q: wurzel.text }, o => {
                if (n === wurzel._n && o.fehler === undefined)
                    wurzel.e = o;
            });
        }
    }

    clip: true
    contentHeight: spalte.height + 40
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    Column {
        id: spalte
        x: 24
        y: 4
        width: wurzel.width - 48
        spacing: 22

        Leer {
            visible: wurzel.e.titel.length + wurzel.e.alben.length + wurzel.e.kuenstler.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: "search_off"
            titel: Sprache.t("Nichts gefunden", "Nothing found")
            text: Bibliothek.ohneNetz ? Sprache.t("Ohne Netz suchst du nur im Heruntergeladenen.", "Without a network you only search your downloads.") : ""
        }
        Schrift {
            visible: wurzel.e.kuenstler.length > 0
            text: Sprache.t("Künstler", "Artists")
            groesse: Optik.gross + 5
            font.weight: Font.Bold
        }
        ListView {
            visible: wurzel.e.kuenstler.length > 0
            width: parent.width
            height: 150
            orientation: ListView.Horizontal
            spacing: 16
            clip: true
            model: wurzel.e.kuenstler
            delegate: AlbumKachel {
                required property var modelData
                width: 104
                rund: true
                album: modelData
                onOeffnen: Ansicht.oeffne("kuenstler", modelData.id)
            }
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Alben", "Albums")
            alben: wurzel.e.alben
            kachel: 140
        }
        Schrift {
            visible: wurzel.e.titel.length > 0
            text: Sprache.t("Titel", "Songs")
            groesse: Optik.gross + 5
            font.weight: Font.Bold
        }
        Column {
            width: parent.width
            spacing: 2
            Repeater {
                model: wurzel.e.titel
                TitelZeile {
                    required property var modelData
                    required property int index
                    width: parent.width
                    titel: modelData
                    onSpielen: Bibliothek.spiele({ titel: wurzel.e.titel.map(t => t.id), ab: index })
                    onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                }
            }
        }
    }
}
