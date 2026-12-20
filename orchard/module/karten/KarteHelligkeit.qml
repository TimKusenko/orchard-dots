import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// Helligkeit und Nachtlicht.
Item {
    id: wurzel

    implicitHeight: Helligkeit.da ? 112 : 66
    Kartenkopf {
        x: 14
        y: 14
        width: parent.width - 28 - (nacht.visible ? 46 : 0)
        symbol: "light_mode"
        an: Helligkeit.da
        text: Helligkeit.da ? Math.round(Helligkeit.wert * 100) + " %" : Sprache.t("Helligkeit", "Brightness")
        zeile: !Helligkeit.da ? Sprache.t("Hier nicht regelbar", "Cannot be changed here") : Energie.nacht ? Sprache.t("Nachtlicht an", "Night light on") : Sprache.t("Helligkeit", "Brightness")
        onGewaehlt: Flaechen.oeffne("schnellzugriff", "licht")
    }
    Knopf {
        id: nacht
        visible: Energie.nachtDa
        x: parent.width - width - 14
        y: 14
        width: 38
        height: 38
        radius: 19
        symbol: "nightlight"
        symbolGroesse: 20
        aktiv: Energie.nacht
        Accessible.name: Sprache.t("Nachtlicht", "Night light")
        onGedrueckt: Energie.nacht = !Energie.nacht
    }
    Regler {
        visible: Helligkeit.da
        x: 14
        y: 62
        width: parent.width - 28
        height: 36
        symbol: "light_mode"
        name: Sprache.t("Helligkeit", "Brightness")
        wert: Helligkeit.wert
        onBewegt: v => Helligkeit.setze(v)
    }
}
