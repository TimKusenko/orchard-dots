import qs.dienste

Baustein {
    da: Ton.da
    info: "Ton"
    symbol: Ton.symbol
    gefuellt: !Ton.stumm && Ton.laut > 0.001
    text: !leiste.beschriftung ? "" : Ton.stumm ? Sprache.t("Stumm", "Muted") : Math.round(Ton.laut * 100) + " %"
    offen: Flaechen.offen === "schnellzugriff" && Flaechen.seite === "ton"
    onGedrueckt: leiste.geh("schnellzugriff", "ton")
    onMittig: Ton.stummUm()
    onGedreht: n => Ton.setze(Ton.laut + n * 0.05)
}
