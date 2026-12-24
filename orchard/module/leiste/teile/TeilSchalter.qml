import qs.dienste

// Umschalter ohne eigene Fläche: Nicht stören, Nachtlicht.
Baustein {
    readonly property bool nacht: teil.id === "nachtlicht"
    da: !nacht || Energie.nachtDa
    symbol: teil.symbol
    gefuellt: nacht ? Energie.nacht : Mitteilungen.ruhe
    symbolVoll: gefuellt
    hervor: gefuellt
    onGedrueckt: {
        if (nacht)
            Energie.nacht = !Energie.nacht;
        else
            Einstellungen.setze("mitteilungen.ruhe", !Mitteilungen.ruhe);
    }
}
