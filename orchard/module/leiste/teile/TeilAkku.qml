import QtQuick
import qs.dienste

Baustein {
    da: Akku.da
    info: "Akku"
    symbol: Akku.symbol
    symbolVoll: true
    warnt: Akku.knapp
    gefuellt: true
    // Heller als WLAN und Ton, damit man ihn sofort findet.
    fuellung: Akku.laedt ? Optik.gut : Qt.tint(leiste.akzent, leiste.dunkel ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0, 0, 0, 0.35))
    aufFuellung: leiste.dunkel ? "#101114" : "#ffffff"
    text: leiste.beschriftung ? Akku.prozent + " %" : ""
    name: Sprache.t("Akku ", "Battery ") + Akku.prozent + " %"
    onGedrueckt: leiste.geh("schnellzugriff", "energie")
}
