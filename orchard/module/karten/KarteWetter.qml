import QtQuick
import qs.dienste
import qs.bausteine

Item {
    Component.onCompleted: Wetter.gebraucht++
    Component.onDestruction: Wetter.gebraucht--

    Column {
        visible: Wetter.ort === "" || Wetter.fehler !== "" && !Wetter.da
        anchors.centerIn: parent
        width: parent.width - 28
        spacing: 8
        Schrift {
            width: parent.width
            text: Wetter.fehler !== "" ? Wetter.fehler : Sprache.t("Wetter für welchen Ort?", "Weather for which place?")
            leise: true
        }
        Suchfeld {
            id: feld
            width: parent.width
            symbol: "location_on"
            hinweis: Sprache.t("Stadt eingeben", "Enter a city")
            onAngenommen: if (text.trim() !== "")
                Einstellungen.setze("wetter.ort", text.trim())
        }
    }
    Item {
        visible: Wetter.da
        anchors.fill: parent
        anchors.margins: 14
        Symbol {
            id: bild
            anchors.verticalCenter: jetzt.verticalCenter
            name: Wetter.da ? Wetter.symbol(Wetter.daten.code, Wetter.daten.tag) : ""
            groesse: 34
            voll: true
        }
        Schrift {
            id: jetzt
            anchors.left: bild.right
            anchors.leftMargin: 8
            text: Wetter.da ? Wetter.daten.grad + "°" : ""
            groesse: 32
            font.weight: Font.Bold
        }
        Column {
            anchors {
                left: jetzt.right
                right: parent.right
                leftMargin: 12
                verticalCenter: jetzt.verticalCenter
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                text: Wetter.da ? Wetter.daten.ort : ""
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                text: Wetter.da ? Wetter.wort(Wetter.daten.code) : ""
                leise: true
                groesse: Optik.klein
            }
        }
        Row {
            anchors.bottom: parent.bottom
            width: parent.width
            Repeater {
                model: Wetter.da ? Wetter.daten.tage.slice(0, 3) : []
                Row {
                    id: tag
                    required property var modelData
                    width: parent.width / 3
                    spacing: 4
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Sprache.gebiet.dayName(new Date(tag.modelData.datum + "T12:00").getDay(), Locale.ShortFormat).slice(0, 2)
                        leise: true
                        groesse: Optik.klein
                    }
                    Symbol {
                        name: Wetter.symbol(tag.modelData.code)
                        groesse: 16
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tag.modelData.hoch + "°"
                        groesse: Optik.klein
                    }
                }
            }
        }
    }
}
