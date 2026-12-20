import QtQuick
import qs.dienste
import qs.bausteine

// Ton und Helligkeit.
Column {
    id: wurzel
    width: 280
    spacing: 12

    component Zeile: Column {
        id: zeile
        property string titel
        property real wert
        property alias symbol: regler.symbol
        signal bewegt(real neu)
        signal symbolGedrueckt
        width: wurzel.width
        spacing: 7
        Item {
            width: parent.width
            height: 18
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - prozent.width - 10
                text: zeile.titel
                font.weight: Font.DemiBold
            }
            Schrift {
                id: prozent
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(zeile.wert * 100) + " %"
                leise: true
                font.features: ({ tnum: 1 })
            }
        }
        Regler {
            id: regler
            width: parent.width
            height: 32
            name: zeile.titel
            wert: zeile.wert
            onBewegt: n => zeile.bewegt(n)
            onSymbolGedrueckt: zeile.symbolGedrueckt()
        }
    }
    Zeile {
        visible: Ton.da
        titel: Ton.stumm ? Sprache.t("Ton ist stumm", "Sound is muted") : Sprache.t("Lautstärke", "Volume")
        symbol: Ton.symbol
        wert: Ton.laut
        onBewegt: n => Ton.setze(n)
        onSymbolGedrueckt: Ton.stummUm()
    }
    Zeile {
        visible: Helligkeit.da
        titel: Sprache.t("Helligkeit", "Brightness")
        symbol: "light_mode"
        wert: Helligkeit.wert
        onBewegt: n => Helligkeit.setze(n)
    }
    Row {
        visible: Ton.da
        spacing: 7
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: "speaker"
            groesse: 15
            color: Optik.leise
        }
        Schrift {
            width: wurzel.width - 24
            anchors.verticalCenter: parent.verticalCenter
            text: Ton.ausgang?.description || Ton.ausgang?.name || ""
            leise: true
            groesse: Optik.klein
        }
    }
}
