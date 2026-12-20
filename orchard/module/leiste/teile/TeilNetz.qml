import qs.dienste

Baustein {
    info: "Netz"
    symbol: Netz.symbol
    gefuellt: Netz.verbunden
    textLaenge: 104
    text: !leiste.beschriftung ? "" : Netz.kabel ? Sprache.t("Kabel", "Wired") : Netz.netz?.name ?? (Netz.wlanDa && !Netz.wlanAn ? Sprache.t("Aus", "Off") : "")
    onGedrueckt: leiste.geh("schnellzugriff", "wlan")
}
