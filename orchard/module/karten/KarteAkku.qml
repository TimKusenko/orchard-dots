import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// Akku als Ring, Restzeit, Zustand und Energieprofil.
Item {
    id: wurzel

    implicitHeight: Energie.profilDa ? 158 : 112
    Ring {
        id: ring
        x: 14
        y: 14
        width: 84
        height: 84
        dicke: 8
        wert: Akku.da ? Akku.stand : 1
        farbe: Akku.knapp ? Optik.warnung : Akku.laedt ? Optik.gut : Optik.akzent
        Symbol {
            visible: !Akku.da
            anchors.centerIn: parent
            name: "power"
            groesse: 34
            voll: true
        }
        Row {
            visible: Akku.da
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
            text: !Akku.da ? Sprache.t("Netzbetrieb", "Plugged in") : Akku.zustand
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: !Akku.da ? Sprache.t("Kein Akku in diesem Gerät", "No battery in this device") : Akku.watt > 0.1 ? Akku.watt.toLocaleString(Sprache.gebiet, "f", 1) + " W" : ""
            wrapMode: Text.Wrap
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
    Profile {
        visible: Energie.profilDa
        x: 14
        y: 108
        width: parent.width - 28
        height: 36
        knapp: true
    }
}
