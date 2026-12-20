import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// Lautstärke, Ausgabegerät, Mikrofon.
Item {
    id: wurzel

    implicitHeight: Ton.da ? 112 : 66
    Kartenkopf {
        x: 14
        y: 14
        width: parent.width - 28 - (mikro.visible ? 46 : 0)
        symbol: Ton.symbol
        an: Ton.da && !Ton.stumm
        text: Ton.da ? (Ton.stumm ? Sprache.t("Stumm", "Muted") : Math.round(Ton.laut * 100) + " %") : Sprache.t("Ton", "Sound")
        zeile: Ton.da ? Ton.name(Ton.ausgang) : Sprache.t("Kein Tonausgang gefunden", "No sound output found")
        onGewaehlt: Flaechen.oeffne("schnellzugriff", "ton")
    }
    Knopf {
        id: mikro
        visible: Ton.mikroDa
        x: parent.width - width - 14
        y: 14
        width: 38
        height: 38
        radius: 19
        symbol: Ton.mikroStumm ? "mic_off" : "mic"
        symbolGroesse: 20
        Accessible.name: Sprache.t("Mikrofon", "Microphone")
        onGedrueckt: Ton.mikroUm()
    }
    Regler {
        visible: Ton.da
        x: 14
        y: 62
        width: parent.width - 28
        height: 36
        symbol: Ton.symbol
        name: Sprache.t("Lautstärke", "Volume")
        wert: Ton.stumm ? 0 : Ton.laut
        onBewegt: v => Ton.setze(v)
        onSymbolGedrueckt: Ton.stummUm()
    }
}
