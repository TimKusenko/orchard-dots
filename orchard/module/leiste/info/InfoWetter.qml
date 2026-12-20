import QtQuick
import qs.dienste
import qs.bausteine

Column {
    id: wurzel
    readonly property var d: Wetter.daten
    width: 290
    spacing: 14

    Item {
        width: parent.width
        height: 56
        Symbol {
            id: bild
            anchors.verticalCenter: parent.verticalCenter
            name: wurzel.d ? Wetter.symbol(wurzel.d.code, wurzel.d.tag) : "cloud_off"
            groesse: 50
            voll: true
            color: Optik.akzent
        }
        Schrift {
            id: grad
            anchors.left: bild.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.d ? wurzel.d.grad + "°" : ""
            groesse: 42
            font.weight: Font.Bold
        }
        Column {
            anchors {
                left: grad.right
                leftMargin: 12
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: 2
            Schrift {
                width: parent.width
                text: wurzel.d ? Wetter.wort(wurzel.d.code) : ""
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                text: wurzel.d?.ort ?? ""
                leise: true
                groesse: Optik.klein
            }
        }
    }
    Row {
        id: tage
        readonly property var liste: (wurzel.d?.tage ?? []).slice(0, 4)
        spacing: 8
        Repeater {
            model: tage.liste
            Karte {
                id: tag
                required property var modelData
                required property int index
                width: (wurzel.width - 24) / 4
                height: 92
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tag.index === 0 ? Sprache.t("Heute", "Today") : new Date(tag.modelData.datum + "T12:00").toLocaleString(Sprache.gebiet, "ddd")
                        leise: true
                        groesse: Optik.klein - 1
                    }
                    Symbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: Wetter.symbol(tag.modelData.code, true)
                        groesse: 24
                        voll: true
                        color: Optik.akzent
                    }
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tag.modelData.hoch + "°"
                        font.weight: Font.Bold
                    }
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tag.modelData.tief + "°"
                        leise: true
                        groesse: Optik.klein - 1
                    }
                }
            }
        }
    }
}
