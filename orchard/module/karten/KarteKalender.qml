import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    property int versatz: 0 // Monate ab heute
    readonly property date heute: uhr.date
    readonly property date erster: new Date(heute.getFullYear(), heute.getMonth() + versatz, 1)
    readonly property int beginn: Einstellungen.wert("uebersicht.woche", "mo") === "so" ? 0 : 1 // erster Tag der Woche
    readonly property int leer: (erster.getDay() - beginn + 7) % 7
    readonly property real zelleB: Math.min(48, (width - 22) / 7)
    readonly property real zelleH: Math.max(24, Math.min(32, (height - 68) / 6))

    SystemClock {
        id: uhr
        precision: SystemClock.Hours
    }
    Item {
        id: kopf
        x: 16
        y: 8
        width: parent.width - 20
        height: 30
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.erster.toLocaleString(Sprache.gebiet, "MMMM yyyy")
            font.weight: Font.DemiBold
            groesse: Optik.gross + 1
            MouseArea {
                anchors.fill: parent
                onClicked: wurzel.versatz = 0
            }
        }
        Row {
            anchors.right: parent.right
            Knopf {
                height: 28
                flach: true
                symbol: "chevron_left"
                Accessible.name: Sprache.t("Voriger Monat", "Previous month")
                onGedrueckt: wurzel.versatz--
            }
            Knopf {
                height: 28
                flach: true
                symbol: "chevron_right"
                Accessible.name: Sprache.t("Nächster Monat", "Next month")
                onGedrueckt: wurzel.versatz++
            }
        }
    }
    Grid {
        id: gitter
        anchors {
            top: kopf.bottom
            topMargin: 2
            horizontalCenter: parent.horizontalCenter
        }
        columns: 7
        Repeater {
            model: 7
            Schrift {
                required property int index
                width: wurzel.zelleB
                height: 20
                horizontalAlignment: Text.AlignHCenter
                leise: true
                groesse: Optik.klein - 1
                text: Sprache.gebiet.dayName((index + wurzel.beginn) % 7, Locale.ShortFormat).slice(0, 2)
            }
        }
        Repeater {
            model: 42
            Item {
                id: tag
                required property int index
                readonly property date datum: new Date(wurzel.erster.getFullYear(), wurzel.erster.getMonth(), index - wurzel.leer + 1)
                readonly property bool jetzt: datum.toDateString() === wurzel.heute.toDateString()
                readonly property bool hier: datum.getMonth() === wurzel.erster.getMonth()
                width: wurzel.zelleB
                height: wurzel.zelleH
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(28, wurzel.zelleH - 1)
                    height: width
                    radius: width / 2
                    visible: tag.jetzt
                    color: Optik.akzent
                }
                Schrift {
                    anchors.centerIn: parent
                    text: tag.datum.getDate()
                    groesse: Optik.klein + 1
                    color: tag.jetzt ? Optik.aufAkzent : Optik.text
                    font.weight: tag.jetzt ? Font.Bold : Font.Normal
                    opacity: tag.hier ? 1 : 0.28
                }
            }
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real rest: 0
        onWheel: e => {
            rest += e.angleDelta.y;
            if (Math.abs(rest) < 120)
                return;
            wurzel.versatz += rest > 0 ? -1 : 1;
            rest = 0;
        }
    }
}
