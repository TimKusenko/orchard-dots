import QtQuick
import qs.dienste
import qs.bausteine

Item {
    Column {
        anchors.centerIn: parent
        spacing: 8
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int s: Wecker.rest
            text: Wecker.laeuft ? (s >= 3600 ? Math.floor(s / 3600) + ":" + String(Math.floor(s / 60) % 60).padStart(2, "0") : Math.floor(s / 60)) + ":" + String(s % 60).padStart(2, "0") : Sprache.t("Timer", "Timer")
            groesse: Wecker.laeuft ? 34 : Optik.gross + 2
            font.weight: Font.Bold
            font.features: ({ tnum: 1 })
        }
        Row {
            visible: !Wecker.laeuft
            spacing: 6
            Repeater {
                model: [5, 10, 25, 60]
                Knopf {
                    required property int modelData
                    width: 58
                    text: modelData + Sprache.t(" Min", " min")
                    Accessible.name: modelData + Sprache.t(" Minuten", " minutes")
                    onGedrueckt: Wecker.starte(modelData)
                }
            }
        }
        Row {
            visible: Wecker.laeuft
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Knopf {
                text: "+5 min"
                onGedrueckt: Wecker.dazu(5)
            }
            Knopf {
                text: Sprache.t("Stopp", "Stop")
                onGedrueckt: Wecker.stoppe()
            }
        }
    }
}
