import QtQuick
import qs.dienste

Baustein {
    da: Akku.da
    info: "Akku"
    symbol: Akku.symbol
    symbolVoll: true
    warnt: Akku.knapp
    gefuellt: true
    // Grün nur beim Laden, rot (warnt) wenn er knapp wird, sonst ruhig wie alles andere.
    hervor: Akku.laedt
    fuellung: Optik.gut
    aufFuellung: leiste.dunkel ? "#101114" : "#ffffff"
    text: leiste.beschriftung ? Akku.prozent + " %" : ""
    name: Sprache.t("Akku ", "Battery ") + Akku.prozent + " %"
    onGedrueckt: leiste.geh("schnellzugriff", "energie")
}
