import qs.dienste

Baustein {
    da: Helligkeit.da
    info: "Ton"
    symbol: "light_mode"
    text: leiste.beschriftung ? Math.round(Helligkeit.wert * 100) + " %" : ""
    onGedrueckt: leiste.geh("schnellzugriff", "licht")
    onGedreht: n => Helligkeit.setze(Helligkeit.wert + n * 0.05)
}
