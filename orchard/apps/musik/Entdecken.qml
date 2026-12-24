import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Entdecken – nur aus der eigenen Sammlung: Zufallsalben, nie Gehörtes, lange nicht Gehörtes, Künstler und
// zufällige Titel. „Neu mischen" zieht alles neu.
Flickable {
    id: wurzel

    property var daten: ({})
    readonly property int kachel: width > 700 ? 176 : 140

    function lade() {
        Bibliothek.rufe("entdecken", {}, o => {
            if (o.fehler === undefined)
                daten = o;
        });
    }
    Component.onCompleted: if (Bibliothek.bereit)
        lade()
    Connections {
        target: Bibliothek
        function onBereitChanged() {
            wurzel.lade();
        }
    }

    clip: true
    contentHeight: spalte.height + 40
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    Column {
        id: spalte
        x: 24
        y: 6
        width: wurzel.width - 48
        spacing: 26

        Item {
            width: parent.width
            height: 40
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - mischen.width - 12
                text: Sprache.t("Aus deiner Sammlung, neu gemischt", "From your collection, freshly shuffled")
                leise: true
            }
            Knopf {
                id: mischen
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 34
                symbol: "shuffle"
                text: Sprache.t("Neu mischen", "Shuffle again")
                onGedrueckt: wurzel.lade()
            }
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Zufällig aus deiner Sammlung", "Random from your collection")
            alben: wurzel.daten.zufall ?? []
            kachel: wurzel.kachel
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Noch nie gehört", "Never played")
            alben: wurzel.daten.nie ?? []
            kachel: wurzel.kachel
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Lange nicht gehört", "Not played in a while")
            alben: wurzel.daten.lange ?? []
            kachel: wurzel.kachel
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Künstler", "Artists")
            art: "kuenstler"
            alben: wurzel.daten.kuenstler ?? []
            kachel: wurzel.kachel - 20
        }
        Column {
            width: parent.width
            spacing: 8
            visible: (wurzel.daten.titel ?? []).length > 0
            Item {
                width: parent.width
                height: 28
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("Zufällige Titel", "Random songs")
                    groesse: Optik.gross + 5
                    font.weight: Font.Bold
                }
                Knopf {
                    anchors.right: parent.right
                    height: 28
                    flach: true
                    symbol: "play_arrow"
                    text: Sprache.t("Alle abspielen", "Play all")
                    onGedrueckt: Bibliothek.spiele({ titel: (wurzel.daten.titel ?? []).map(t => t.id) })
                }
            }
            Grid {
                width: parent.width
                columns: width > 760 ? 2 : 1
                columnSpacing: 12
                Repeater {
                    model: wurzel.daten.titel ?? []
                    TitelZeile {
                        required property var modelData
                        required property int index
                        width: (parent.width - (parent.columns - 1) * 12) / parent.columns
                        titel: modelData
                        onSpielen: Bibliothek.spiele({ titel: (wurzel.daten.titel ?? []).map(t => t.id), ab: index })
                        onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                    }
                }
            }
        }
    }
}
