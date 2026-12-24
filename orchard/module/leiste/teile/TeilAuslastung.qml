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
        property string symbol
        property bool voll: false
        anchors.verticalCenter: parent?.verticalCenter
        width: wurzel.hoehe - 5
        height: width
        spur: wurzel.leiste.beruehrt
        farbe: voll ? Optik.warnung : Qt.alpha(wurzel.leiste.text, 0.85)
        // Nur ein Symbol: was der Ring misst. Zahlen mit Einheit stehen im Aufklapper.
        Symbol {
            visible: parent.height >= 19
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
            symbol: "memory"
            voll: System.cpu > 0.9
        }
        Messung {
            wert: System.ram
            symbol: "memory_alt"
            voll: System.ram > 0.9
        }
        Messung {
            visible: System.temperatur > 0
            wert: System.temperatur / 100
            symbol: "thermostat"
            voll: System.temperatur > 85
        }
    }
}
