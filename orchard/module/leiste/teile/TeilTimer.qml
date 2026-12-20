import qs.dienste

Baustein {
    da: Wecker.laeuft
    symbol: "timer"
    symbolFarbe: leiste.akzent
    text: Math.floor(Wecker.rest / 60) + ":" + String(Wecker.rest % 60).padStart(2, "0")
    mindest: wunsch
    onGedrueckt: leiste.geh("uebersicht")
}
