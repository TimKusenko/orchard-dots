import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Jetzt hören: Weiterhören, Neu, Favoriten, Oft gehört, Zufallsalben (erst ab 12 Alben) – alle Kacheln gleich groß.
Flickable {
    id: wurzel

    property var daten: ({})
    readonly property int kachel: width > 700 ? 176 : 140

    function lade() {
        Bibliothek.rufe("start", {}, o => {
            if (o.fehler === undefined)
                daten = o;
        });
    }
    Component.onCompleted: if (Bibliothek.bereit)
        lade()
    Connections {
        target: Bibliothek
        function onVersionChanged() {
            wurzel.lade();
        }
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

        Regal {
            width: parent.width
            titel: Sprache.t("Weiterhören", "Jump back in")
            alben: wurzel.daten.weiter ?? []
            kachel: wurzel.kachel
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Neu", "New")
            alben: wurzel.daten.neu ?? []
            kachel: wurzel.kachel
            mehrText: Sprache.t("Alle Alben", "All albums")
            onMehr: Ansicht.waehle("alben")
        }
        Column {
            width: parent.width
            spacing: 8
            visible: (wurzel.daten.favoriten ?? []).length > 0
            Item {
                width: parent.width
                height: 28
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("Favoriten", "Favourites")
                    groesse: Optik.gross + 5
                    font.weight: Font.Bold
                }
                Knopf {
                    anchors.right: parent.right
                    height: 28
                    flach: true
                    symbol: "play_arrow"
                    text: Sprache.t("Alle abspielen", "Play all")
                    onGedrueckt: Bibliothek.spiele({ art: "favoriten" })
                }
            }
            Grid {
                width: parent.width
                columns: width > 760 ? 2 : 1
                columnSpacing: 12
                Repeater {
                    model: wurzel.daten.favoriten ?? []
                    TitelZeile {
                        required property var modelData
                        required property int index
                        width: (parent.width - (parent.columns - 1) * 12) / parent.columns
                        titel: modelData
                        albumZeigen: false
                        onSpielen: Bibliothek.spiele({ titel: (wurzel.daten.favoriten ?? []).map(t => t.id), ab: index })
                        onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                    }
                }
            }
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Oft gehört", "Most played")
            alben: wurzel.daten.oft ?? []
            kachel: wurzel.kachel
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Zufällig entdecken", "Discover")
            alben: wurzel.daten.zufall ?? []
            kachel: wurzel.kachel
            mehrText: Sprache.t("Neu mischen", "Shuffle again")
            onMehr: wurzel.lade()
        }
    }
}
