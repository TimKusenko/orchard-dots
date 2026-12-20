import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Akku, Energieprofil und Wachhalten.
ColumnLayout {
    id: wurzel

    signal zurueck
    spacing: 8

    Kopf {
        titel: Sprache.t("Energie", "Power")
        onZurueck: wurzel.zurueck()
    }
    Karte {
        Layout.fillWidth: true
        visible: Akku.da
        implicitHeight: 138
        Ring {
            id: ring
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 106
            height: 106
            dicke: 10
            wert: Akku.stand
            farbe: Akku.knapp ? Optik.warnung : Akku.laedt ? Optik.gut : Optik.akzent
            Schrift {
                anchors.centerIn: parent
                text: Akku.prozent + " %"
                groesse: 25
                font.weight: Font.Bold
            }
        }
        Column {
            anchors {
                left: ring.right
                right: parent.right
                leftMargin: 18
                rightMargin: 14
                verticalCenter: parent.verticalCenter
            }
            spacing: 5
            Schrift {
                width: parent.width
                text: Akku.zustand
                groesse: Optik.gross + 2
                font.weight: Font.DemiBold
            }
            Schrift {
                visible: Akku.watt > 0.1
                text: (Akku.laedt ? Sprache.t("Lädt mit ", "Charging at ") : Sprache.t("Verbraucht ", "Using ")) + Akku.watt.toLocaleString(Sprache.gebiet, "f", 1) + " W"
                leise: true
            }
            Schrift {
                visible: Akku.gesundheit > 0
                text: Sprache.t("Fasst noch ", "Holds ") + Akku.gesundheit + Sprache.t(" % wie neu", " % of new")
                leise: true
            }
        }
    }
    Hinweis {
        visible: !Akku.da
        symbol: "power"
        text: Sprache.t("Dieses Gerät läuft am Netz.", "This device runs on mains power.")
    }
    Ueberschrift {
        text: Sprache.t("Energieprofil", "Power mode")
    }
    Profile {
        visible: Energie.profilDa
        Layout.fillWidth: true
        implicitHeight: 44
    }
    Schrift {
        visible: !Energie.profilDa
        Layout.fillWidth: true
        Layout.leftMargin: 4
        wrapMode: Text.Wrap
        text: Sprache.t("Zum Umschalten fehlt das Paket power-profiles-daemon.", "Switching needs the package power-profiles-daemon.")
    }
    Eintrag {
        symbol: "coffee"
        text: Sprache.t("Wach bleiben", "Keep awake")
        zeile: Sprache.t("Kein Sperren, kein Schlafen", "No locking, no sleep")
        an: Energie.wach
        onGewaehlt: Energie.wach = !Energie.wach
        Schalter {
            an: Energie.wach
            name: Sprache.t("Wach bleiben", "Keep awake")
            onUmgeschaltet: neu => Energie.wach = neu
        }
    }
}
