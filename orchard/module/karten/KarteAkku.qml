import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// Akku als Ring mit Restzeit und Zustand; ohne Akku nur eine ruhige Zeile „Netzbetrieb“ (kein Ring,
// der nach voller Ladung aussieht). Darunter das Energieprofil mit beschrifteten Feldern.
Item {
    id: wurzel

    readonly property real kopf: Akku.da ? 112 : 66
    implicitHeight: kopf + (Energie.profilDa ? 46 : 0)

    // Mit Akku: Ring und Text.
    Ring {
        id: ring
        visible: Akku.da
        x: 14
        y: 14
        width: 84
        height: 84
        dicke: 8
        wert: Akku.stand
        farbe: Akku.knapp ? Optik.warnung : Akku.laedt ? Optik.gut : Optik.akzent
        Row {
            anchors.centerIn: parent
            Schrift {
                id: zahl
                text: Akku.prozent
                groesse: 27
                font.weight: Font.Bold
            }
            Schrift {
                anchors.baseline: zahl.baseline
                text: "%"
                groesse: Optik.klein
                leise: true
            }
        }
    }
    Column {
        visible: Akku.da
        anchors {
            left: ring.right
            right: parent.right
            leftMargin: 14
            rightMargin: 12
            verticalCenter: ring.verticalCenter
        }
        spacing: 3
        Schrift {
            width: parent.width
            text: Akku.zustand
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: Akku.watt > 0.1 ? Akku.watt.toLocaleString(Sprache.gebiet, "f", 1) + " W" : ""
            leise: true
            groesse: Optik.klein
        }
        Schrift {
            visible: Akku.gesundheit > 0
            text: Sprache.t("Zustand ", "Health ") + Akku.gesundheit + " %"
            leise: true
            groesse: Optik.klein
        }
    }

    // Ohne Akku: eine Zeile.
    Kartenkopf {
        visible: !Akku.da
        x: 14
        y: 14
        width: parent.width - 28
        symbol: "power"
        text: Sprache.t("Netzbetrieb", "Mains power")
        zeile: Sprache.t("Kein Akku eingebaut", "No battery built in")
        onGewaehlt: Flaechen.oeffne("schnellzugriff", "energie")
    }

    Profile {
        visible: Energie.profilDa
        x: 14
        y: wurzel.kopf - 4
        width: parent.width - 28
        height: 34
        knapp: true
    }
}
