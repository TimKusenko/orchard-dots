import QtQuick
import qs.dienste
import qs.bausteine

// Wetter klein. „knapp": nur Symbol, Zahl und Wort (Kachel im Dashboard).
Item {
    id: wurzel
    property bool knapp: false
    readonly property var d: Wetter.daten
    Component.onCompleted: Wetter.gebraucht++
    Component.onDestruction: Wetter.gebraucht--

    Row {
        visible: !Wetter.da
        anchors.centerIn: parent
        spacing: 10
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: !Wetter.an ? "cloud_off" : Wetter.laedt ? "cloud_sync" : "location_on"
            groesse: 30
            color: Optik.akzent
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, wurzel.width - 72)
            wrapMode: Text.Wrap
            maximumLineCount: 3
            leise: true
            text: !Wetter.an ? Sprache.t("Wetter ist aus", "Weather is off") : Wetter.laedt ? Sprache.t("Wird geholt …", "Loading …") : Wetter.fehler !== "" ? Wetter.fehler : Sprache.t("Ort wählen", "Choose a place")
        }
    }
    TapHandler {
        enabled: !wurzel.knapp
        onTapped: if (Wetter.an && Wetter.fehler !== "")
            Wetter.nochmal();
        else
            Flaechen.oeffne("uebersicht", "wetter")
    }

    Row {
        visible: Wetter.da && wurzel.knapp
        anchors.centerIn: parent
        spacing: 14
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: Wetter.da ? Wetter.symbol(wurzel.d.code, wurzel.d.tag) : ""
            groesse: 58
            voll: true
            color: Optik.akzent
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Schrift {
                text: Wetter.da ? wurzel.d.grad + "°" : ""
                groesse: 34
                font.weight: Font.DemiBold
            }
            Schrift {
                width: Math.min(implicitWidth, wurzel.width - 100)
                text: Wetter.da ? Wetter.wort(wurzel.d.code) : ""
                groesse: Optik.klein + 1
            }
            Schrift {
                width: Math.min(implicitWidth, wurzel.width - 100)
                text: Wetter.da ? wurzel.d.ort : ""
                leise: true
                groesse: Optik.klein
            }
        }
    }

    Item {
        visible: Wetter.da && !wurzel.knapp
        anchors.fill: parent
        anchors.margins: 14
        Symbol {
            id: bild
            anchors.verticalCenter: jetzt.verticalCenter
            name: Wetter.da ? Wetter.symbol(wurzel.d.code, wurzel.d.tag) : ""
            groesse: 40
            voll: true
            color: Optik.akzent
        }
        Schrift {
            id: jetzt
            anchors.left: bild.right
            anchors.leftMargin: 8
            y: -4
            text: Wetter.da ? wurzel.d.grad + "°" : ""
            groesse: 34
            font.weight: Font.DemiBold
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
                text: Wetter.da ? wurzel.d.ort : ""
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                text: Wetter.da ? Wetter.wort(wurzel.d.code) : ""
                leise: true
                groesse: Optik.klein
            }
        }
        Row {
            anchors.bottom: parent.bottom
            width: parent.width
            Repeater {
                model: Wetter.da ? wurzel.d.tage.slice(1, 4) : []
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
                        voll: true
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
