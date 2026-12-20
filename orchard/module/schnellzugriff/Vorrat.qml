import QtQuick
import qs.dienste
import qs.bausteine

// Kacheln, die noch nicht im Kontrollzentrum sind. Ein Klick fügt sie hinten an.
Column {
    id: wurzel

    readonly property var frei: Katalog.alle.filter(k => !Katalog.gewaehlt.some(g => g.id === k.id))
    readonly property var gehen: frei.filter(k => Katalog.da(k))
    readonly property var fehlen: frei.filter(k => !Katalog.da(k))
    spacing: 8

    Schrift {
        text: Sprache.t("Hinzufügen", "Add")
        font.weight: Font.DemiBold
        visible: wurzel.gehen.length > 0
    }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: wurzel.gehen
            Knopf {
                required property var modelData
                symbol: modelData.symbol
                text: Sprache.t(modelData.de, modelData.en)
                radius: height / 2
                onGedrueckt: Katalog.speichere(Katalog.gewaehlt.concat([{ id: modelData.id, groesse: modelData.groessen[0] }]))
            }
        }
    }
    Schrift {
        topPadding: 6
        text: Sprache.t("Geht auf diesem Gerät nicht", "Not available on this device")
        font.weight: Font.DemiBold
        visible: wurzel.fehlen.length > 0
    }
    Repeater {
        model: wurzel.fehlen
        Row {
            id: fehlt
            required property var modelData
            width: wurzel.width
            spacing: 10
            opacity: 0.75
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: fehlt.modelData.symbol
                color: Optik.leise
            }
            Column {
                width: parent.width - 30
                Schrift {
                    width: parent.width
                    text: Sprache.t(fehlt.modelData.de, fehlt.modelData.en)
                }
                Schrift {
                    width: parent.width
                    text: fehlt.modelData.grund()
                    leise: true
                    groesse: Optik.klein
                }
            }
        }
    }
}
