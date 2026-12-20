import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.leiste

// Kleine Ringe für Prozessor, Speicher und Temperatur. Misst nur, solange die Leiste zu sehen ist.
Baustein {
    id: wurzel

    info: "Auslastung"
    offen: Flaechen.offen === "uebersicht" && Flaechen.seite === "auslastung"
    wunsch: reihe.width + 8 + 2 * luft
    mindest: wunsch
    onGedrueckt: leiste.geh("uebersicht", "auslastung")

    property bool misst: false
    readonly property bool soll: leiste.sichtbar && ziel > 0
    onSollChanged: zaehle(soll)
    Component.onDestruction: zaehle(false)
    function zaehle(an) {
        if (an === misst)
            return;
        misst = an;
        System.gebraucht += an ? 1 : -1;
    }

    component Messung: Ring {
        id: messung
        property string zahl
        property string symbol
        property bool voll: false
        anchors.verticalCenter: parent?.verticalCenter
        width: wurzel.hoehe - 5
        height: width
        spur: wurzel.leiste.beruehrt
        farbe: voll ? Optik.warnung : wurzel.leiste.akzent
        Schrift {
            visible: wurzel.leiste.beschriftung && parent.height >= 19
            anchors.centerIn: parent
            text: messung.zahl
            color: wurzel.leiste.text
            groesse: Math.max(8, Math.round(parent.height * 0.39))
            font.weight: Font.Bold
            font.features: ({ tnum: 1 })
        }
        Symbol {
            visible: !wurzel.leiste.beschriftung && parent.height >= 19
            anchors.centerIn: parent
            name: messung.symbol
            color: wurzel.leiste.text
            groesse: Math.round(parent.height * 0.55)
        }
    }
    Row {
        id: reihe
        anchors.centerIn: parent
        spacing: 5
        Messung {
            wert: System.cpu
            zahl: Math.round(System.cpu * 100)
            symbol: "memory"
            voll: System.cpu > 0.9
        }
        Messung {
            wert: System.ram
            zahl: Math.round(System.ram * 100)
            symbol: "memory_alt"
            voll: System.ram > 0.9
        }
        Messung {
            visible: System.temperatur > 0
            wert: System.temperatur / 100
            zahl: Math.round(System.temperatur)
            symbol: "thermostat"
            voll: System.temperatur > 85
        }
    }
}
