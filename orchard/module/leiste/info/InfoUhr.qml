import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Uhrzeit, Datum und die Tage dieses Monats.
Column {
    id: wurzel

    readonly property date jetzt: uhr.date
    readonly property date erster: new Date(jetzt.getFullYear(), jetzt.getMonth(), 1)
    readonly property int leer: (erster.getDay() + 6) % 7 // Woche beginnt am Montag
    readonly property int tage: new Date(jetzt.getFullYear(), jetzt.getMonth() + 1, 0).getDate()
    width: 252
    spacing: 12

    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    Column {
        width: parent.width
        spacing: -2
        Schrift {
            text: wurzel.jetzt.toLocaleString(Sprache.gebiet, "HH:mm")
            groesse: 44
            font.weight: Font.Bold
            font.features: ({ tnum: 1 })
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            text: wurzel.jetzt.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM yyyy" : "dddd, d MMMM yyyy")
            leise: true
        }
    }
    Karte {
        width: parent.width
        height: gitter.height + 18
        Grid {
            id: gitter
            anchors.centerIn: parent
            columns: 7
            Repeater {
                model: 7
                Schrift {
                    required property int index
                    width: 33
                    height: 22
                    horizontalAlignment: Text.AlignHCenter
                    leise: true
                    groesse: Optik.klein - 1
                    text: Sprache.gebiet.dayName((index + 1) % 7, Locale.ShortFormat).slice(0, 2)
                }
            }
            Repeater {
                model: Math.ceil((wurzel.leer + wurzel.tage) / 7) * 7
                Item {
                    id: tag
                    required property int index
                    readonly property int nr: index - wurzel.leer + 1
                    readonly property bool heute: nr === wurzel.jetzt.getDate()
                    width: 33
                    height: 27
                    Rectangle {
                        anchors.centerIn: parent
                        width: 25
                        height: 25
                        radius: 12.5
                        visible: tag.heute
                        color: Optik.akzent
                    }
                    Schrift {
                        visible: tag.nr >= 1 && tag.nr <= wurzel.tage
                        anchors.centerIn: parent
                        text: tag.nr
                        groesse: Optik.klein + 1
                        color: tag.heute ? Optik.aufAkzent : Optik.text
                        font.weight: tag.heute ? Font.Bold : Font.Normal
                    }
                }
            }
        }
    }
    Row {
        visible: Wecker.laeuft
        spacing: 8
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: "timer"
            color: Optik.akzent
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            width: 150
            text: Sprache.t("Timer ", "Timer ") + Math.floor(Wecker.rest / 60) + ":" + String(Wecker.rest % 60).padStart(2, "0")
            font.features: ({ tnum: 1 })
        }
        Knopf {
            height: 26
            text: Sprache.t("Stopp", "Stop")
            onGedrueckt: Wecker.stoppe()
        }
    }
}
