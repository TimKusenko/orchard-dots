import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.leiste

Column {
    id: wurzel
    width: 280
    spacing: 14

    Item {
        width: parent.width
        height: 72
        Ring {
            id: ring
            width: 72
            height: 72
            staerke: 6
            wert: Akku.stand
            farbe: Akku.knapp ? Optik.warnung : Akku.laedt ? Optik.gut : Optik.akzent
            Symbol {
                anchors.centerIn: parent
                name: Akku.laedt ? "bolt" : Akku.symbol
                groesse: 28
                voll: true
            }
        }
        Column {
            anchors {
                left: ring.right
                leftMargin: 16
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            Schrift {
                text: Akku.prozent + " %"
                groesse: 30
                font.weight: Font.Bold
                font.features: ({ tnum: 1 })
            }
            Schrift {
                width: parent.width
                leise: true
                groesse: Optik.klein
                text: Akku.rest !== "" ? (Akku.laedt ? Sprache.t("Voll in ", "Full in ") : Sprache.t("Reicht noch ", "Lasts another ")) + Akku.rest : Akku.laedt || Akku.amNetz ? Sprache.t("Am Netzteil", "Plugged in") : Sprache.t("Im Akkubetrieb", "On battery")
            }
        }
    }
    Regler {
        visible: Helligkeit.da
        width: parent.width
        height: 32
        symbol: "light_mode"
        name: Sprache.t("Helligkeit", "Brightness")
        wert: Helligkeit.wert
        onBewegt: n => Helligkeit.setze(n)
    }
    Row {
        visible: Energie.profilDa
        spacing: 8
        Repeater {
            model: Energie.profilDa ? Energie.profile : []
            Knopf {
                required property var modelData
                width: (wurzel.width - (Energie.profile.length - 1) * 8) / Energie.profile.length
                height: 36
                symbol: modelData.symbol
                aktiv: Energie.profil.id === modelData.id
                Accessible.name: Sprache.t(modelData.de, modelData.en)
                onGedrueckt: Energie.setzeProfil(modelData.id)
            }
        }
    }
    Item {
        width: parent.width
        height: 26
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t("Wach bleiben", "Keep awake")
        }
        Schalter {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            an: Energie.wach
            name: Sprache.t("Wach bleiben", "Keep awake")
            onUmgeschaltet: neu => Energie.wach = neu
        }
    }
}
