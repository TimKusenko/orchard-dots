import qs.dienste

// Öffnet eine Fläche: Programme, Suche, Einstellungen …
Baustein {
    symbol: teil.symbol
    da: !teil.braucht || Einstellungen.wert(teil.braucht, teil.id !== "assistent")
    onGedrueckt: leiste.geh(teil.flaeche)
}
