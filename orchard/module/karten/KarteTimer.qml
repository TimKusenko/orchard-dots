import QtQuick
import qs.dienste
import qs.bausteine

Item {
    id: karte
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
            id: schnell
            visible: !Wecker.laeuft
            spacing: 6
            Repeater {
                model: [5, 10, 25, 60]
                Knopf {
                    required property int modelData
                    // In schmalen Karten (Bildschirmrand) mit Luft zum Rand statt bis an die Kante.
                    width: Math.max(46, Math.min(58, (karte.width - 28 - 3 * schnell.spacing) / 4))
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
