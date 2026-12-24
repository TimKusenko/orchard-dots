import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.leiste

// Uhr: zeile (14:05), gestapelt (Stunde groß, Rest klein daneben) oder gross.
Baustein {
    id: wurzel

    readonly property string stil: Teile.wert("uhrStil")
    readonly property bool sekunden: Teile.wert("sekunden")
    // Die Uhr ist immer da und braucht keine Signalfarbe.
    readonly property color farbe: wurzel.leiste.text
    function zeit(f) {
        return uhr.date.toLocaleString(Sprache.gebiet, f);
    }

    mitGrund: false
    info: "Uhr"
    name: zeit("HH:mm")
    offen: Flaechen.offen === "uebersicht" && Flaechen.seite === ""
    wunsch: Math.ceil(reihe.width) + (leiste.form === "pillen" ? 2 * polster : 14)
    mindest: wunsch
    onGedrueckt: leiste.geh("uebersicht")

    SystemClock {
        id: uhr
        precision: wurzel.sekunden ? SystemClock.Seconds : SystemClock.Minutes
    }
    component Zahl: Schrift {
        color: wurzel.farbe
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }
    Row {
        id: reihe
        anchors.centerIn: parent
        spacing: 4
        Zahl {
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.zeit(wurzel.stil === "gestapelt" ? "HH" : wurzel.sekunden ? "HH:mm:ss" : "HH:mm")
            groesse: wurzel.stil === "zeile" ? Math.round(Math.max(Optik.gross + 1, wurzel.hoehe * 0.52)) : Math.round(wurzel.hoehe * (wurzel.stil === "gross" ? 0.68 : 0.74))
        }
        Column {
            visible: wurzel.stil === "gestapelt"
            anchors.verticalCenter: parent.verticalCenter
            spacing: -2
            Zahl {
                text: wurzel.zeit("mm")
                groesse: Math.round(wurzel.hoehe * (wurzel.sekunden ? 0.4 : 0.5))
                color: wurzel.leiste.text
            }
            Zahl {
                visible: wurzel.sekunden
                text: wurzel.zeit("ss")
                groesse: Math.round(wurzel.hoehe * 0.34)
                color: wurzel.leiste.leise
            }
        }
    }
}
